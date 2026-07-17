
#pragma once

#include <spad_trg_ctl.h>
#include <stdbool.h>

#define ZONE_LUT_TRG_COUNT 16

struct spad_trg_ctl_zone_lut {
  // interval between SSync and 1st trigger_i
  uint32_t t_trg_s : 12;
  uint32_t n_slot : 14;
  uint32_t n_trg_i : 6;

  // trigger controls
  struct {
    uint32_t t_trg : 12; ///< TRG_I period
    uint32_t t_trgh : 8;  ///< TRG_I pulse width
    uint32_t trig_l1_ofst : 7;  ///< TRG_I rise offset
    uint32_t enc : 1;
    uint32_t sel : 4;
  } trgs[ZONE_LUT_TRG_COUNT];

  struct
  {
    uint32_t t_ptrge : 12; ///< PST_TRG pulse rise to SSYNC drop
    uint32_t t_ptrgh : 8;  ///< PST_TRG pulse width
    uint32_t t_ptrgs : 7;  ///< TRG_I pulse rise to PST_TRG pulse rise
    uint32_t enc : 1;
    uint32_t sel : 4;
  } pst_trg;

  uint32_t t_ssync_l; ///< only lsb 20bits effective
};

struct spad_trg_ctl_lut_v2 {
  // interval between FSync and 1st SSync
  uint32_t t_ssync_s;

  struct spad_trg_ctl_zone_lut non_roi_lut;

  uint32_t t_ssync_e;

  uint32_t t_fsync_l;

  struct spad_trg_ctl_zone_lut roi_lut;
};

#define SPAD_TRG_CTL_REGOFFSET(a)             ((a) * 4)

#define SPAD_TRG_CTL_s00_axi_SLV_REG5_OFFSET  SPAD_TRG_CTL_REGOFFSET(5)
#define SPAD_TRG_CTL_s00_axi_SLV_REG10_OFFSET SPAD_TRG_CTL_REGOFFSET(10)
#define SPAD_TRG_CTL_s00_axi_SLV_REG11_OFFSET SPAD_TRG_CTL_REGOFFSET(11)
#define SPAD_TRG_CTL_s00_axi_SLV_REG12_OFFSET SPAD_TRG_CTL_REGOFFSET(12)
#define SPAD_TRG_CTL_s00_axi_SLV_REG13_OFFSET SPAD_TRG_CTL_REGOFFSET(13)
#define SPAD_TRG_CTL_s00_axi_SLV_REG14_OFFSET SPAD_TRG_CTL_REGOFFSET(14)
#define SPAD_TRG_CTL_s00_axi_SLV_REG62_OFFSET SPAD_TRG_CTL_REGOFFSET(62)

extern struct spad_trg_ctl_lut imx4x9_sigctrl_config;

void imx4x9_trg_ctrl_lut_sync(void);

void imx4x9_trg_ctrl_config(void);

bool spad_trg_ctrl_enabled(void);

int imx4x9_process_new_config(void);