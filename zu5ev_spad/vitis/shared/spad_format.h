#pragma once

#include <stddef.h>
#include <stdint.h>
#include <assert.h>

#define ECHO_PER_PIXEL 2
#define PIXEL_PER_LINE 8

#define GEN2_PIXEL_PER_LINE 104
#define GEN2_PIXEL_PER_SCAN 520

// common
#define G_OUTPUT_HEAD_0 1
#define G_OUTPUT_HEAD_1 1
#define G_OUTPUT_HEAD_2 1
#define G_OUTPUT_HEAD_3 1
#define G_OUTPUT_HEAD_4 1

// RANGE mode
#define G_OUTPUT_RANGE_PEAK  1
#define G_OUTPUT_RANGE_HALF  1
#define G_OUTPUT_RANGE_ECHO  1
#define G_OUTPUT_RANGE_OTHER 1
#define G_OUTPUT_RANGE_FLAG  1

// HISTOGRAM mode
#define G_OUTPUT_HIST_TIMEINFO 1

// "SPAD"
#define SPAD_FRAME_SIGNATURE (0x44415053)

struct spad_range_pixel {
// common header
#if G_OUTPUT_HEAD_0
  uint16_t id;
  uint16_t threshold_0;
#endif

#if G_OUTPUT_HEAD_1
  uint16_t threshold_1;
  uint16_t threshold_2;
#endif

#if G_OUTPUT_HEAD_2
  uint16_t bn;
  uint16_t sum_bi;
#endif

#if G_OUTPUT_HEAD_3
  uint16_t ref_max_inten;
  uint16_t ref_max_pos;
#endif

#if G_OUTPUT_HEAD_4
  uint16_t far_max_inten;
  uint16_t max_bi;
#endif

  struct spad_echo {
#if G_OUTPUT_RANGE_PEAK
    uint16_t peak_inten;
    uint16_t peak_pos;
#endif

#if G_OUTPUT_RANGE_HALF
    uint16_t hf_start_i;  // integer
    uint16_t hf_start_f;  // fractional
    uint16_t hf_end_i;    // integer
    uint16_t hf_end_f;    // fractional
#endif

#if G_OUTPUT_RANGE_ECHO
    uint16_t echo_start;
    uint16_t echo_end;
#endif

#if G_OUTPUT_RANGE_OTHER
    uint16_t valley_min_strength;
    uint16_t far_peak_pos;
#endif

#if G_OUTPUT_RANGE_FLAG
    uint16_t peak_min_strength;
    union {
      struct {
        uint16_t valid                : 1;
        uint16_t start_pos_err        : 1;
        uint16_t end_pos_err          : 1;
        uint16_t leading_peak_break   : 1;
        uint16_t tail_peak_break      : 1;
        uint16_t peak_val_multi_occur : 1;
        uint16_t rsv                  : 2;
        uint16_t echo_num             : 4;
        uint16_t zero                 : 4;
      };
      uint16_t flags;
    };
#endif
  } echo[ECHO_PER_PIXEL];
};

struct spad_histogram_pixel {
// common header
#if G_OUTPUT_HEAD_0
  uint16_t id;
  uint16_t threshold_0;
#endif

#if G_OUTPUT_HEAD_1
  uint16_t threshold_1;
  uint16_t threshold_2;
#endif

#if G_OUTPUT_HEAD_2
  uint16_t bn;
  uint16_t sum_bi;
#endif

#if G_OUTPUT_HEAD_3
  uint16_t ref_max_inten;
  uint16_t ref_max_pos;
#endif

#if G_OUTPUT_HEAD_4
  uint16_t far_max_inten;
  uint16_t max_bi;
#endif
};

struct spad_range_dma {
  uint32_t encoder;
  union {
    struct {
      uint32_t enc_dir      : 1;
      uint32_t padded1      : 7;
      uint32_t power        : 5;
      uint32_t padded2      : 3;
      uint32_t is_low_power : 1;
      uint32_t padded3      : 15;
    } mixed;
    uint32_t flags;
  };

  uint64_t timestamp;

  struct spad_range_pixel pixels[PIXEL_PER_LINE];
  uint16_t crc[2];
};

struct spad_histogram_dma {
  uint32_t encoder;
  union {
    struct {
      uint32_t enc_dir : 1;
      uint32_t padding : 31;
    };
    uint32_t flags;
  };

  uint64_t timestamp;

  struct spad_histogram_pixel hist;
  uint16_t samples[];
};

/// @brief macro to match the pixel data input

// SONY_IMX479_R_OUTPUT_HEAD_0_REG_OFFSET
#define G2_OUTPUT_HEAD_0                                 1

// SONY_IMX479_R_OUTPUT_HEAD_1_REG_OFFSET
#define G2_OUTPUT_HEAD_1                                 1

// SONY_IMX479_R_OUTPUT_HEAD_2_REG_OFFSET
#define G2_OUTPUT_HEAD_2                                 1

// SONY_IMX479_R_OUTPUT_HEAD_3_REG_OFFSET
#define G2_OUTPUT_HEAD_3                                 0

