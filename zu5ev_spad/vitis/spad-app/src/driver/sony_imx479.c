#include <sleep.h>
#include <system_config.h>
#include <utils.h>
#include <peripheral.h>
#include <gpio.h>
#include <driver/imx4x9_ic2.h>
#include <driver/imx4x9_signal_ctrl.h>

#include "sony_imx479_reg.h"
#include "sony_imx479.h"

typedef struct IMX479CtxRegisters_s {
  u16 hbin_base;
  u16 hoffset_base;
  u16 vbin_base;
  u16 fir_coef_base;
  u16 ss_ast_width_base;
  u16 ref_trg_num_base;
  u16 echo_dist_order_num_base;
  u8 *trig_num;
  u8 *ref_trig_num;
} IMX479CtxRegisters;

static const IMX479CtxRegisters ctxa_registers = {
  .hbin_base = 0x0704,
  .hoffset_base = SONY_IMX479_H_ROI_OFFSET_0_A_REG_OFFSET,
  .vbin_base = 0x0744,
  .fir_coef_base = 0x1228,
  .ss_ast_width_base = 0x0DB8,
  .ref_trg_num_base = 0x00A8,
  .echo_dist_order_num_base = 0x11DC,
  .trig_num = &sys_conf.probing_trig_cnt,
  .ref_trig_num = &sys_conf.probing_ref_trig_cnt,
};

static const IMX479CtxRegisters ctxb_registers = {
  .hbin_base = 0x0714,
  .hoffset_base = SONY_IMX479_H_ROI_OFFSET_0_B_REG_OFFSET,
  .vbin_base = 0x0754,
  .fir_coef_base = 0x1234,
  .ss_ast_width_base = 0x0DBA,
  .ref_trg_num_base = 0x00A9,
  .echo_dist_order_num_base = 0x11DD,
  .trig_num = &sys_conf.spad_trigger_ctrl.nr_trg_i,
  .ref_trig_num = &sys_conf.spad_ref_pulse_count,
};

static const IMX479CtxRegisters ctxc_registers = {
  .hbin_base = 0x0724,
  .hoffset_base = 0x07C1,
  .vbin_base = 0x0764,
  .fir_coef_base = 0x1240,
  .ss_ast_width_base = 0x0DBC,
  .ref_trg_num_base = 0x00AA,
  .echo_dist_order_num_base = 0x11DE,
  .trig_num = &sys_conf.probing_trig_cnt,
  .ref_trig_num = &sys_conf.probing_ref_trig_cnt,
};

static bool imx479_state_active = false;

#if 0
/// @brief Set all horizontal binning factors
/// @param fac number of SPAD-pixel
static void imx479_set_h_binning_factors(u8 fac)
{
  for (u16 i = 0; i < SONY_IMX479_ACTIVE_REGION_COUNT; i++)
    imx4x9_write_and_check_8(SONY_IMX479_H_BINNING_FACTOR_0_A_REG_OFFSET + i, fac);
}

/// @brief Set all horizontal ROI offsets
/// @param hoff Starting point in the H direction of the active area region
static void imx479_set_h_roi_offsets(u8 hoff)
{
  for (u16 i = 0; i < SONY_IMX479_ACTIVE_REGION_COUNT; i++)
    imx4x9_write_and_check_8(SONY_IMX479_H_ROI_OFFSET_0_A_REG_OFFSET + i, hoff);
}
#endif

static void imx479_set_context_preset(const IMX479CtxRegisters *ctx_registers, int ab)
{
  u8 data[SONY_IMX479_ACTIVE_REGION_COUNT];
  // H Binning
  memset(data, sys_conf.laser_spad_hbins[ab], sizeof(data));
  imx4x9_reg_try_write_bytes(ctx_registers->hbin_base, data, sizeof(data));

  // V Binning (all 3 SPADs)
  memset(data, 0, sizeof(data));
  imx4x9_reg_try_write_bytes(ctx_registers->vbin_base, data, sizeof(data));

  // FIR coefficients
  imx4x9_reg_try_write_bytes(ctx_registers->fir_coef_base, sys_conf.spad_fir_param, 11);
  // TRG_I generated per S_SYNC
  imx4x9_reg_write16(ctx_registers->ss_ast_width_base, *ctx_registers->trig_num);
  // REF_TRG per S_SYNC
  imx4x9_reg_write8(ctx_registers->ref_trg_num_base, *ctx_registers->ref_trig_num);
  // no sorting based on distance
  imx4x9_reg_write8(ctx_registers->echo_dist_order_num_base, 0);
}

