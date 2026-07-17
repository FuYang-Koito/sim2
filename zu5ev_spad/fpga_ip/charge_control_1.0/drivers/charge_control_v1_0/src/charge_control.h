
#ifndef CHARGE_CONTROL_H
#define CHARGE_CONTROL_H

/****************** Include Files ********************/
#include "xil_io.h"
#include "xil_types.h"
#include "xstatus.h"

#define CHARGE_CONTROL_LASER_COUNT (38)
#define CHARGE_CONTROL_MAX_CHG_NUM (16)

#define CHARGE_CONTROL_CTRL_REGS_OFFSET            (96*1024)

#define CHARGE_CONTROL_CTRL_REG_ADDR(a)            (CHARGE_CONTROL_CTRL_REGS_OFFSET+(a)*4)

#define CHARGE_CONTROL_s00_axi_SLV_REG384_OFFSET   (CHARGE_CONTROL_CTRL_REGS_OFFSET+384*4)
#define CHARGE_CONTROL_s00_axi_SLV_REG385_OFFSET   (CHARGE_CONTROL_CTRL_REGS_OFFSET+385*4)
#define CHARGE_CONTROL_s00_axi_SLV_REG387_OFFSET   (CHARGE_CONTROL_CTRL_REGS_OFFSET+387*4)

#define CHARGE_CONTROL_TABLE_MAX_ENTRY_COUNT       (CHARGE_CONTROL_CTRL_REGS_OFFSET/4)

#define CHARGE_CONTROL_TABLE_BASE_OFFSET   0

#define CHARGE_CONTROL_CHNLMASK_REG_OFFSET      CHARGE_CONTROL_CTRL_REG_ADDR(389)
#define CHARGE_CONTROL_TXCTL_REG_OFFSET         CHARGE_CONTROL_CTRL_REG_ADDR(386)
#define CHARGE_CONTROL_PWRLVL_REG_OFFSET        CHARGE_CONTROL_CTRL_REG_ADDR(387)
#define CHARGE_CONTROL_CHGCTL_REG_OFFSET        CHARGE_CONTROL_CTRL_REG_ADDR(388)
#define CHARGE_CONTROL_PRB_PWRLVL_REG_OFFSET    CHARGE_CONTROL_CTRL_REG_ADDR(391)

#define CHARGE_CONTROL_LASER_PWRLVL_REG_OFFSET     CHARGE_CONTROL_CTRL_REG_ADDR(512)
#define CHARGE_CONTROL_LASER_PWRLVL_REG_SIZE       ((CHARGE_CONTROL_LASER_COUNT+3)/4)
#define CHARGE_CONTROL_LASER_PWR_CLAMP_REG_OFFSET  CHARGE_CONTROL_CTRL_REG_ADDR(528)

/**************************** Type Definitions *****************************/
#define ChargeControlWriteReg(base, offset, data) \
  Xil_Out32((base) + (offset), data)

#define ChargeControlReadReg(base, offset) Xil_In32((base) + (offset))

/// @brief Set # of TRG_I config per S_SYNC for both main and probing
/// @param base base address of charge controller
/// @param main_ref number of reference TRG_I pulses to send for each main S_SYNC pulse
/// @param main_act number of active TRG_I pulses to send for each main S_SYNC pulse
/// @param probing_ref number of reference TRG_I pulses to send for each probing S_SYNC pulse
/// @param probing_act number of active TRG_I pulses to send for each probing S_SYNC pulse
void ChargeControlSetTirggerCounts(
  uintptr_t base, u8 main_ref, u8 main_act, u8 probing_ref, u8 probing_act);

/// @brief Write to charging table at given range
/// @param base base address of charge controller
/// @param charge_table pointer to the charging table data
/// @param offset start index to write
/// @param count # of entries to write
/// @return # of entries actually written
int ChargeControlWirteChargeTable(
  uintptr_t base, const u32 *charge_table, int offset, int count);


/// @brief Set the laser on off mask
/// @param base base address of charge controller
/// @param mask mask value with each bit indicating channel is on or off (1: on, 0: off) and
///             bit offset is the implicit channel number
void ChargeControlWirteChannelOnMask(uintptr_t base, u64 mask);

/// @brief Set laser power level and mode
/// @param base base address of charge controller
/// @param power power level
/// @param is_auto enable auto power or not
void ChargeControlSetPower(uintptr_t base, u8 power, u8 is_auto);

/// @brief Set laser power level for probing laser fire
/// @param base base address of charge controller
/// @param power power level
void ChargeControlSetProbingPower(uintptr_t base, u8 power);

/// @brief Write new power level to be used for PL laser charging in auto-power mode
/// @param base base address of charge controller
/// @param powers pointer to an array of laser powers
/// @param count number of powers in the array
/// @return number of items taken
int ChargeControlWriteLaserAutoPowerLevels(uintptr_t base, const u32 *powers, int count);

/// @brief Write max power levels clamp for each laser in auto-power mode
/// @param base base address of charge controller
/// @param max_powers pointer to an array of laser powers
/// @param count number of powers in the array
/// @return number of items taken
int ChargeControlWriteLaserPowerLevelClamps(uintptr_t base, const u32 *max_powers, int count);

#endif  // CHARGE_CONTROL_H
