
#ifndef SPAD_TRG_CTL_H
#define SPAD_TRG_CTL_H

/****************** Include Files ********************/

#include <assert.h>
#include <stdbool.h>
#include <xil_io.h>
#include <xil_types.h>
#include <xstatus.h>

#define SPAD_TRG_CTL_s00_axi_SLV_REG0_OFFSET  0
#define SPAD_TRG_CTL_s00_axi_SLV_REG1_OFFSET  4
#define SPAD_TRG_CTL_s00_axi_SLV_REG2_OFFSET  8
#define SPAD_TRG_CTL_SPAD_SIGNAL_SR_OFFSET    12  // F_SYNC, S_SYNC signal state
#define SPAD_TRG_CTL_ENCODER_SR_OFFSET        16

#define SPAD_TRG_CTL_CONFIG_GENERATE_ENABLE_MASK         (0x01)
#define SPAD_TRG_CTL_CONFIG_SOFTWARE_FSYNC_OVERRIDE_MASK (0x10)
#define SPAD_TRG_CTL_CONFIG_SOFTWARE_ENC_CHECK_MASK      (0x100)
#define SPAD_TRG_CTL_CONFIG_ENCODER_DIR_INVERT_MASK      (0x1000)

#define SPAD_SIGNAL_SR_F_SYNC_MASK       0x1
#define SPAD_SIGNAL_SR_S_SYNC_MASK       0x2

#define SPAD_ENC_SR_DIR_MASK             0x80000000

#define SPAD_TRG_CTL_FIRE_LUT_COUNT      (46)
#define SPAD_TRG_CTL_FIRE_LUT_REG_OFFSET (64)

#define SPAD_TRG_CTL_LUT_TRG_ENTRY_COUNT     (40)
#define SPAD_TRG_CTL_LUT_PST_TRG_ENTRY_COUNT (1)

struct spad_trg_ctl_lut {
  // interval between FSync and 1st SSync
  uint32_t t_ssync_s : 12;
  uint32_t padding0 : 20;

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
  } trgs[SPAD_TRG_CTL_LUT_TRG_ENTRY_COUNT];

  struct
  {
    uint32_t t_ptrge : 12; ///< PST_TRG pulse rise to SSYNC drop
    uint32_t t_ptrgh : 8;  ///< PST_TRG pulse width
    uint32_t t_ptrgs : 7;  ///< TRG_I pulse rise to PST_TRG pulse rise
    uint32_t enc : 1;
    uint32_t sel : 4;
  } pst_trg;

  uint32_t t_ssync_l; ///< only lsb 20bits effective

  uint32_t t_ssync_e; ///< only lsb 20bits effective

  uint32_t t_fsync_l; ///< only lsb 20bits effective
};

static_assert(sizeof(struct spad_trg_ctl_lut) == 4 * 46, "");

#define spad_trg_ctl_write_reg(base, offset, data) \
  Xil_Out32((base) + (offset), (uint32_t)data)

#define spad_trg_ctl_read_reg(base, offset) Xil_In32((base) + (offset))

/// @brief Read the current F_SYNC signal level
/// @param base base address of SPAD trigger control module
/// @return true if F_SYNC is high, otherwise false
static inline bool read_fsync_level(uintptr_t base) {
  uint32_t sstr = spad_trg_ctl_read_reg(base, SPAD_TRG_CTL_SPAD_SIGNAL_SR_OFFSET);
  return (sstr & SPAD_SIGNAL_SR_F_SYNC_MASK) != 0;
}

/// @brief Read the current S_SYNC signal level
/// @param base base address of SPAD trigger control module
/// @return true if S_SYNC is high, otherwise false
static inline bool read_ssync_level(uintptr_t base) {
  uint32_t sstr = spad_trg_ctl_read_reg(base, SPAD_TRG_CTL_SPAD_SIGNAL_SR_OFFSET);
  return (sstr & SPAD_SIGNAL_SR_S_SYNC_MASK) != 0;
}

/// @brief Read the current S_SYNC pulses sent in current F_SYNC
/// @param base base address of SPAD trigger control module
/// @return number of ssync pulses sent
static inline u32 read_ssync_counter(uintptr_t base) {
  uint32_t sstr = spad_trg_ctl_read_reg(base, SPAD_TRG_CTL_SPAD_SIGNAL_SR_OFFSET);
  return (sstr >> 16) & 0xFFFF;
}

static inline bool read_encoder_direction(uintptr_t base) {
  uint32_t sstr = spad_trg_ctl_read_reg(base, SPAD_TRG_CTL_ENCODER_SR_OFFSET);
  return (sstr & SPAD_ENC_SR_DIR_MASK) != 0;
}

void spad_trg_ctl_config(uintptr_t base, bool generate_enable,
                         bool sw_fsync_override, bool encoder_check,
                         bool enc_dir_invert);

void spad_trg_ctl_set_enc_increment(uintptr_t base, uint16_t enc_incr);

void spad_trg_ctl_set_prob_trig_count(uintptr_t base, uint32_t trig_count);

void spad_trg_ctl_sync_fire_lut(uintptr_t base,
                                const struct spad_trg_ctl_lut *lut);

#endif  // SPAD_TRG_CTL_H