void imx479_config_resync(void)
{
  imx4x9_write_and_check_16(SONY_IMX479_FS_AST_WIDTH_REG_OFFSET,
                            sys_conf.nr_slot);

  // imx4x9_write_and_check_16(SONY_IMX479_ss_ast_width_A_REG_OFFSET,
  //                           sys_conf.spad_trigger_ctrl.nr_trg_i);

  imx4x9_write_and_check_16(SONY_IMX479_R_OUTPUT_HIST_START_REG_OFFSET,
                            sys_conf.spad_hist_sample_start);
  imx4x9_write_and_check_16(SONY_IMX479_R_OUTPUT_HIST_END_REG_OFFSET,
                            sys_conf.spad_hist_sample_end);

  imx479_set_hard_distmask(sys_conf.distmask);

  // imx479_set_h_binning_factors(sys_conf.h_bin_factor);

  // imx479_set_h_roi_offsets(sys_conf.h_roi_offset);

  /// @note IMX479 only support line mode!

  if (sys_conf.spad_device_mode == SONY_IMX479_OUT_DATA_MODE_HISTOGRAM_MODE) {
    imx4x9_write_and_check_8(SONY_IMX479_MIPI_PACK_A_REG_OFFSET,
                             1);
    imx4x9_write_and_check_8(SONY_IMX479_R_OUT_DATA_MODE_REG_OFFSET,
                             SONY_IMX479_OUT_DATA_MODE_HISTOGRAM_MODE);
  } else if (sys_conf.spad_device_mode == SONY_IMX479_OUT_DATA_MODE_ECHO_MODE) {
    // TODO(Tracy): support echo mode data output
  } else {
    /// @note Ranging mode use 52 pixels per MIPI line config
#if (SONY_IMX479_RANGING_MODE_PIXEL_PER_MIPI_LINE == GEN2_PIXEL_PER_LINE) && ((GEN2_PIXEL_PER_SCAN % GEN2_PIXEL_PER_LINE) == 0)
    imx4x9_write_and_check_8(SONY_IMX479_MIPI_PACK_A_REG_OFFSET,
                             SONY_IMX479_RANGING_MODE_PIXEL_PER_MIPI_LINE);
    imx4x9_write_and_check_8(SONY_IMX479_MIPI_PACK_B_REG_OFFSET,
                             SONY_IMX479_RANGING_MODE_PIXEL_PER_MIPI_LINE);
#else
#error \
    "Please specify supported PIXEL PER LINE config, as it's affecting Histogram mode ADC waveform indexing"
#endif
    imx4x9_write_and_check_8(SONY_IMX479_R_OUT_DATA_MODE_REG_OFFSET,
                             SONY_IMX479_OUT_DATA_MODE_RANGING_MODE);
  }

  /// @note IMX479 only support fixed FIR of 11-taps
  // for (int i = 0; i < 11; ++i) {
  //   imx4x9_write_and_check_8(SONY_IMX479_R_FIR_COEF_0_A_REG_OFFSET + i,
  //                            sys_conf.spad_fir_param[i]);
  // }

  // SPAD trigger control config
  u32 rv, pktline_per_ssync;

  if (sys_conf.spad_device_mode == SONY_IMX479_OUT_DATA_MODE_HISTOGRAM_MODE) {
    pktline_per_ssync = SONY_IMX479_PIXEL_PER_SCAN;
  } else {
    pktline_per_ssync = (SONY_IMX479_PIXEL_PER_SCAN /
                         SONY_IMX479_RANGING_MODE_PIXEL_PER_MIPI_LINE);
  }

  // include ambient packet liine
  pktline_per_ssync++;

  rv = (pktline_per_ssync << 8) | sys_conf.mst_enc_time_ent_ld;

  spad_trg_ctl_write_reg(XPAR_SPAD_TRG_CTL_0_S00_AXI_BASEADDR,
                         SPAD_TRG_CTL_s00_axi_SLV_REG10_OFFSET, rv);

  for (u16 i = 0; i < SONY_IMX479_ACTIVE_REGION_COUNT; i++) {
    imx4x9_reg_write8(ctxa_registers.vbin_base + i, 0);
    imx4x9_reg_write8(ctxb_registers.vbin_base + i, 0);
  }

  for (u16 i = 0; i < 11; i++) {
    imx4x9_reg_write8(ctxa_registers.fir_coef_base + i, sys_conf.spad_fir_param[i]);
    imx4x9_reg_write8(ctxb_registers.fir_coef_base + i, sys_conf.spad_fir_param[i]);
  }

  imx479_set_context_preset(&ctxa_registers, 0);
  imx479_set_context_preset(&ctxb_registers, 1);
}

