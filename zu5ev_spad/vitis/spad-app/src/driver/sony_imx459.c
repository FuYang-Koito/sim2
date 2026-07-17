#include <stdbool.h>
#include <string.h>
#include <sleep.h>

#include <peripheral.h>
#include <system_config.h>
#include <utils.h>
#include <gpio.h>
#include <driver/imx4x9_ic2.h>
#include <driver/imx4x9_signal_ctrl.h>
#include "sony_imx459.h"
#include "sony_imx459_reg.h"

static bool imx459_state_active = false;

static inline u8 get_devsts(void)
{
  u8 state;

  if (XiicRead(&iic_cis, SONY_IMX459_DEVSTS_REG_OFFSET, &state, 1) != XST_SUCCESS)
    state = 255;

  usleep(10);

  return state;
}

static void imx459_wait_standby_state(void)
{
  int state = get_devsts();

  while (state != SONY_IMX459_DEVSTS_STANDBY) {
    usleep(50);
    state = get_devsts();
  }
}

static void imx459_wait_active_state(void)
{
  int state = get_devsts();
  int counter = 0;

  while (state != SONY_IMX459_DEVSTS_ACTIVE && counter++ < 10000) {
    usleep(50);
    state = get_devsts();
  }
}

void imx459_digital_test(void)
{
  imx4x9_reg_write8(SONY_IMX459_STANDBY_REG_OFFSET,
                    SONY_IMX459_STANDBY_REG_TRANS_TO_DIG_TEST);
}

void imx459_analog_test(void)
{
  imx4x9_reg_write8(SONY_IMX459_STANDBY_REG_OFFSET,
                    SONY_IMX459_STANDBY_REG_TRANS_TO_ANA_TEST);
}

/// @brief Transition into Initial2 state which is only needed
///         when setting state to active
static void imx459_set_initial2_state(void)
{
  imx4x9_reg_write8(SONY_IMX459_STANDBY_REG_OFFSET,
                    SONY_IMX459_STANDBY_REG_TRANS_TO_INITIAL2);
}

u8 imx459_get_devsts(void) {
  return get_devsts();
}

void imx459_set_mipi_test_mode(uint8_t mode)
{
  imx4x9_reg_write8(0x09E2, mode);
}

int imx459_set_active_state(void)
{
  if (imx459_state_active) {
    // already in active state
    return 0;
  }
  imx459_wait_standby_state();
  imx459_set_initial2_state();
  // after initial2, device auto transits to active state, where COMM only
  // enabled during F_Sync high, thus we skip the confirmation here. Instead,
  // put a blindly 5ms wait
  usleep(5 * 1000);
  imx459_wait_active_state();
  imx459_state_active = true;
  sys_conf.imx4x9_devsts_active = IMX_DEVST_ACTIVE;
  return 0;
}

int imx459_set_standby_state(void)
{
  if (!imx459_state_active) {
    // should already be in standby state
    return 0;
  }
  imx4x9_reg_write8(SONY_IMX459_STANDBY_REG_OFFSET,
                    SONY_IMX459_STANDBY_REG_TRANS_TO_STANDBY);
  // device transits to standby after the falling edge of the f_sync.
  // The external caller would confirm the device status
  usleep(5 * 1000);
  imx459_state_active = false;
  sys_conf.imx4x9_devsts_active = IMX_DEVST_STANDBY;
  return 0;
}

void imx459_config_resync(void)
{
  imx4x9_write_and_check_16(SONY_IMX459_FS_AST_WIDTH_REG_OFFSET,
                             sys_conf.nr_slot);

  imx4x9_write_and_check_16(SONY_IMX459_SS_AST_WIDTH_REG_OFFSET,
                            sys_conf.spad_trigger_ctrl.nr_trg_i);

  imx4x9_write_and_check_16(SONY_IMX459_B_STRM_HIST_TIME_START_REG_OFFSET,
                            sys_conf.spad_hist_sample_start);
  imx4x9_write_and_check_16(SONY_IMX459_B_STRM_HIST_TIME_END_REG_OFFSET,
                            sys_conf.spad_hist_sample_end);

  if (sys_conf.spad_is_array_mode == 0x01) {
    imx4x9_write_and_check_8(SONY_IMX459_ARRAY_MODE_REG_OFFSET,
                             SONY_IMX459_ARRAY_MODE_ARRAY_MODE);
  } else {
    imx4x9_write_and_check_8(SONY_IMX459_ARRAY_MODE_REG_OFFSET,
                             SONY_IMX459_ARRAY_MODE_LINE_MODE);
  }

  if (sys_conf.spad_device_mode == SONY_IMX459_OUT_DATA_MODE_HISTOGRAM_MODE) {
    imx4x9_write_and_check_8(SONY_IMX459_G_MIPI_PACK_REG_OFFSET,
                             SONY_IMX459_G_MIPI_PACK_1_PIXEL);
    imx4x9_write_and_check_8(SONY_IMX459_OUT_DATA_MODE_REG_OFFSET,
                             SONY_IMX459_OUT_DATA_MODE_HISTOGRAM_MODE);
  } else if (sys_conf.spad_device_mode == SONY_IMX459_OUT_DATA_MODE_ECHO_MODE) {
  } else {
    // default mode to ranging mode
#if SONY_IMX459_RANGING_MODE_PIXEL_PER_MIPI_LINE == 8
    imx4x9_write_and_check_8(SONY_IMX459_G_MIPI_PACK_REG_OFFSET,
                             SONY_IMX459_G_MIPI_PACK_8_PIXELS);
#else
#error \
    "Please specify supported PIXEL PER LINE config, as it's affecting Histogram mode ADC waveform indexing"
#endif
    imx4x9_write_and_check_8(SONY_IMX459_OUT_DATA_MODE_REG_OFFSET,
                             SONY_IMX459_OUT_DATA_MODE_RANGING_MODE);
  }

  // fir
  if (sys_conf.spad_fir_use_32taps == 0) {
    imx4x9_write_and_check_8(SONY_IMX459_B_FIR_MODE_REG_OFFSET,
                             SONY_IMX459_B_FIR_MODE_16TAPS);
  } else {
    imx4x9_write_and_check_8(SONY_IMX459_B_FIR_MODE_REG_OFFSET,
                             SONY_IMX459_B_FIR_MODE_32TAPS);
  }
  for (int i = 0; i < 32; ++i) {
    imx4x9_write_and_check_8(SONY_IMX459_B_FIR_COEF_0_REG_OFFSET + i,
                             sys_conf.spad_fir_param[i]);
  }

  // encoder merge
  uint32_t rv = sys_conf.mst_enc_time_ent_ld;
  if (sys_conf.spad_device_mode == SONY_IMX459_OUT_DATA_MODE_HISTOGRAM_MODE) {
    rv |= (SONY_IMX459_PIXEL_PER_SCAN << 8);
  } else {
    rv |= ((SONY_IMX459_PIXEL_PER_SCAN /
               SONY_IMX459_RANGING_MODE_PIXEL_PER_MIPI_LINE)
              << 8);
  }
  spad_trg_ctl_write_reg(XPAR_SPAD_TRG_CTL_0_S00_AXI_BASEADDR,
                         SPAD_TRG_CTL_s00_axi_SLV_REG10_OFFSET, rv);
}

void imx459_set_ref_trigger_count(u8 num)
{
  imx4x9_write_and_check_8(SONY_IMX459_REF_TRG_NUM_REG_OFFSET, num);
}
