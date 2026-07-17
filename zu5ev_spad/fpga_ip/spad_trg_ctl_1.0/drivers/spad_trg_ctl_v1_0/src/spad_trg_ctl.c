

/***************************** Include Files *******************************/
#include "spad_trg_ctl.h"

/************************** Function Definitions ***************************/

void spad_trg_ctl_config(uintptr_t base, bool generate_enable,
                           bool sw_fsync_override, bool encoder_check,
                           bool enc_dir_invert)
{
  uint32_t config = 0;
  if (generate_enable)
    config |= SPAD_TRG_CTL_CONFIG_GENERATE_ENABLE_MASK;

  if (sw_fsync_override)
    config |= SPAD_TRG_CTL_CONFIG_SOFTWARE_FSYNC_OVERRIDE_MASK;

  if (encoder_check)
    config |= SPAD_TRG_CTL_CONFIG_SOFTWARE_ENC_CHECK_MASK;

  if (enc_dir_invert)
    config |= SPAD_TRG_CTL_CONFIG_ENCODER_DIR_INVERT_MASK;

  spad_trg_ctl_write_reg(base, SPAD_TRG_CTL_s00_axi_SLV_REG0_OFFSET, config);
}

void spad_trg_ctl_set_enc_increment(uintptr_t base, uint16_t enc_incr)
{
  spad_trg_ctl_write_reg(base, SPAD_TRG_CTL_s00_axi_SLV_REG1_OFFSET, enc_incr);
}

void spad_trg_ctl_set_prob_trig_count(uintptr_t base, uint32_t trig_count)
{
  if (trig_count > 16)
    trig_count = 16;

  spad_trg_ctl_write_reg(base, SPAD_TRG_CTL_s00_axi_SLV_REG2_OFFSET, trig_count);
}

void spad_trg_ctl_sync_fire_lut(uintptr_t base,
                                const struct spad_trg_ctl_lut *lut)
{
  int word_size        = sizeof(struct spad_trg_ctl_lut) / 4;
  const uint32_t *wptr = (const uint32_t *)lut;
  for (int i = 0; i < word_size; ++i) {
    spad_trg_ctl_write_reg(base, SPAD_TRG_CTL_FIRE_LUT_REG_OFFSET + i * 4,
                           wptr[i]);
  }
}
