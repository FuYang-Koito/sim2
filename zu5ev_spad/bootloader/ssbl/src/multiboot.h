#pragma once

#include "xil_types.h"

#define MULTIBOOT_STRIDE     (32 * 1024)  // 32KB
#define APPIMG_FLASH_OFFSET  0x800000     // 8MB

// this is the multiboot value for application image
#define APPIMG_MBVALUE       (APPIMG_FLASH_OFFSET/MULTIBOOT_STRIDE)

/// @brief Update multiboot register
/// @param mbvalue value to write
void Ssbl_UpdateMultiBoot(u32 mbvalue);

/// @brief Boot up after OTA is done
void Ssbl_BootNewApp();

/// @brief Boot up right after power on
void Ssbl_BootAuto();