u8 imx479_get_devsts(void) {
  u8 state;

  if (XiicRead(&iic_cis, SONY_IMX479_DEVSTS_REG_OFFSET, &state, 1) != XST_SUCCESS)
    state = 255;

  usleep(10);

  return state;
}

static void imx479_wait_state_standby(void)
{
  int state = imx479_get_devsts();

  while (state != SONY_IMX479_DEVSTS_STANDBY) {
    usleep(50);
    state = imx479_get_devsts();
  }
}

static void imx479_wait_state_active(void)
{
  int state = imx479_get_devsts();
  int counter = 0;

  while (state != SONY_IMX479_DEVSTS_ACTIVE && counter++ < 10000) {
    usleep(50);
    state = imx479_get_devsts();
  }
}

void imx479_digital_test(void)
{
  imx4x9_reg_write8(SONY_IMX479_STANDBY_REG_OFFSET,
                    SONY_IMX479_STANDBY_REG_TRANS_TO_DIG_TEST);
}

void imx479_analog_test(void)
{
  imx4x9_reg_write8(SONY_IMX479_STANDBY_REG_OFFSET,
                    SONY_IMX479_STANDBY_REG_TRANS_TO_ANA_TEST);
}

int imx479_set_standby_state(void) {
  if (!imx479_state_active) {
    return 0;
  }

  imx4x9_reg_write8(SONY_IMX479_STANDBY_REG_OFFSET,
                    SONY_IMX479_STANDBY_REG_TRANS_TO_STANDBY);

  // device transits to standby after the falling edge of the f_sync.
  // The external caller would confirm the device status
  usleep(5 * 1000);

  imx479_state_active = false;

  sys_conf.imx4x9_devsts_active = IMX_DEVST_STANDBY;

  return 0;
}

int imx479_set_active_state(void) {
  if (imx479_state_active) {
    return 0;
  }

  imx479_wait_state_standby();

  // Transition to initial2 state
  imx4x9_reg_write8(SONY_IMX479_STANDBY_REG_OFFSET,
                    SONY_IMX479_STANDBY_REG_TRANS_TO_INITIAL2);

  // after initial2, device auto transits to active state, where COMM only
  // enabled during F_Sync high, thus we skip the confirmation here. Instead,
  // put a blindly 5ms wait
  usleep(5 * 1000);

  // wait until state become active
  imx479_wait_state_active();

  imx479_state_active = true;

  sys_conf.imx4x9_devsts_active = IMX_DEVST_ACTIVE;

  return 0;
}


void imx479_set_mipi_test_mode(u8 mode) {
  imx4x9_write_and_check_8(SONY_IMX479_TP_MODE_REG_OFFSET, mode);
}

void imx479_set_ref_trigger_count(u8 num)
{
  imx4x9_write_and_check_8(SONY_IMX479_REF_TRG_NUM_A_REG_OFFSET, num);
}

