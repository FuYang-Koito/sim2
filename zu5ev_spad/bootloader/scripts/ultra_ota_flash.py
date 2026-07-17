import ctypes
import enum
import hashlib
import io
import optparse
import os
import socket
import sys
import time

import tftpy
from tftpy.TftpPacketTypes import *

import addresses
from ultil import allow_call_retry

class EthCommand(enum.IntEnum):
    Dump = 1
    BootApp = 7
    JmpToBoot = 27
    OtaExit = 29

    def value(self) -> int:
        return int(self)


class SensorMode(enum.IntEnum):
    FACTORY = 0
    APP = 1

    def isapp(self) -> bool:
        return self is SensorMode.APP


CMD_RC_MAP = dict(
    [
        (0, "Success"),
        (1, "Warning"),
        (2, "Wrong padding"),
        (3, "Too many commands"),
        (-1, "Error"),
        (-2, "Invalid CRC"),
        (-3, "Invalid length"),
        (-4, "Invalid privilege"),
        (-5, "Invalid address"),
        (-6, "Invalid signature"),
        (-7, "Invalid serial number"),
        (-8, "Invalid command ID"),
        (-9, "Invalid Sequence ID"),
        (-10, "Invalid read size"),
        (-11, "Busy"),
        (-12, "Timed out"),
        (-13, "AP device not ready"),
    ]
)

ETH_CMD_DUMP = b"@CMD" + struct.pack("IHHHH", 1, EthCommand.Dump.value(), 0, 1, 0)
ETH_CMD_PORT = 8809
ETH_CMD_MCAST = "224.168.32.32"


class EthernetCommandError(Exception):
    def __init__(self, error_code):
        super().__init__(CMD_RC_MAP.get(error_code, "Unkown error"))
        self.error_code = error_code


class EthernetCommandResponse(object):
    def __init__(self, raw_data):
        self.signature = raw_data[:4]
        _, rc, e = struct.unpack("Hbb", raw_data[4:8])
        self.sequence_id, self.res_code = struct.unpack("Hb", raw_data[4:7])
        self.res_code = rc
        self.nested_error = e
        self.res_data = raw_data[8:]

    @property
    def has_error(self):
        return self.res_code < 0

    @property
    def has_warning(self):
        return self.res_code > 0

    @property
    def success(self):
        return self.res_code == 0

    def error(self):
        return CMD_RC_MAP.get(self.res_code, "Unkown error")

    @property
    def body(self):
        return self.res_data

    def validate(self):
        if not self.success:
            raise EthernetCommandError(self.res_code)


class SensorInfo(ctypes.Structure):
    _fields_ = [
        ("model_enum", ctypes.c_uint32),
        ("serial_number", ctypes.c_uint32),
        ("src_mac_addr", ctypes.c_uint8 * 6),
        ("dest_mac_addr", ctypes.c_uint8 * 6),
        ("src_ip", ctypes.c_uint32),
        ("dest_ip", ctypes.c_uint32),
        ("src_port", ctypes.c_uint16),
        ("dest_port", ctypes.c_uint16),
        ("software_sku", ctypes.c_uint32),
        ("app_mode_present", ctypes.c_uint8),
        ("nvm_busy", ctypes.c_uint8),
        ("padding", ctypes.c_uint8 * 2),
        ("release_version", ctypes.c_uint32),
        ("part_number", ctypes.c_uint16 * 2),
        ("_rsv", ctypes.c_uint8 * 80),
    ]


