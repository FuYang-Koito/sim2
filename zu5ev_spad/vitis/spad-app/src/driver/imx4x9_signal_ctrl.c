
#include "utils.h"
#include "system_config.h"
#include "imx4x9_signal_ctrl.h"
#include "charge_control.h"
#include "spad_trg_ctl.h"
#include "sony_imx479.h"
#include "gpio.h"

struct spad_trg_ctl_lut imx4x9_sigctrl_config = { 0 };

void imx4x9_trg_ctrl_lut_sync(void)
{
  imx4x9_sigctrl_config.t_trg_s = 8;
  imx4x9_sigctrl_config.n_slot = sys_conf.nr_slot;
  imx4x9_sigctrl_config.n_trg_i = sys_conf.spad_trigger_ctrl.nr_trg_i;

  for (int i = 0; i < ARRAY_SIZE(imx4x9_sigctrl_config.trgs); ++i) {
    imx4x9_sigctrl_config.trgs[i].t_trg =
      MIN(sys_conf.spad_trigger_ctrl.t_trg, 0xfff);
  }

  // PST_TRG config
  imx4x9_sigctrl_config.pst_trg.t_ptrgs = 127; // 100ns (TRI_I end to PST_TRG rise interval)
  imx4x9_sigctrl_config.pst_trg.t_ptrgh = 15;  // 150ns (PST_TRG pulse width, min 100ns)
  imx4x9_sigctrl_config.pst_trg.t_ptrge = 20; // 200ns (PST_TRG drop to S_SYNC drop, min 125ns)

  imx4x9_sigctrl_config.t_ssync_l =
    MIN(sys_conf.spad_trigger_ctrl.t_ssyn, 0xfffff);

  imx4x9_sigctrl_config.t_fsync_l =
    MIN(sys_conf.spad_sw_trigger_period, 0xfffff);
}

bool spad_trg_ctrl_enabled(void) {
  u32 rv = spad_trg_ctl_read_reg(
    XPAR_SPAD_TRG_CTL_0_S00_AXI_BASEADDR, SPAD_TRG_CTL_s00_axi_SLV_REG0_OFFSET);

  return (rv & SPAD_TRG_CTL_CONFIG_GENERATE_ENABLE_MASK) != 0;
}

void imx4x9_trg_ctrl_write_lut(UINTPTR base,
                               const struct spad_trg_ctl_lut *lut)
{
  int n = sizeof(*lut) / 4;
  const uint32_t *lutconf = (const uint32_t *)lut;

  for (int i = 0; i < n; ++i) {
    spad_trg_ctl_write_reg(base, SPAD_TRG_CTL_FIRE_LUT_REG_OFFSET + i * 4,
                           lutconf[i]);
  }
}

void spad_trg_ctl_set_enc_increments(UINTPTR base, u32 enc_inc, u32 enc_inc_roi)
{
  u32 value = ((enc_inc_roi & 0xffff) << 16) | (enc_inc & 0xffff);

  spad_trg_ctl_write_reg(base,
                         SPAD_TRG_CTL_s00_axi_SLV_REG1_OFFSET,
                         value);
}

void spad_trg_ctl_configure_roi(UINTPTR base, int32_t lower, int32_t upper, bool enabled)
{
  spad_trg_ctl_write_reg(base,
                         SPAD_TRG_CTL_s00_axi_SLV_REG13_OFFSET,
                         (u32)lower);

  spad_trg_ctl_write_reg(base,
                         SPAD_TRG_CTL_s00_axi_SLV_REG14_OFFSET,
                         (u32)upper);

  u32 lines = sys_conf.roi_num_lines;
  u32 max_lines = sys_conf.single_laser_col_enable != 0 ? sys_conf.nr_slot : sys_conf.nr_slot / 2;

  if (lines > max_lines) {
    lines = max_lines / 2;
  }

  u32 val = lines * sys_conf.spad_trg_enc_incr_roi;

  spad_trg_ctl_write_reg(base,
                         SPAD_TRG_CTL_s00_axi_SLV_REG62_OFFSET, val);

  spad_trg_ctl_write_reg(base,
                         SPAD_TRG_CTL_s00_axi_SLV_REG5_OFFSET,
                         enabled ? 1 : 0);
}


