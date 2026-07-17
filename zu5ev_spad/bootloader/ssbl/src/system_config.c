#include <string.h>
#include "xil_printf.h"
#include "version.h"
#include "system_config.h"
#include "qspi_flash.h"
#include "lwip/ip.h"

SystemConfig sys_conf;
BootInfo appimg_boot_info;

static const u8 DefaultHwAddr[NETIF_MAX_HWADDR_LEN] = {
  0x18, 0x12, 0x12, 0x00, 0x00, 0x01,
};

static const ip_addr_t DefaultNetaddr = IPADDR4_INIT_BYTES(192, 168, 32, 32);

static const ip_addr_t DefaultGetwayNetaddr = IPADDR4_INIT_BYTES(192, 168, 1, 1);

static const ip_addr_t DefaultNetmask = IPADDR4_INIT_BYTES(255, 255, 0, 0);

static void set_sys_conf_defaults() {
  // clear all config
  memset(&sys_conf, 0, sizeof(sys_conf));
  memcpy(sys_conf.src_mac, DefaultHwAddr, sizeof(DefaultHwAddr));
  sys_conf.src_ip = DefaultNetaddr;
  sys_conf.dst_ip = ip_addr_broadcast;
  sys_conf.serial_number = 1;
  sys_conf.src_port = 443;
  sys_conf.dst_port = 8808;
  sys_conf.gate_way = DefaultGetwayNetaddr;
  sys_conf.net_mask = DefaultNetmask;
  sys_conf.sw_version = SSBL_VERSION_NUMBER;
  sys_conf.model_enum = X120_ULTRA_MODEL_ENUM;
  // sys_conf.psi = SYS_CONFIG_PSI;
}

XStatus read_system_config() {
  XStatus status;

  status = QspiFlashRead(&flash_dev, SYS_CONFIG_OFFSET,
                         (u8 *)&sys_conf, SYS_CONFIG_SIZE);

  if (status != XST_SUCCESS) {
    return XST_FAILURE;
  }

  if (sys_conf.psi != SYS_CONFIG_PSI) {
    set_sys_conf_defaults();
  }

  sys_conf.gate_way = DefaultGetwayNetaddr;
  sys_conf.net_mask = DefaultNetmask;
  sys_conf.sw_version = SSBL_VERSION_NUMBER;
  sys_conf.model_enum = X120_ULTRA_MODEL_ENUM;

  return XST_SUCCESS;
}

static void set_boot_info_defaults() {
  appimg_boot_info.boot_auto = 0;
  appimg_boot_info.jmp_from_app = 0;
  appimg_boot_info.newly_booted = 0;
  appimg_boot_info.appimg_updated = 0;
  appimg_boot_info.appimg_size = 0;
  appimg_boot_info.psi = BOOT_INFO_PSI;
}

XStatus read_boot_info() {
  XStatus status;

  status = QspiFlashRead(&flash_dev, BOOT_INFO_OFFSET,
                         &appimg_boot_info, sizeof(appimg_boot_info));

  if (status != XST_SUCCESS) {
    xil_printf("Unable to read boot info from flash\r\n");
    return status;
  }

  if (appimg_boot_info.psi != BOOT_INFO_PSI) {
    set_boot_info_defaults();

    status = QspiFlashWrite(&flash_dev, BOOT_INFO_OFFSET,
                            (u8 *)&appimg_boot_info, sizeof(appimg_boot_info));
  }

  return status;
}