class UltraProgrammer:
    def __init__(self, sk: socket.socket, sn: int, mode: SensorMode) -> None:
        self.sk = sk
        self.sn = sn
        self.mode = mode

    @property
    def local_host(self):
        return self.sk.getsockname()

    @property
    def peer_host(self):
        return self.sk.getpeername()

    @classmethod
    def new(self):
        for iff in addresses.list_iff_addresses("192.168.0.0/16"):
            p = self._detect(iff)

            if p:
                return p

        sys.exit("Sensor not found")

    @classmethod
    def _detect(self, iff: str):
        s = None

        try:
            s = socket.socket(
                socket.AF_INET, socket.SOCK_DGRAM, socket.IPPROTO_UDP
            )
            s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
            s.settimeout(0.5)
            s.bind((iff, 0))
            s.sendto(ETH_CMD_DUMP, (ETH_CMD_MCAST, ETH_CMD_PORT))
            data, peer = s.recvfrom(2048)

            # get the port from sensor info
            sensor = SensorInfo.from_buffer_copy(data)

            # connect to the server address
            s.connect(peer)

            mode = (
                SensorMode.FACTORY
                if sensor.app_mode_present == 0
                else SensorMode.APP
            )

            return UltraProgrammer(s, sensor.serial_number, mode)
        except TimeoutError:
            if s:
                s.close()

        return None

    def upload_appimg(self, appimg: bytes, fname: str, blksize: int = 1024):
        hasher = hashlib.new("md5")
        hasher.update(appimg)
        md5hash = hasher.digest()
        data = appimg + md5hash
        size = len(data)
        f = io.BytesIO(data)

        # progress bar hook
        p = UploadProgressor(
            size, prefix=f"Download {os.path.basename(fname)}", suffix="Complete"
        )

        # tftp client
        client = tftpy.TftpClient(self.peer_host[0], options={"blksize": blksize})
        client.upload("APPIMG", f, packethook=p.handle, timeout=5)

        time.sleep(0.2)

        print("> APPIMG data was uploaded to main memory")

    def send_command(self, cmd: bytes, timeout: int):
        t = self.sk.gettimeout()

        try:
            self.sk.settimeout(timeout)
            self.sk.send(cmd)
            res = EthernetCommandResponse(self.sk.recv(2048))
            res.validate()
        finally:
            self.sk.settimeout(t)

    def ota_finalize(self):
        cmd = b"@CMD" + struct.pack("IHHHH", 1, EthCommand.OtaExit.value(), 0, 1, 0)
        self.send_command(cmd, 20)

    @allow_call_retry(5, 1)
    def _reconnect(self):
        return self._detect(self.local_host[0])

    def jump_to_bootloader(self):
        isapp = self.mode.isapp()

        assert isapp, "jump_to_bootloader() can only be called on APP mode"

        cmd = b"@CMD" + struct.pack("IHHHH", 1, EthCommand.JmpToBoot.value(), 0, 1, 0)

        try:
            self.send_command(cmd, timeout=2)
        except socket.timeout:
            self.close()  # switch to app mode, connection is invalid

        p = self._reconnect()

        assert p and not p.mode.isapp(), "FACTORY mode is expected!"

        return p

    def boot_app(self):
        isapp = self.mode.isapp()

        assert not isapp, "boot_app() can only be called on FACTORY mode"

        cmd = b"@CMD" + struct.pack("IHHHH", 1, EthCommand.BootApp.value(), 0, 1, 0)

        try:
            self.send_command(cmd, timeout=2)
        except socket.timeout:
            self.close()  # switch to app mode, connection is invalid

    def close(self):
        self.sk.close()


class UploadProgressor(object):
    def __init__(
        self,
        total,
        prefix="",
        suffix="",
        decimals=1,
        length=60,
        blksize=1024,
        fill="|",
        print_end="\r",
    ):
        self.prefix = prefix
        self.suffix = suffix
        self.decimals = decimals
        self.length = length
        self.fill = fill
        self.print_end = print_end
        self.blksize = blksize
        self.total = total

    def handle(self, recvpkt):
        if isinstance(recvpkt, TftpPacketACK):
            total_transfer_size = min(recvpkt.blocknumber * self.blksize, self.total)
            self.show(total_transfer_size, self.total)

    def show(self, transferred, total):
        percent = ("{0:." + str(self.decimals) + "f}").format(
            100 * (transferred / float(total))
        )
        filled_length = int(self.length * transferred // total)
        bar = self.fill * filled_length + "-" * (self.length - filled_length)
        print(f"\r{self.prefix} |{bar}| {percent}% {self.suffix}", end=self.print_end)

        # Print New Line on Complete
        if transferred == total:
            print()


def main():
    parser = optparse.OptionParser("OTA script for x120ultra H/W")
    parser.add_option(
        "-f",
        "--file",
        type="str",
        dest="appimg_path",
        help="file path to vitis builtin BOOT.BIN file",
    )
    (opts, _) = parser.parse_args()

    f = opts.appimg_path

    assert os.path.isfile(f), f"{f} is not a file"

    try:
        p = UltraProgrammer.new()

        # jump to bootloader if in APP mode
        if p.mode.isapp():
            p = p.jump_to_bootloader()

        with open(f, "rb") as fd:
            appimg = fd.read()
            assert len(appimg) > 2 * 20, "BOOT.BIN is at least 1MB"
            p.upload_appimg(appimg, f)

            print("> Writing APPIMG into flash to finalize OTA...")

            time.sleep(0.1)

            p.ota_finalize()

            print("> OTA is completed, try booting...")

            time.sleep(0.5)

            p.boot_app()
    finally:
        p.close()


if __name__ == "__main__":
    main()
