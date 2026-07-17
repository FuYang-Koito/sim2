#pragma once

#include <assert.h>
#include <stdint.h>
#include <stdlib.h>

#include "driver/sony_imx459.h"
#include "driver/sony_imx479.h"
#include "system_config.h"

#define STDV_PACKET_SIGNATRUE 0x56445453

#pragma pack(push, 1)
struct gen2_stdv_point {
  u16 distance_a;
  u16 distance_b;
  u16 intensity_a : 10;
  u16 intensity_b_l6 : 6;
  u8  intensity_b_h4 : 4;
  u8  ref_saturated : 1;
  u8  type : 2;
  u8  interference : 1;
};
#pragma pack(pop)

/// @brief Data struct for SPAD Gen2 IMX479 PCL
struct gen2_stdv_packet {
  uint32_t signature;
  uint8_t header_version;  // 0x03
  uint8_t header_size;
  uint16_t flags;
  int64_t reference_system_time_usec;
  uint8_t point_version;
  uint8_t point_size;
  uint16_t point_count;
  uint32_t seq_id;
  uint8_t  laser_powers[40];

  // below is considered as 1 point
  uint32_t encoder;
  uint32_t bits29 : 29;
  uint32_t ambval : 1;
  uint32_t ssync_type : 1;
  uint32_t encoder_dir : 1;
  struct gen2_stdv_point points[SONY_IMX479_PIXEL_PER_SCAN];
};

static inline void stdv_populate_header(struct gen2_stdv_packet* stdv) {
  stdv->signature = STDV_PACKET_SIGNATRUE;
  stdv->header_version = 0x03;

  stdv->header_size = offsetof(struct gen2_stdv_packet, encoder);  // 48 bytes

  stdv->point_version = 4;
  stdv->flags = 0;
  stdv->point_size = 0;
  stdv->point_count = 1;
}