void imx4x9_trg_ctrl_config(void)
{
  // resync to make sure
  imx4x9_trg_ctrl_lut_sync();

  // blindly update the host side control, due to no side effect of doing so
  imx4x9_trg_ctrl_write_lut(XPAR_SPAD_TRG_CTL_0_S00_AXI_BASEADDR,
                            &imx4x9_sigctrl_config);

  // encoder increment
  // spad_trg_ctl_write_reg(XPAR_SPAD_TRG_CTL_0_S00_AXI_BASEADDR,
  //                        SPAD_TRG_CTL_s00_axi_SLV_REG1_OFFSET,
  //                        sys_conf.spad_trg_enc_incr);
  spad_trg_ctl_set_enc_increments(
    XPAR_SPAD_TRG_CTL_0_S00_AXI_BASEADDR,
    sys_conf.spad_trg_enc_incr,
    sys_conf.spad_trg_enc_incr_roi
  );

  // non-ROI
  spad_trg_ctl_write_reg(XPAR_SPAD_TRG_CTL_0_S00_AXI_BASEADDR,
                         SPAD_TRG_CTL_s00_axi_SLV_REG11_OFFSET,
                         (u32)sys_conf.spad_trg_enc_lower);

  spad_trg_ctl_write_reg(XPAR_SPAD_TRG_CTL_0_S00_AXI_BASEADDR,
                         SPAD_TRG_CTL_s00_axi_SLV_REG12_OFFSET,
                         (u32)sys_conf.spad_trg_enc_higher);

  // ROI
  spad_trg_ctl_configure_roi(
    XPAR_SPAD_TRG_CTL_0_S00_AXI_BASEADDR,
    sys_conf.spad_trg_enc_lower_roi,
    sys_conf.spad_trg_enc_higher_roi,
    sys_conf.spad_trg_roi_enable != 0);

  bool single_laser = sys_conf.single_laser_col_enable != 0;

  u8 main_ref = sys_conf.spad_ref_pulse_count;
  u8 main_act = (u8)imx4x9_sigctrl_config.n_trg_i - main_ref;
  u8 probing_ref = single_laser ? main_ref : sys_conf.probing_ref_trig_cnt;
  u8 probing_act = single_laser ? main_act : sys_conf.probing_trig_cnt - probing_ref;

  spad_trg_ctl_set_prob_trig_count(XPAR_SPAD_TRG_CTL_0_S00_AXI_BASEADDR,
                                   probing_ref + probing_act);

  ChargeControlSetTirggerCounts(XPAR_CHARGE_CONTROL_0_S00_AXI_BASEADDR,
                                main_ref, main_act, probing_ref, probing_act);
}

static u32 prev_enc_dir = 2;

int imx4x9_process_new_config(void)
{
  if (!spad_trg_ctrl_enabled()) {
    return -1;
  }

  if (sys_conf.single_laser_col_enable != 0) {
    return -2;
  }

  u32 enc_dir = read_encoder_direction(XPAR_SPAD_TRG_CTL_0_S00_AXI_BASEADDR) ? 1 : 0;
  u32 ssync_count = read_ssync_counter(XPAR_SPAD_TRG_CTL_0_S00_AXI_BASEADDR);

  bool flip = prev_enc_dir != enc_dir;

  if (flip && ssync_count > 1 && get_cis_com_ready()) {
    // current sweep direction
    bool encdir = enc_dir != 0;

    // pre-configure for next F_SYNC (flip the direction)
    imx479_config_contexts(!encdir);

    prev_enc_dir = enc_dir;

    return 0;
  }

  return -3;
}
