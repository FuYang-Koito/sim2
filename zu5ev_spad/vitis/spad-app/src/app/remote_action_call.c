#include <charge_control.h>
#include <driver/imx4x9_dev.h>
#include <driver/imx4x9_ic2.h>
#include <driver/imx4x9_signal_ctrl.h>
#include <driver/sony_imx479_reg.h>
#include <driver/sony_imx479.h>
#include <gpio.h>
#include <sleep.h>
#include <spad_proc.h>
#include <system_config.h>
#include <spad_trg_ctl.h>
#include <peripheral.h>
#include "remote_action_call.h"

#define ASSERT_SPAD_CONNECTED(rc)  do { \
  if (!imx4x9_detected) {               \
    return (rc);                        \
  }                                     \
} while (0)

#define ASSERT_SPAD_CTL_DISABLED(rc)  do { \
  if (spad_trg_ctrl_enabled()) {               \
    return (rc);                        \
  }                                     \
} while (0)

struct IMX4x9RegCMD_s {
  union {
    struct {
      uint16_t addr;
      uint16_t size;
    };
    uint32_t u;
  } span;

  uint8_t data[0];
} __packed;

typedef struct IMX4x9RegCMD_s IMX4x9RegCMD;

// Forward declarations
static int imx4x9_set_active_cmd(const uint8_t *data, size_t size);
static int imx4x9_set_standby_cmd(const uint8_t *data, size_t size);
static int imx4x9_set_reg_cmd(const uint8_t *data, size_t size);
static int imx4x9_get_reg_cmd(const uint8_t *data, size_t size);
static int imx4x9_trigger_oneshot_cmd(const uint8_t *data, size_t size);

/// @brief imx4x9 registers read buffer
uint8_t imx4x9_register_read_buf[REMOTE_ACTION_CALL_MAX_ARGS_SIZE];

/// @brief all supported sub commands
static int (*subcmds[])(const uint8_t *, size_t) = {
    [SET_IMX4x9_ACTIVE_SUBCMD] = imx4x9_set_active_cmd,
    [SET_IMX4x9_STANDBY_SUBCMD] = imx4x9_set_standby_cmd,
    [SET_IMX4x9_REG_SUBCMD] = imx4x9_set_reg_cmd,
    [GET_IMX4x9_REG_SUBCMD] = imx4x9_get_reg_cmd,
    [ONESHOT_TRIGGER_SUBCMD] = imx4x9_trigger_oneshot_cmd,
};

int execute_imx4x9_subcommand(const uint8_t *data, uint32_t offset, size_t size)
{
  if (offset >= ARRAY_SIZE(subcmds)) {
    return -1;
  }

  if (subcmds[offset] == NULL) {
    return -2;
  }

  return subcmds[offset](data, size);
}

static int imx4x9_set_active_cmd(const uint8_t *data, size_t size)
{
  ASSERT_SPAD_CONNECTED(-1);
  ASSERT_SPAD_CTL_DISABLED(-2);

  imx4x9_register_access_enable();
  imx4x9_config_resync();

  /// @note this is to allow to change SPAD context switching settings
  ///       to align with Tx laser mode (single laser or laser switching)
  if (sys_conf.single_laser_col_enable != 0) {

    imx479_disable_contexts(sys_conf.laser_column_select);
  } else {
    imx4x9_reg_write8(SONY_IMX479_CONTEXT_SW_ENABLE_REG_OFFSET, 1);
  }

  imx4x9_set_active_state();
  imx4x9_register_access_disable();
  imx4x9_trg_ctrl_config();

  return 0;
}

static int imx4x9_set_standby_cmd(const uint8_t *data, size_t size)
{
  ASSERT_SPAD_CONNECTED(-1);
  ASSERT_SPAD_CTL_DISABLED(-2);

  imx4x9_register_access_enable();
  imx4x9_set_standby_state();
  imx4x9_register_access_disable();
  return 0;
}

static int imx4x9_set_reg_cmd(const uint8_t *data, size_t size)
{
  ASSERT_SPAD_CONNECTED(-1);
  ASSERT_SPAD_CTL_DISABLED(-2);

  const IMX4x9RegCMD *cmd = (const IMX4x9RegCMD *)data;

  if (size < sizeof(*cmd)) {
    return -1;
  }

  imx4x9_register_access_enable();

  for (int i = 0; i < cmd->span.size; i++) {
    imx4x9_reg_write8(cmd->span.addr + i, cmd->data[i]);
  }

  imx4x9_register_access_disable();

  return 0;
}

static int imx4x9_get_reg_cmd(const uint8_t *data, size_t size)
{
  ASSERT_SPAD_CONNECTED(-1);
  ASSERT_SPAD_CTL_DISABLED(-2);

  const IMX4x9RegCMD *cmd = (const IMX4x9RegCMD *)data;

  if (size < sizeof(*cmd)) {
    return -1;
  }

  imx4x9_register_access_enable();

  for (int i = 0; i < cmd->span.size; i++) {
    imx4x9_register_read_buf[i] = imx4x9_reg_read8(cmd->span.addr + i);
  }

  imx4x9_register_access_disable();

  return 0;
}

static int imx4x9_trigger_oneshot_cmd(const uint8_t *data, size_t size)
{
  if (sys_conf.spad_sw_trigger_en != 0 ||
      sys_conf.imx4x9_devsts_active != 0x01)
  {
    return 0;
  }

  spad_trg_ctl_config(XPAR_SPAD_TRG_CTL_0_S00_AXI_BASEADDR,
                      true, false, false,
                      sys_conf.spad_trg_enc_dir_invert);

  for (int i = 0; i < 200; i++)
    __asm__ __volatile__("nop");

  spad_trg_ctl_config(XPAR_SPAD_TRG_CTL_0_S00_AXI_BASEADDR,
                      false, false, false,
                      sys_conf.spad_trg_enc_dir_invert);

  return 0;
}