void imx479_set_hard_distmask(u16 msk) {
  imx4x9_write_and_check_16(0x1058, 0); // Hard Distance Mask X coord
  imx4x9_write_and_check_16(0x105A, msk - 1);
  imx4x9_write_and_check_16(0x105C, msk);
  imx4x9_write_and_check_16(0x1078, 1500); // Hard Distance Mask Y thresh
  imx4x9_write_and_check_16(0x107A, 1500);
  imx4x9_write_and_check_16(0x107C, 0);
}

static void imx479_config_context_impl(
  const IMX479CtxRegisters *ctx_registers,
  u8 hbin, u8 hoffset, u8 vbin,
  const u8 *fir_coef, int taps, u16 trig_cnt, u8 ref_trg_cnt
)
{
  u8 data[SONY_IMX479_ACTIVE_REGION_COUNT];
  // H ROI offset
  memset(data, hoffset, sizeof(data));
  imx4x9_reg_try_write_bytes(ctx_registers->hoffset_base, data, sizeof(data));
}

static inline void imx479_config_context(
  bool ab, u8 hbin, u8 hoffset, u8 vbin,
  const u8 *fir_coef, int taps
) {
  const IMX479CtxRegisters *ctxreg = ab ? &ctxa_registers : &ctxb_registers;

  imx479_config_context_impl(ctxreg, hbin, hoffset, vbin, fir_coef, taps,
                             *ctxreg->trig_num, *ctxreg->ref_trig_num);
}

void imx479_config_contexts(bool mdir)
{
  // *mdir* is `false` if mirror sweep from left to right, otherwise it is `true`
  // 1. left to right scan, context A (probing) is right laser, context B (main) is left laser
  // 2. right to left scan, context A (probing) is left laser, context B (main) is right laser
  //  * sys_conf.spad_ctx_xx[0] is for left laser RX
  //  * sys_conf.spad_ctx_xx[1] is for right laser RX
  // So, when sweeping from left to right (mdir == false), context A is right laser, context B is left laser
  // When sweeping from right to left (mdir == true), context A is left laser, context B is right laser.
  bool ctxab = mdir;

  imx479_config_context(
    ctxab, sys_conf.laser_spad_hbins[0], sys_conf.laser_spad_hoffsts[0],
    0, sys_conf.spad_fir_param, 11
  );

  imx479_config_context(
    !ctxab, sys_conf.laser_spad_hbins[1], sys_conf.laser_spad_hoffsts[1],
    0, sys_conf.spad_fir_param, 11
  );
}

