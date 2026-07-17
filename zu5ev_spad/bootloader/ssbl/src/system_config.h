#pragma once

#include <assert.h>
#include "lwip/ip.h"
#include "xil_types.h"
#include "xstatus.h"

#define X120_ULTRA_MODEL_ENUM (33)

#define SYS_CONFIG_PSI      0x44415053
#define SYS_CONFIG_OFFSET   0x1000000         // 16MB
#define SYS_CONFIG_SIZE     sizeof(sys_conf)

#define BOOT_INFO_OFFSET    0x780000         // 7.5MB offset
#define BOOT_INFO_PSI       0x544f4f42

struct SystemConfig_s {
  u32        sw_version;
  u32        model_enum;
  u32        serial_number;
  u8         src_mac[6];
  u8         padded[2];
  ip_addr_t  src_ip;
  ip_addr_t  gate_way;
  ip_addr_t  net_mask;
  ip_addr_t  dst_ip;
  u16        src_port;
  u16        dst_port;
  u8         opaques[4096 - 44];
  u32        psi;
};

typedef struct SystemConfig_s SystemConfig;

static_assert(sizeof(SystemConfig) == 4096,
              "size of SystemConfig is 4KB");

struct BootInfo_s {
  u16 jmp_from_app;    // set by app before jumping to ssbl to ssbl
  u16 boot_auto;       // app set this field to 1 when new app is booted for the first time
  u16 newly_booted;    // write by ssbl and clear by app to indicate a handshake
  u16 appimg_updated;  // set by ssbl when OTA is done
  u32 appimg_size;
  u8  digest[16];
  u32 unused[120];
  u32 psi;
};

typedef struct BootInfo_s BootInfo;

static_assert(sizeof(BootInfo) == 128*4,
              "size of BootInfo is 512B");

extern SystemConfig sys_conf;

extern BootInfo appimg_boot_info;

XStatus read_system_config();

XStatus read_boot_info();