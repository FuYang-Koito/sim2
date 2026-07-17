#pragma once

#include <assert.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdlib.h>
#include "xil_types.h"
#include "lidar_model.h"

#define PIXEL_FORMAT_STDV (0x00)
#define PIXEL_FORMAT_RAW  (0x01)

#define HISTOGRAM_MODE_ALL_CHANNEL_FLAG (0x4000)

#define ENCODER_DC_FILTER_SAMPLING_PRESCALER (100000 - 1)

#define LASER_COUNT                   38
#define ALIGNED_LASER_COUNT           40
#define MAX_LASER_CHARGES_PER_SSYNC   32
#define MAX_POWER_LEVEL               32

#define CHARGE_TABLE_LASER_COUNT      38

#define DIST_CORR_TABLE_SIZE          (1024+1)

#define NVM_REGISTER_INIT_SIZE        (16*1024)

#define STATIC_HV_MASK          0x8000
#define STATIC_HV_ENABLED(a)    (((a) & STATIC_HV_MASK) != 0)
#define HV_TO_DAC(a)            (((a) & 0xFFF) << 4)

#define ACTIVE_CHARGING_TABLE   (charging_table.active_charging_table)
#define REF_CHARGING_TABLE      (charging_table.ref_charging_table)

enum {
  IMX_DEVST_STANDBY = 0,
  IMX_DEVST_ACTIVE = 1,
  IMX_DEVST_NOT_CONNECTED = 2,
};

typedef struct retro_power_limit_conf_s {
  int ch_count;
  int ch_count_clamp;
  int power_delta_a;
  int power_delta_b;
} retro_power_limit_conf;

struct system_config {
  uint32_t sw_version;
  uint32_t model_enum;
  uint32_t serial_number;

  uint8_t src_mac[6];

  uint8_t imx4x9_devsts_active;
  uint8_t spad_trg_encoder_check;
  uint32_t src_ip;
  uint32_t gate_way;
  uint32_t net_mask;
  // In network byte order.
  uint32_t point_dest_ip;
  uint16_t point_src_port;
  // In host byte order.
  uint16_t point_dest_port;

  uint16_t spad_histogram_adc_id;
  uint16_t spad_histogram_adc_line_id;

  // offset 44
  struct {
    uint32_t t_ssyn;
    uint16_t t_trg;
    uint8_t padding;
    uint8_t nr_trg_i;
  } spad_trigger_ctrl;

  uint8_t spad_sw_trigger_en;
  uint8_t pixel_format;
  uint16_t nr_slot;

  uint32_t spad_sw_trigger_period;

  // offset 60
  int32_t spad_trg_enc_lower;
  int32_t spad_trg_enc_higher;
  uint32_t spad_trg_enc_incr;
  uint8_t spad_trg_enc_dir_invert;

  uint8_t enc_dc_flt_enable;
  // 0 means disabled.  1 means constant speed for the field of view.  2 means
  // slow in the center of the field of view.
  uint8_t drive_big_mirror;
  // Not used any more now that the small mirror does not move.
  uint8_t drive_small_mirror;

  // offset 76
  int32_t enc_dc_fle_coeff[8];

  uint8_t  ambient_data_pkts_enabled;
  uint8_t  _padded1;
  uint16_t ref_amp_thresh;          // `ref_max_intensity` threshold to trigger low power table switch

  uint8_t  power_level;
  uint8_t  is_auto_power_enabled;
  uint16_t hv;

  // offset 116
  uint8_t  ap_divider;
  uint8_t  spad_ref_pulse_count;
  uint16_t spad_max_signal;

  uint8_t  h_bin_factor; // 120
  uint8_t  h_roi_offset;
  uint16_t spad_max_unwrapped_signal;

  // 124
  float   yy0_k1;
  float   yy0_k2;
  float   yy0_c;

  float   yy2_k1;
  float   yy2_k2;
  float   yy2_c;

  // 124 + 24 = 148
  uint16_t softmask;
  uint16_t peak_min;
  uint16_t spad_probe_max_signal;
  uint16_t spad_probe_max_unwrapped_signal;

  // offset 156
  uint8_t  dest_mac[6];
  uint16_t softmask_cutoff;
  uint8_t _padded5[4];

  // 148 + 5*4 = 168
  uint16_t distmask;
  uint8_t retro_enable_flags;
  uint8_t small_retro_entry_padding;

  uint8_t max_power_delay;
  uint8_t max_power_delay_exit_padding;
  uint8_t output_ref_pulse;
  uint8_t etalon_int_thresh;