void imx479_enable_contexts(void)
{
  imx4x9_reg_write8(0x0164, 1); //  1: enable 3 GHz
  imx4x9_reg_write8(0x11D8, 0); //  0: not extract mean from histogram
  imx4x9_reg_write8(0x0327, 0); //  0: DO NOT use reference light (ref mode blocks random fire)
  imx4x9_reg_write8(0x1034, 0); //  bin number where reference light measurement starts
  imx4x9_reg_write16(0x0804, 460); //  trigger offset, each value 0.5 ns
  imx4x9_reg_write16(0x0806, 16); //  trigger pulse width, each value is 0.5 ns
  // imx4x9_reg_write16(0x1038, 35); //  threshold absolute clipping value

  // These values are for 5 sigma
  // intensity-based threshold, in total 32 grids
//   imx4x9_reg_write16(0x1118, 0);
//   imx4x9_reg_write16(0x111A, 25);
//   imx4x9_reg_write16(0x111C, 31);
//   imx4x9_reg_write16(0x111E, 40);
//   imx4x9_reg_write16(0x1120, 42);
//   imx4x9_reg_write16(0x1122, 46);
//   imx4x9_reg_write16(0x1124, 49);
//   imx4x9_reg_write16(0x1126, 50);
//   imx4x9_reg_write16(0x1128, 52);
//   imx4x9_reg_write16(0x112A, 53);
//   imx4x9_reg_write16(0x112C, 54);
//   imx4x9_reg_write16(0x112E, 54);
//   imx4x9_reg_write16(0x1130, 54);
//   imx4x9_reg_write16(0x1132, 54);
//   imx4x9_reg_write16(0x1134, 53);
//   imx4x9_reg_write16(0x1136, 52);
//   imx4x9_reg_write16(0x1138, 50);
//   imx4x9_reg_write16(0x113A, 49);
//   imx4x9_reg_write16(0x113C, 47);
//   imx4x9_reg_write16(0x113E, 44);
//   imx4x9_reg_write16(0x1140, 41);
//   imx4x9_reg_write16(0x1142, 38);
//   imx4x9_reg_write16(0x1144, 35);
//   imx4x9_reg_write16(0x1146, 30);
//   imx4x9_reg_write16(0x1148, 25);
//   imx4x9_reg_write16(0x114A, 19);
//   imx4x9_reg_write16(0x114C, 9);
//   imx4x9_reg_write16(0x114E, 0);
//   imx4x9_reg_write16(0x1150, 0);
//   imx4x9_reg_write16(0x1152, 0);
//   imx4x9_reg_write16(0x1154, 0);
//   imx4x9_reg_write16(0x1156, 0);

  // Enable context switching
  imx4x9_reg_write8(SONY_IMX479_CONTEXT_SW_ENABLE_REG_OFFSET, 1);

  /// TODO(Tracy): Improve register writes
  // To minimize I2C writes, pre-write right laser column RX config in context A and C,
  //  left laser column RX config context B. When mirror sweeps from left to right, we
  //  do context switch in pattern `A-B-A-B-A-`. When mirror sweeps from right to left,
  //  we do context switch in pattern `B-C-B-C`.

  // Determine the pattern, for example A-B-A-B
  // A
  imx4x9_reg_write16(0x091C, 1);
  imx4x9_reg_write16(0x091E, 1);
  imx4x9_reg_write16(0x0920, 1);
  imx4x9_reg_write16(0x0922, 1);
  imx4x9_reg_write16(0x0924, 1);
  imx4x9_reg_write16(0x0926, 1);
  // B
  imx4x9_reg_write16(0x0928, 1);
  imx4x9_reg_write16(0x092A, 1);
  imx4x9_reg_write16(0x092C, 1);
  imx4x9_reg_write16(0x092E, 1);
  imx4x9_reg_write16(0x0930, 1);
  imx4x9_reg_write16(0x0932, 1);
  // C
  imx4x9_reg_write16(0x0934, 0);
  imx4x9_reg_write16(0x0936, 0);
  imx4x9_reg_write16(0x0938, 0);
  imx4x9_reg_write16(0x093A, 0);
  imx4x9_reg_write16(0x093C, 0);
  imx4x9_reg_write16(0x093E, 0);
  // D
  imx4x9_reg_write16(0x0940, 0);
  imx4x9_reg_write16(0x0942, 0);
  imx4x9_reg_write16(0x0944, 0);
  imx4x9_reg_write16(0x0946, 0);
  imx4x9_reg_write16(0x0948, 0);
  imx4x9_reg_write16(0x094A, 0);
}

void imx479_disable_contexts(int laser_col)
{
  int ab = laser_col != 0 ? 1 : 0;

  u8 data[SONY_IMX479_ACTIVE_REGION_COUNT];

  memset(data, sys_conf.laser_spad_hoffsts[ab], sizeof(data));

  // H ROI Offset
  imx4x9_reg_try_write_bytes(ctxa_registers.hoffset_base, data, sizeof(data));
  // TRG_I generated per S_SYNC
  imx4x9_reg_write16(ctxa_registers.ss_ast_width_base, sys_conf.spad_trigger_ctrl.nr_trg_i);
  // REF_TRG per S_SYNC
  imx4x9_reg_write8(ctxa_registers.ref_trg_num_base, sys_conf.spad_ref_pulse_count);
  // Disable contex switch
  imx4x9_reg_write8(SONY_IMX479_CONTEXT_SW_ENABLE_REG_OFFSET, 0);
}
