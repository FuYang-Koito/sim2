import signal
import socket
import struct
import optparse
import ctypes

PRECISION_V = 1 / 128
PRECISION_C = 1 / 128

SPAD_DIAG_TYPE = 0x3670


class UltraSystemDiagnosis(ctypes.Structure):
    _pack_ = 1
    _fields_ = [
        ("diagnosis_type", ctypes.c_uint16),
        ("diagnosis_size", ctypes.c_uint16),
        ("sku_software", ctypes.c_uint16),
        ("embedded_data_size", ctypes.c_uint16),
        ("embedded_data", ctypes.c_uint8 * (48 * 4)),
        ("_reserved", ctypes.c_uint8 * (78 * 4)),
    ]


stop = False


def signal_term_handler(signal, call_frame):
    global stop

    print("> stopping...")

    stop = True


def parse_embed_data(pkt):
    FIELDS = [
        ("VT3(IBIAS2) N side", 0x5C, 2, "h", PRECISION_V, "V"),
        ("VT3(IBIAS2) S side", 0x5E, 2, "h", PRECISION_V, "V"),
        ("VT4(VRLD) N side", 0x60, 2, "h", PRECISION_V, "V"),
        ("VT4(VRLD) S side", 0x62, 2, "h", PRECISION_V, "V"),
        ("VT5(VDDHPF) N side", 0x64, 2, "h", PRECISION_V, "V"),
        ("VT5(VDDHPF) S side", 0x66, 2, "h", PRECISION_V, "V"),
        ("Temperature N side", 0x4C, 2, "h", PRECISION_C, "C"),
        ("Temperature S side", 0x4E, 2, "h", PRECISION_C, "C"),
    ]

    system_diag = UltraSystemDiagnosis.from_buffer_copy(pkt[-512:])

    if system_diag.diagnosis_type == SPAD_DIAG_TYPE:
        embedded_data_size = system_diag.embedded_data_size
        embedded_data = bytes(system_diag.embedded_data[:embedded_data_size])
    else:
        embedded_data = pkt[-512:]

    kvs = {}

    for name, offset, size, fmt, prec, unit in FIELDS:
        value = struct.unpack(fmt, embedded_data[offset : offset + size])[0] * prec
        kvs[name] = (value, unit)

    return kvs


def loop(iff, port=8808):
    global stop

    try:
        sk = socket.socket(socket.AF_INET, socket.SOCK_DGRAM, socket.IPPROTO_UDP)
        sk.settimeout(1)
        sk.bind((iff, port))

        while not stop:
            data = sk.recv(2048)

            if data[:4] == b"INFZ":
                kvs = parse_embed_data(data)

                print("=" * 100)

                for k, (v, u) in kvs.items():
                    print(f" {k:<30} : {v:.2f}{u}")
    finally:
        sk.close()


def main():
    parser = optparse.OptionParser("python script to monitor SPAD embedded data")
    parser.add_option(
        "-i",
        "--iff",
        dest="iff",
        type=str,
        default="",
        action="store",
        help="local interface ip",
    )

    (opts, _) = parser.parse_args()

    signal.signal(signal.SIGINT, signal_term_handler)

    loop(opts.iff, 8808)


if __name__ == "__main__":
    main()