// SONY_IMX479_OUTPUT_RANGE_PEAK_AMPLITUDE_REG_OFFSET
#define G2_OUTPUT_RANGE_PEAK_AMPLITUDE                   1

// SONY_IMX479_OUTPUT_RANGE_LEADINGEDGE_REG_OFFSET
#define G2_OUTPUT_RANGE_LEADINGEDGE                      0

// SONY_IMX479_OUTPUT_RANGE_TRAILINGEDGE_REG_OFFSET
#define G2_OUTPUT_RANGE_TRAILINGEDGE                     0

// SONY_IMX479_OUTPUT_RANGE_ECHO_START_REG_OFFSET
#define G2_OUTPUT_RANGE_ECHO_START                       0

// SONY_IMX479_OUTPUT_RANGE_PEAK_START_REG_OFFSET
#define G2_OUTPUT_RANGE_PEAK_START                       0

// SONY_IMX479_OUTPUT_RANGE_PEAK_END_REG_OFFSET
#define G2_OUTPUT_RANGE_PEAK_END                         0

// SONY_IMX479_OUTPUT_RANGE_FWHM_START_REG_OFFSET
#define G2_OUTPUT_RANGE_FWHM_START                       1

// SONY_IMX479_OUTPUT_RANGE_FWHM_FRAC_START_REG_OFFSET
#define G2_OUTPUT_RANGE_FWHM_FRAC_START                  1

// SONY_IMX479_OUTPUT_RANGE_FWHM_END_REG_OFFSET
#define G2_OUTPUT_RANGE_FWHM_END                         1

// SONY_IMX479_OUTPUT_RANGE_FWHM_FRAC_END_REG_OFFSET
#define G2_OUTPUT_RANGE_FWHM_FRAC_END                    1

// SONY_IMX479_OUTPUT_RANGE_ECHO_END_REG_OFFSET
#define G2_OUTPUT_RANGE_ECHO_END                         0

// SONY_IMX479_R_OUTPUT_RANGE_DET_TH_REG_OFFSET
#define G2_OUTPUT_RANGE_DET_TH                           0

// SONY_IMX479_R_OUTPUT_RANGE_JDG_TH_REG_OFFSET
#define G2_OUTPUT_RANGE_JDG_TH                           0

// SONY_IMX479_R_OUTPUT_RANGE_INTERFERENCE_REG_OFFSET
#define G2_OUTPUT_RANGE_INTERFERENCE                     1

// SONY_IMX479_R_OUTPUT_RANGE_FLAG_REG_OFFSET
#define G2_OUTPUT_RANGE_FLAG                             1

// SONY_IMX479_R_OUTPUT_HIST_INTERFERENCE_REG_OFFSET
#define G2_OUTPUT_HIST_INTERFERENCE_REG_OFFSET           0

// SONY_IMX479_R_OUTPUT_HIST_ACCUMULATION_REG_OFFSET
#define G2_OUTPUT_HIST_ACCUMULATION_REG_OFFSET           1

// SONY_IMX479_R_OUTPUT_HIST_TIMEINFO_REG_OFFSET
#define G2_OUTPUT_HIST_TIMEINFO                          1

/// @brief Ranging data format has been updated from IMX459 to IMX479!
struct spad_gen2_range_pixel {
  // common header
#if G2_OUTPUT_HEAD_0
  uint16_t id;
#endif

#if G2_OUTPUT_HEAD_1
  uint16_t bn;
  uint16_t sum_bi;
#endif

#if G2_OUTPUT_HEAD_2
  uint16_t ref_max_inten;
  uint16_t ref_max_pos;
#endif

#if G2_OUTPUT_HEAD_3
  uint16_t far_max_inten;
  uint16_t max_bi;
#endif

  struct spad_gen2_echo {
#if G2_OUTPUT_RANGE_PEAK_AMPLITUDE
    uint16_t peak_inten;
#endif

#if G2_OUTPUT_RANGE_LEADINGEDGE
    uint16_t lead_edge_pos;
#endif

#if G2_OUTPUT_RANGE_TRAILINGEDGE
    uint16_t trail_edge_pos;
#endif

#if G2_OUTPUT_RANGE_ECHO_START
    uint16_t echo_start;
#endif

#if G2_OUTPUT_RANGE_PEAK_START
    uint16_t peak_start;
#endif

#if G2_OUTPUT_RANGE_PEAK_END
    uint16_t peak_end;
#endif

#if G2_OUTPUT_RANGE_FWHM_START
    uint16_t hf_start_i;  // integer
#endif

#if G2_OUTPUT_RANGE_FWHM_FRAC_START
    uint16_t hf_start_f;  // fractional
#endif

#if G2_OUTPUT_RANGE_FWHM_END
    uint16_t hf_end_i;    // integer
#endif

#if G2_OUTPUT_RANGE_FWHM_FRAC_END
    uint16_t hf_end_f;    // fractional
#endif

#if G2_OUTPUT_RANGE_ECHO_END
    uint16_t echo_end;
#endif

#if G2_OUTPUT_RANGE_DET_TH
    // detetion thresholds
    uint16_t lead_edge_det_thresh;
    uint16_t trail_edge_det_thresh;
#endif

#if G2_OUTPUT_RANGE_JDG_TH
    // judgement thresholds
    uint16_t lead_edge_jdg_thresh;
    uint16_t trail_edge_jdg_thresh;
#endif

#if G2_OUTPUT_RANGE_INTERFERENCE
    // range interference
    uint16_t interference_peak_pos;
    uint16_t interference_peak_amp;
#endif

#if G2_OUTPUT_RANGE_FLAG
    union {
      struct {
        uint16_t valid                : 1;
        uint16_t start_pos_err        : 1;
        uint16_t end_pos_err          : 1;
        uint16_t leading_peak_break   : 1;
        uint16_t tail_peak_break      : 1;
        uint16_t peak_val_multi_occur : 1;
        uint16_t interference_occur   : 1;
        uint16_t rsv                  : 1;
        uint16_t echo_num             : 4;
        uint16_t zero                 : 4;
      };
      uint16_t flags;
    };
#endif

  } echo[ECHO_PER_PIXEL];
};