  retro_power_limit_conf retro_power_limits[9];

  uint8_t ref_pulse_dist_end;
  uint8_t img_pulse_dist;
  uint8_t etalon_dist_thresh;
  uint8_t etalon_int_ratio;

  float   yy_ref_k1;
  float   yy_ref_k2;
  float   yy_ref_c;

  uint16_t probe_int_cut_thresh;
  uint16_t probe_int_cut_bloom_thresh;

  uint16_t small_retro_max_count; // 340
  uint16_t retro_max_px_gap; // 342
  uint16_t small_retro_neighbor_count; // 344
  uint16_t small_retro_delta_d; // 346
  uint16_t small_retro_fwhm_c; // 348
  uint16_t small_retro_max_span; // 350

  uint16_t cluster_merge_max_dist_delta;  ///< uint[mm] // 352
  uint16_t cluster_merge_max_vsize;       ///< unit[mm] // 354

  uint32_t small_retro_dist_cutoff; ///< unit[mm] // 356

  uint16_t big_retro_neighbor_count; // 360
  uint16_t big_retro_delta_d; // 362
  uint16_t big_retro_fwhm_c; // 364
  uint16_t  roi_num_lines;

  uint32_t host_padding[154]; // 154 * 4 = 616

  uint16_t  trigger_period;
  uint16_t  start_delay;

  uint16_t  trigger_count;
  uint16_t  charging_time;

  uint16_t  charging_period;
  uint8_t   fire_signal_width;
  uint8_t   charging_enabled;

  uint16_t adaptive_power_bloom_count;
  uint8_t adaptive_power_retro_offset;
  uint8_t adaptive_power_bloom_offset;

  int8_t   prob_main_line_delay;
  uint8_t  pxl_overlap_count;
  uint8_t  border_pxl_pl_offset;
  uint8_t  ref_pulse_dist_start;

  float    dynamic_hv_kp;  // slope
  float    dynamic_hv_kc;  // intercept

  uint8_t  probing_power_level;
  uint8_t  probing_trig_cnt;
  uint8_t  probing_ref_trig_cnt;
  uint8_t  probing_ffwd_enabled; // Feedforward enabled (max power control)

  // uint8_t  laser_spad_vbins[4]; // all 0s, it means V binning is always 3 SPADs
  // offset 1016
  uint8_t  laser_spad_hbins[2];    // xx[0] is for left laser column, xx[1] is for right
  uint8_t  laser_spad_hoffsts[2];  // same as above

  // offset 1020
  uint8_t  single_laser_col_enable;
  uint8_t  laser_column_select;
  uint8_t  retro_label_enabled;
  uint8_t  probe_pkt_enabled;

  // histogram start and end index
  uint16_t spad_hist_sample_start;
  uint16_t spad_hist_sample_end;

  uint8_t spad_device_mode;
  uint8_t spad_is_array_mode;

  uint16_t mst_dac;
  uint32_t mst_half_period;
  uint32_t mst_drive_period;

  // offset 1040
  // The number to add to encoder readings for the big mirror.
  int32_t mst_enc_cnt_init;
  uint32_t mst_enc_inc_per_rev;
  uint8_t mst_enc_z_per_period;
  uint8_t mst_enc_time_ent_ld;
  uint8_t spad_fir_use_32taps;
  // This is not part of the configuration.  It gets set by the computer when a
  // calibration is requested.  It is cleared automatically.
  uint8_t encoder_calibration_request;

  // offset 1052
  uint32_t mst_enc_measure_int;

  uint8_t spad_fir_param[32];
  // offset 1088
  uint64_t spad_charge_mask;

  // Not used any more now that the small mirror does not move.
  // The number to add to encoder readings for the small mirror.
  int32_t encoder_correction_small;
  // The target amplitude in degrees.

  // offset 1100
  float encoder_amplitude_small;

  float power_signal_ladders[MAX_POWER_LEVEL]; // LUT table used for auto power
  // offset 1232
  int32_t spad_trg_enc_lower_roi;
  int32_t spad_trg_enc_higher_roi;
  uint32_t spad_trg_enc_incr_roi;
  // offset 1244
  uint8_t spad_trg_roi_enable;
  int8_t roi_prob_main_line_delay;
  uint8_t _padded7[2];
  uint32_t spad_padding[104]; // 108 * 4 = 416
  // offset 1664
  float mp_int_cut_distance_lut[32];

