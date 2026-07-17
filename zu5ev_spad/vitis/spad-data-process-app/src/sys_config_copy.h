
#pragma once

#include "system_config.h"

typedef struct  {
  uint16_t spad_trg_enc_incr;
  uint16_t big_retro_delta_d;
  uint16_t big_retro_fwhm_c;
  uint16_t big_retro_neighbor_count;
  uint16_t cluster_merge_max_dist_delta;
  uint16_t cluster_merge_max_vsize;
  uint8_t ambient_data_pkts_enabled;
  int8_t prob_main_line_delay;
  uint8_t single_laser_col_enable;
  uint8_t small_retro_entry_padding;
  uint16_t retro_max_px_gap;
  uint16_t small_retro_delta_d;
  uint32_t small_retro_dist_cutoff;
  uint16_t small_retro_fwhm_c;
  uint16_t small_retro_max_span;
  uint16_t small_retro_neighbor_count;
  uint16_t softmask;
  uint16_t peak_min;
  uint16_t spad_trg_enc_incr_roi;
  uint8_t  spad_trg_roi_enable;
  int8_t roi_prob_main_line_delay;
  uint16_t softmask_cutoff;
} DataProcessSysConfig;

extern DataProcessSysConfig dps_sysconf;