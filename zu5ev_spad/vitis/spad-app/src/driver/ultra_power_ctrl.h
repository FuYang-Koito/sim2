
#pragma once

#include <stdbool.h>
#include <assert.h>
#include "xil_types.h"
#include "xstatus.h"

struct UltraLaserPowerController_s {
  uintptr_t charging_ctrl_base;  // base address for charge_control IP block
  uintptr_t power_ctrl_base;     // base address for ultra power controller IP block
  uintptr_t spad_trig_ctrl_base; // base address for SPAD trigger controller IP block
  bool inited;
};

typedef union PowerConfigTableEntry_u {
  struct {
    u32 signal_level : 24;
    u32 power_offset : 8;  // this is signed field!
  };

  s8 bytes[4];

  u32 u;
} PowerConfigTableEntry;

static_assert(sizeof(PowerConfigTableEntry) == 4,
              "size of PowerConfigTableEntry must be 4");

typedef struct UltraLaserPowerController_s UltraLaserPowerController;


/// @brief Initialize power controller instance
/// @param pc pointer to a power controller instance
/// @return always XST_SUCCESS
XStatus UltraLaserPowerController_Init(UltraLaserPowerController *pc);

/// @brief Set the threshold to trigger power sub-table switch
/// @param pc pointer to a power controller instance
/// @param threshold thresh. used to compare against `ref_max_intensity` in each pixel
/// @return XST_SUCCESS
XStatus UltraLaserPowerController_SetThreshold(
  UltraLaserPowerController *pc, u16 threshold);

/// @brief Enable or disable power control
/// @param pc pointer to a power controller instance
/// @param e enable or not
/// @return always XST_SUCCESS
XStatus UltraLaserPowerController_SetEnable(
  UltraLaserPowerController *pc, bool e);

/// @brief Load tx to rx channel mapping
/// @param pc pointer to a power controller instance
/// @param map pointer to the mapping data
/// @param count valid # of words in given data
/// @return XST_SUCCESS | XST_FAILURE
XStatus UltraLaserPowerController_LoadChannelMapping(
  UltraLaserPowerController *pc, u32 *map, u32 count);

/// @brief Configure everything according to latest `system_config`
/// @param pc pointer to a power controller instance
void UltraLaserPowerController_Sync(UltraLaserPowerController *pc);

/// @brief Write power config table PL charge control instance
/// @param pc pointer to a power controller instance
/// @param tab pointer to power config table
/// @param count # of entry to write
/// @return XST_SUCCESS
XStatus UltraLaserPowerController_LoadPowerConfigTable(
  UltraLaserPowerController *pc, const u32 *tab, u32 count);

/// @brief Write to reference charging table stored in charge control module
/// @param pc pointer to a power controller instance
/// @param tab pointer to probe charging table
/// @param offset offset into table
/// @param count number of entries in `tab`
/// @return number of entries loaded
int ChargeControlWriteRefChargeTable(
  UltraLaserPowerController *pc, const u32 *tab, int offset, int count
);