  // offset 1792
  // distances 2 LUTs (32 for retro type 1 and 32 for retro type 2)
  float mp_type1_distance_lut[32];
  float mp_type2_distance_lut[32];

  // offset is 2048 instead of 2044 due to memory alignment
  /// SPAD cell to laser channel mapping (IMX479 has 520 SPAD pixels)
  ///   @note This assumes one
  uint8_t pixel2laser_map[520];

  uint32_t tail_padding[511-520/4];
  uint32_t psi;
};

static_assert(sizeof(struct system_config) == 4096, "");

struct laser_charging_rail_s {
  uint16_t times[MAX_LASER_CHARGES_PER_SSYNC];
};

typedef struct laser_charging_rail_s laser_charging_rail;

struct laser_charging_table_s {
  laser_charging_rail rails[MAX_POWER_LEVEL];
};

typedef struct laser_charging_table_s laser_charging_table;

struct charging_table_s {
  laser_charging_table tables[CHARGE_TABLE_LASER_COUNT];
};

typedef struct charging_table_s laser_array_charging_table;

static_assert(sizeof(laser_array_charging_table) == 32*2*32*CHARGE_TABLE_LASER_COUNT,
              "charging table size is not correct");

struct flat_laser_charging_table_s {
  uint16_t times[MAX_POWER_LEVEL];
};

typedef struct flat_laser_charging_table_s flat_laser_charging_table;

struct flat_charging_table_s {
  flat_laser_charging_table tables[CHARGE_TABLE_LASER_COUNT];
};

typedef struct flat_charging_table_s flat_charging_table;

static_assert(sizeof(flat_charging_table) == 2*32*CHARGE_TABLE_LASER_COUNT,
              "flat charging table size is not correct");

struct gen2_charging_table_s
{
  laser_array_charging_table active_charging_table;
  flat_charging_table ref_charging_table;
};

typedef struct gen2_charging_table_s gen2_charging_table;

typedef struct Tx2RxMapEntry_s {
  uint32_t count;
  uint16_t pix_ids[520];
  uint32_t border_count;
  uint16_t border_pix_ids[10]; // max 5 pix each side
} Tx2RxMapEntry;

typedef struct Tx2RxMap_s {
  Tx2RxMapEntry entries[LASER_COUNT];
} Tx2RxMap;

typedef struct Rx2TxMapEntry_s {
  uint32_t count;
  uint8_t  laser_ids[64];
} Rx2TxMapEntry;

typedef struct Rx2TxMap_s {
  Rx2TxMapEntry entries[520];
} Rx2TxMap;

extern Tx2RxMap tx2rx_fast_map;
extern Tx2RxMap main_tx_to_prob_rx_map;

#define REGSIZE(x)      (8)
#define REGNEXT(x)      (register_setval *)((uint8_t *)(x) + REGSIZE(x))

#define REGINIT_MAGIC   0x56474552

struct register_setval_s
{
  uint32_t  address : 16; // register address 16-bits
  uint32_t  padded : 12;
  uint32_t  type : 4;     // 1, 2, 3, 4 for byte count
  union {
    uint8_t  w8;
    uint16_t w16;
    uint32_t w32;
    uint8_t  raw[4];
  };
};

typedef struct register_setval_s register_setval;

static_assert(sizeof(register_setval) == 8, "size must be 8");

struct register_values_init_s
{
  uint32_t magic;       // "REGV" or 0x56474552
  uint32_t len;         // length of payload, max 16KB
  uint32_t offset;      // offset to real data
  uint32_t count;       // # of items (i.e. register value set) in here
  uint8_t  digest[16];  // MD5 digest of data payload
  uint8_t  data[1];
};

typedef struct register_values_init_s register_values_init;

extern struct system_config sys_conf;

extern gen2_charging_table charging_table;

extern s32 dist_correction_table[DIST_CORR_TABLE_SIZE];

extern const s32 DIST_CORRECTION_TABLE[1024];

extern uint8_t register_init_data[NVM_REGISTER_INIT_SIZE];

extern bool jumping_to_factory;

struct ActiveAmbientConfig_s {
  uint16_t  start_delay;
  uint16_t  trigger_count;
  uint16_t  trigger_period;
  uint16_t  charging_time;
  uint16_t  charging_period;
  uint8_t   fire_signal_width;
  bool charging_enabled;
};

typedef struct ActiveAmbientConfig_s ActiveAmbientConfig;

void GetActiveAmbientConfig(ActiveAmbientConfig *aaconf);
