/***************************** Include Files *******************************/
#include "charge_control.h"

#define MIN(a, b)    (a) < (b) ? (a) : (b)

/************************** Function Definitions ***************************/
void ChargeControlSetTirggerCounts(
  uintptr_t base, u8 main_ref, u8 main_act, u8 probing_ref, u8 probing_act)
{
  union {
    u8 bytes[4];
    u32 u;
  } value __attribute__((aligned(4)));

  value.bytes[0] = MIN(main_act, CHARGE_CONTROL_MAX_CHG_NUM);
  value.bytes[1] = MIN(probing_act, CHARGE_CONTROL_MAX_CHG_NUM);
  value.bytes[2] = MIN(main_ref, CHARGE_CONTROL_MAX_CHG_NUM);
  value.bytes[3] = MIN(probing_ref, CHARGE_CONTROL_MAX_CHG_NUM);

  ChargeControlWriteReg(base, CHARGE_CONTROL_s00_axi_SLV_REG384_OFFSET, value.u);
}

int ChargeControlWirteChargeTable(
  uintptr_t base, const u32 *charge_table, int offset, int count)
{
  if (count > CHARGE_CONTROL_TABLE_MAX_ENTRY_COUNT - offset)
    count = CHARGE_CONTROL_TABLE_MAX_ENTRY_COUNT - offset;

  for (int i = 0, e = offset * 4; i < count; i++, e += 4) {
    ChargeControlWriteReg(base,
                             CHARGE_CONTROL_TABLE_BASE_OFFSET + e,
                             charge_table[i]);
  }

  return count;
}

void ChargeControlWirteChannelOnMask(uintptr_t base, u64 mask)
{
  const u32 *msk = (const u32 *)&mask;
  // LSB 32 bits
  ChargeControlWriteReg(base, CHARGE_CONTROL_CHNLMASK_REG_OFFSET, msk[0]);
  // MSB 32 bits
  ChargeControlWriteReg(base, CHARGE_CONTROL_CHNLMASK_REG_OFFSET + 4, msk[1]);
}

void ChargeControlSetPower(uintptr_t base, u8 power, u8 is_auto)
{
  u32 rv = power;

  if (is_auto != 0)
    rv |= 0x80000000;

  ChargeControlWriteReg(base, CHARGE_CONTROL_PWRLVL_REG_OFFSET, rv);
}

void ChargeControlSetProbingPower(uintptr_t base, u8 power)
{
  ChargeControlWriteReg(base, CHARGE_CONTROL_PRB_PWRLVL_REG_OFFSET, power & 0x1F);
}


int ChargeControlWriteLaserAutoPowerLevels(
  uintptr_t base, const u32 *powers, int count
)
{
  int i;

  if (count > CHARGE_CONTROL_LASER_PWRLVL_REG_SIZE)
    count = CHARGE_CONTROL_LASER_PWRLVL_REG_SIZE;

  u32 offset = CHARGE_CONTROL_LASER_PWRLVL_REG_OFFSET;

  for (i = 0; i < count; i++, offset += 4)
    ChargeControlWriteReg(base, offset, powers[i]);

  return i;
}

int ChargeControlWriteLaserPowerLevelClamps(
  uintptr_t base, const u32 *max_powers, int count
)
{
  int i;

  if (count > CHARGE_CONTROL_LASER_PWRLVL_REG_SIZE)
    count = CHARGE_CONTROL_LASER_PWRLVL_REG_SIZE;

  u32 offset = CHARGE_CONTROL_LASER_PWR_CLAMP_REG_OFFSET;

  for (i = 0; i < count; i++, offset += 4)
    ChargeControlWriteReg(base, offset, max_powers[i]);

  return i;
}