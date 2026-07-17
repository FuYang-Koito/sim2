
#pragma once

#include <assert.h>
#include "xstatus.h"

#define BOOT_INFO_OFFSET    0x780000         // 7.5MB offset
#define BOOT_INFO_PSI       0x544f4f42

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

extern BootInfo appimg_boot_info;

XStatus read_boot_info();

XStatus likely_set_boot_auto();

XStatus unset_boot_auto();