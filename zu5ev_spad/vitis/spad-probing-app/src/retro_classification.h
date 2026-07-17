#pragma once

#include "xil_types.h"
#include "spad_format.h"
#include "intensity_lut.h"
#include "system_config.h"
#include "inter_processor.h"
#include "clustering.h"

#define RETRO_REF_EN 0b00000001
#define RETRO_IMG_EN 0b00000010
#define RETRO_ETA_EN 0b00000100
#define RETRO_ADP_EN 0b00001000
struct ParametersConf_s {
  float yy0_k2;
  float yy0_k1;
  float yy0_c;
  float yy2_k2;
  float yy2_k1;
  float yy2_c;
  uint8_t max_power_delay_exit_padding;
  uint8_t max_power_delay;
  uint8_t power_level;
  uint8_t retro_enable_flags;
  bool    retro_en[4];
  retro_power_limit_conf retro_power_limits[9];
  uint8_t ref_pulse_dist_start;
  uint8_t ref_pulse_dist_end;
  uint8_t img_pulse_dist;
  uint8_t etalon_dist_thresh;
  float etalon_int_ratio;
  int etalon_int_thresh;
  float yy_ref_k2;
  float yy_ref_k1;
  float yy_ref_c;
  float int_cut_mp_lut[32];
  float type1_mp_lut[32];
  float type2_mp_lut[32];
  uint16_t probe_int_cut_thresh;
  uint16_t probe_int_cut_bloom_thresh;
  uint16_t adaptive_power_bloom_count;
  uint8_t adaptive_power_retro_offset;
  uint8_t adaptive_power_bloom_offset;
  uint16_t enc_inc;

  bool ff_enabled;

  uint16_t small_retro_max_count;
  uint16_t retro_max_px_gap;
  uint16_t small_retro_neighbor_count;
  uint16_t small_retro_delta_d;
  uint16_t small_retro_fwhm_c;
  uint16_t small_retro_max_span;
  uint8_t small_retro_entry_padding;
  uint8_t border_pxl_pl_offset;

  uint16_t spad_probe_max_signal;
};

typedef struct ParametersConf_s ParametersConf;

extern ParametersConf parameters_conf;

extern float clsmerge_ddelta_max;
extern float clsmerge_vsize_max;
extern float small_retro_dist_cutoff;

void retroClassificationTablesUpdate(void);

/// @brief Calculate retro label for given single pixel
/// @param pixel pointer to a IMX479 gen2 pixel
/// @param distp output estimated distance
/// @return retro label (0, 1 or 2) 
u8 computeRetroType(
  const struct spad_gen2_range_pixel *pixel,
  u16 pos_a, u16 peak_inten_a,
  u16 pos_b, u16 peak_inten_b,
  float dist_thresh, float int_thresh, float *distp, bool* retro_en);

/// @brief Function to initialize internal power level delay line 
void retroClassficationInit(void);

/// @brief Build fast laser to pixels id mapping
void buildFastChnlMaps(void);

/// @brief Compute laser max power levels based on input pixel data
/// @param pixels pointer to array of pixels
/// @param pixel_count number of pixels in array
/// @param laser_max_powers output laser max powers
void computeLaserMaxPowerLevels(const u8 *types, float *dists,
  bool any_retro, int pixel_count, u8 *laser_max_powers, int delay);

/// @brief Function to initialize deques for sliding window min calculation
void DequesInit(void);

/// @brief Function to copy max power levels shifted by delay
/// @param laser_max_powers buffer to copy power level data to
/// @param delay shift delay
void copyDelayedMaxPowerLevels(u8 *laser_max_powers, int delay);

/// @brief Function to compute types and distances for given pixels
/// @param pixels pointer to array of pixels
/// @param pixel_count number of pixels in array
/// @param types output pixel types
/// @param dists output distances
/// @param raw_dists output raw distances
/// @param any_retro flag to indicate if any pixel is retro
/// @return number of pixels with intensity larger than adaptive power threshold
int computePixelTypes(const struct spad_gen2_range_pixel *pixels, int pixel_count,
                      u8 *types, float *dists, u16 *raw_dists, bool *any_retro);