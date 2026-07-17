
#include "xparameters.h"
#include "xil_io.h"
#include "ultra_power_ctrl.h"
#include "utils.h"
#include "system_config.h"
#include "charge_control.h"
#include "spad_trg_ctl.h"

#define TX2RX_MAP_REG_OFFSET      (CHARGE_CONTROL_CTRL_REGS_OFFSET + 512 * 4)
#define LASER_MODE_CONF_REG_OFFSET  (CHARGE_CONTROL_CTRL_REGS_OFFSET + 386 * 4)
#define AUTO_POWER_CFG_REG_OFFSET (CHARGE_CONTROL_CTRL_REGS_OFFSET + 388 * 4)

#define PROB_CHG_TABLE_REG_OFFSET (CHARGE_CONTROL_CTRL_REGS_OFFSET + 390 * 4)

#define POWER_LUT_CFG_REG_OFFSET  (CHARGE_CONTROL_CTRL_REGS_OFFSET + 768 * 4)

#define POWER_CTRL_CR_REG_OFFSET    0
#define POWER_CTRL_CFG_REG_OFFSET   4

#define ACTAMB_CONTROLLER_PERIOD_OFFSET  0
#define ACTAMB_CONTROLLER_DELAY_OFFSET   4
#define ACTAMB_CONTROLLER_TRG_CNT_OFFSET 8
#define ACTAMB_CONTROLLER_CTRL_OFFSET    12

#define ACTAMB_CONTROLLER_CHG_CTRL_OFFSET   16
#define ACTAMB_CONTROLLER_CHG_TIME_OFFSET   20
#define ACTAMB_CONTROLLER_CHG_TRG_OFFSET    24

#define PROB_CHG_TABLE_SIZE         (CHARGE_TABLE_LASER_COUNT * 32 * 2 / 4)

#define CHECK_DRV_STATE(d) do { \
  if (!(d)->inited)             \
    return XST_NOT_ENABLED;     \
} while (0)

XStatus UltraLaserPowerController_Init(UltraLaserPowerController *pc) {
  pc->charging_ctrl_base = XPAR_CHARGE_CONTROL_0_S00_AXI_BASEADDR;
  pc->power_ctrl_base = XPAR_AMBIENT_LASER_CONTROL_0_S_AXI_BASEADDR;
  pc->spad_trig_ctrl_base = XPAR_SPAD_TRG_CTL_0_S00_AXI_BASEADDR;
  pc->inited = true;
  return XST_SUCCESS;
}


XStatus UltraLaserPowerController_SetLaserMode(
  UltraLaserPowerController *pc, bool single_column_enable, bool column_select
) {
  CHECK_DRV_STATE(pc);

  u32 rv = single_column_enable ? 1 : 0;

  if (column_select)
    rv |= 0x100;

  Xil_Out32(pc->charging_ctrl_base + LASER_MODE_CONF_REG_OFFSET,
            rv);

  // spad_trg_ctl_set_laser_mode(pc->spad_trig_ctrl_base, single_column_enable);

  return XST_SUCCESS;
}

int ChargeControlWriteRefChargeTable(
  UltraLaserPowerController *pc, const u32 *tab, int offset, int count
)
{
  uintptr_t base = pc->charging_ctrl_base + CHARGE_CONTROL_CTRL_REG_ADDR(1024);

  if (count > PROB_CHG_TABLE_SIZE - offset)
    count = PROB_CHG_TABLE_SIZE - offset;

  for (int i = 0, e = offset * 4; i < count; i++, e += 4)
  {
    Xil_Out32(base + e, tab[i]);
  }

  return count;
}


/// @brief Set active ambient illumation trigger timing config
/// @param register_base base address of ambient laser controller driver module
/// @param period period in cycles of 10ns
/// @param start_delay offset from start of period to rising of trigger pulse
/// @param twidth trigger pulse width
/// @param trigger_count number of triggers in a sequence
/// @return 0 if success otherwise error
static int AciveAmbientSetTriggerConfig(
  uintptr_t register_base, u16 period, u16 start_delay, u16 twidth, u16 trigger_count
)
{
  u32 rv;

  Xil_Out32(register_base + ACTAMB_CONTROLLER_CTRL_OFFSET, 0);

  dmb();

  u16 end_delay = start_delay + twidth;

  if (trigger_count < 1)
    return -1;

  if (twidth > 10)
    return -2;

  if (start_delay > period || end_delay > period)
    return -3;

  rv = period;

  Xil_Out32(register_base + ACTAMB_CONTROLLER_PERIOD_OFFSET, rv);

  rv = end_delay;
  rv = (rv << 16) | start_delay;

  Xil_Out32(register_base + ACTAMB_CONTROLLER_DELAY_OFFSET, rv);

  rv = trigger_count;

  Xil_Out32(register_base + ACTAMB_CONTROLLER_TRG_CNT_OFFSET, rv);

  dmb();

  Xil_Out32(register_base + ACTAMB_CONTROLLER_CTRL_OFFSET, 1);

  return 0;
}

/// @brief Set active ambient illumation charge/fire timing config
/// @param register_base base address of ambient laser controller driver module
/// @param charging_time number of cycles to charge (in 2ns resolution)
/// @param charging_period send trigger/fire pulse after this cycles (in 10ns resolution)
/// @param trig_o_width trigger/fire pulse width in cycles of 10ns
/// @param enable enable laser charging or not
/// @return 0 if success otherwise error
static int AciveAmbientSetChargingConfig(
  uintptr_t register_base, u16 charging_time, u16 charging_period, u8 trig_o_width, bool enable
) {

  u32 rv;

  rv = ((u32)charging_period << 16) | charging_time;

  if (charging_period < charging_time / 5 + 5)
    return -1;

  Xil_Out32(register_base + ACTAMB_CONTROLLER_CHG_TIME_OFFSET, rv);

  /// @note force laser fire pulse of max 120ns wide
  if (trig_o_width > 12)
    trig_o_width = 12;

  rv = trig_o_width;

  Xil_Out32(register_base + ACTAMB_CONTROLLER_CHG_TRG_OFFSET, rv);

  dmb();

  rv = enable ? 1 : 0;

  Xil_Out32(register_base + ACTAMB_CONTROLLER_CHG_CTRL_OFFSET, rv);

  return 0;
}

static XStatus UltraLaserPowerController_SetActiveAmbientConfig(
  UltraLaserPowerController *pc, const ActiveAmbientConfig *aaconf
)
{
  uintptr_t registers_base = pc->power_ctrl_base;
  int e;

  e = AciveAmbientSetTriggerConfig(
    registers_base, aaconf->trigger_period, aaconf->start_delay, 8, aaconf->trigger_count);

  if (e != 0) {
    return XST_FAILURE;
  }

  e = AciveAmbientSetChargingConfig(
    registers_base, aaconf->charging_time, aaconf->charging_period,
    aaconf->fire_signal_width, aaconf->charging_enabled
  );

  return e != 0 ? XST_FAILURE : XST_SUCCESS;
}

void UltraLaserPowerController_Sync(UltraLaserPowerController *pc) {
  ActiveAmbientConfig aaconf;
  GetActiveAmbientConfig(&aaconf);

  UltraLaserPowerController_SetActiveAmbientConfig(pc, &aaconf);

  UltraLaserPowerController_SetLaserMode(pc,
                                         sys_conf.single_laser_col_enable != 0,
                                         sys_conf.laser_column_select != 0);
}