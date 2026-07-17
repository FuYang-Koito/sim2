#pragma once

#include <stdint.h>
#include <assert.h>

#ifdef __cplusplus
extern "C" {
#endif  // __cplusplus

/**
 * Change history
 * Date        | Commit
 * 08/18/20    | Initial tracking
 * 10/20/20    | Add Apex90 definition
 * 10/05/21    | Add partial Vista-X90 definition
 */

/**
 *  Cepton Header
 */

#define INFZ_SIGNATURE              (0x5A464E49u)  // b'INFZ'
#define INFZ_HEADER_MAGIC           (0x0858u)      // version: 1, size: 88
#define INVALID_VERSION_NUMBER      (0xFFFFFFFFu)
#define DIAG_TYPE_APM_NAR           (0x1671)
#define DIAG_TYPE_FSM_NAR           (0x1670)
#define DIAG_TYPE_FUSA_DIAG         (0x2671)
#define DIAG_TYPE_SPAD_EBD          (0x3670)
#define DIAG_TYPE_SPAD_GEN2_EBD     (0x3680)

#define INFZ_TEMPERATURE_UNIT(kelvin) ((uint16_t)((kelvin) * 100.0f))

#pragma pack(push, 1)

struct fw_version {
  union {
    struct {
      uint8_t major;
      uint8_t minor;
      uint8_t build;
      uint8_t revision;
    };
    uint32_t U;
  };
};

struct infz_hdr {
  uint32_t signature;
  uint16_t infz_header_magic;  // header version 1, header size 88
  uint8_t  padded1[2];

  // model enum need to be put at 4-byte boundary
  uint16_t model_enum;
  uint8_t  padded2[2];

  uint32_t serial_number;

  struct fw_version release_version;

  uint8_t  model_name[28];
  uint16_t part_number[2];

  uint32_t reserved1[3];

  uint64_t time_since_powerup;      ///< unit[1us]
  int64_t timeoffset_from_master;   ///< unit[1us]

  struct {
    // per clock cycle
    uint32_t rate_correction_frac32 : 26;
    uint32_t rate_correction_status : 6;
  } time_rate_correction;

  uint8_t timestatus; ///< time source status
  uint8_t padded3[2];
  uint8_t slave_ps_up;
};

/**
 * frame
 */

/**
 * Diagnosis
 */

typedef enum {
  PTP_STATUS_NOT_CONNECTED   = 0,
  PTP_STATUS_CONNECTED       = 1,
  PTP_STATUS_DRIFT_TOO_LARGE = 2,
  PTP_STATUS_TIME_JUMP       = 3,
  PTP_STATUS_ERROR           = 255
} ptp_status_t;

typedef enum {
  GPS_STATUS_NOT_CONNECTED = 0,
  GPS_STATUS_CONNECTED     = 1,
  GPS_STATUS_ERROR         = 255
} gps_status_t;

#pragma pack(pop)

struct system_diagnosis {
  uint16_t diagnosis_type;
  uint16_t diagnosis_size;
  uint16_t sku_software;
  uint16_t length_of_data;          ///< number of bytes that is valid
  uint32_t embedded_data[65];       ///< large enough space for data
  uint32_t net_raw_pbuf_alloc_ovfs;
  uint16_t net_lwip_link_drops;
  uint16_t net_lwip_tx_errors;
  uint32_t mipi_csi2_event_mask;
  uint16_t sysm_onchip_temp_k;
  uint16_t sysm_onchip_min_temp_k;
  uint16_t sysm_onchip_max_temp_k;
  int16_t  imx4x9_init_errcode;
  uint32_t csi2_dma_bd_errors;
  uint16_t spad_max_signal;
  uint16_t spad_max_unwrapped_signal;
  uint32_t csi2_dma_no_free_bd_errors;
  uint32_t csi2_dma_buffers_in_use;
  uint32_t csi2_dma_max_ring_level;
  uint32_t unused[51];
};

static_assert(sizeof(struct system_diagnosis) == 512,
              "diagnosis block size must be 512");

struct infz {
  struct infz_hdr hdr;
  struct system_diagnosis sys_diag;
};

extern struct infz lidar_info;

#ifdef __cplusplus
}
#endif  // __cplusplus