/// @brief DMA data format for IMX479 Ranging data (pixel per line is 52)
struct spad_gen2_range_dma {
  uint32_t encoder;             // LSB 20bits is big mirror encoder (horizontal)
                                // MSB 12bits is small mirror encoder (vertical)
  union {
    struct {
      uint32_t enc_dir      : 1; // 0: mirror sweep from left to right, encoder increasing
                                 // 1: mirror sweep from right to left, encoder decreasing
      uint32_t ssync_type   : 1; // 0: probe, 1: main
      uint32_t padded1      : 6;

      /// @note each gen2 DMA transfer data contains 4 power levels in it
      uint32_t power0       : 5;
      uint32_t power1       : 5;
      uint32_t power2       : 5;
      uint32_t power3       : 5;
      uint32_t padded2      : 4;
    } mixed;
    uint32_t flags;
  };

  // The 30 lowest bits are nanoseconds.  The 34 highest bits are seconds.
  uint64_t timestamp;

  struct spad_gen2_range_pixel pixels[GEN2_PIXEL_PER_LINE];
  uint16_t crc[2];
};

// 4704
const static size_t SPADGen2RangingDMASize = sizeof(struct spad_gen2_range_dma);

struct spad_gen2_ambient_dma {
  uint32_t encoder;
  union {
    struct {
      uint32_t enc_dir      : 1; // 0: mirror sweep from left to right, encoder increasing
                                 // 1: mirror sweep from right to left, encoder decreasing
      uint32_t ssync_type   : 1; // 0: probe, 1: main
      uint32_t padded1      : 6;

      /// @note each gen2 DMA transfer data contains 4 power levels in it
      uint32_t power0       : 5;
      uint32_t power1       : 5;
      uint32_t power2       : 5;
      uint32_t power3       : 5;
      uint32_t padded2      : 4;
    } mixed;
    uint32_t flags;
  };
  uint64_t timestamp;
  uint16_t ambvalues[GEN2_PIXEL_PER_SCAN*3];
};

// 2096
const static size_t SPADGen2AmbientDMASize = sizeof(struct spad_gen2_ambient_dma);

struct spad_gen2_hist_data {
// common header
#if G2_OUTPUT_HEAD_0
  uint16_t id;
  uint16_t _rsv1;
#endif

#if G2_OUTPUT_HEAD_1
  uint16_t bn;
  uint16_t sum_bi;
#endif

#if G2_OUTPUT_HEAD_2
  uint16_t ref_max_inten;
  uint16_t ref_max_pos;
#endif

#if G2_OUTPUT_HIST_TIMEINFO
  uint16_t sample_start; // inclusive
  uint16_t sample_end;   // inclusive
#endif

  // end - start >= 4 is a hard requirement on IMX479
  uint16_t samples[0]; // 10bits sample values, 0 is to indicate variable length
};

struct spad_gen2_histogram_dma {
  uint32_t encoder;
  uint32_t flags;
  uint64_t timestamp;
  struct spad_gen2_hist_data hist;
};

static_assert(sizeof(struct spad_gen2_ambient_dma) < sizeof(struct spad_gen2_range_dma),
  "Ambient DMA size must be smaller than Ranging DMA size");

struct spad_gen2_common_dma {
  uint32_t encoder;             // LSB 20bits is big mirror encoder (horizontal)
                                // MSB 12bits is small mirror encoder (vertical)
  union {
    struct {
      uint32_t enc_dir      : 1; // 0: mirror sweep from left to right, encoder increasing
                                 // 1: mirror sweep from right to left, encoder decreasing
      uint32_t ssync_type   : 1; // 0: probe, 1: main
      uint32_t padded1      : 6;

      /// @note each gen2 DMA transfer data contains 4 power levels in it
      uint32_t power0       : 5;
      uint32_t power1       : 5;
      uint32_t power2       : 5;
      uint32_t power3       : 5;
      uint32_t padded2      : 4;
    } mixed;
    uint32_t flags;
  };

  uint64_t timestamp;
};
