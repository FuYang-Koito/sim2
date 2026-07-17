#include "stdv_packet_combine.h"

#include <network.h>
#include <spad_format.h>
#include <stdbool.h>
#include <stdv.h>
#include <string.h>

#include "clustering.h"
#include "firmware_time.h"
#include "inter_processor.h"
#include "xil_cache.h"

static uint32_t stdv_seq_id = 0;

void stdv_combine_init(void) { clustering_init(); }

// ========================================================================================
//      STDV V4
// ========================================================================================

/// @brief Write pixel data into STDV packet buffer
/// @param data pointer to PixelIpcData
/// @param fslb pointer to a gen2_stdv_packet
static void write_pixel_data_packet(const void* data,
                                    struct gen2_stdv_packet* stdvpkt) {
  const PixelIpcData* pxdata = (const PixelIpcData*)data;

  *stdvpkt = (struct gen2_stdv_packet){};
  stdv_populate_header(stdvpkt);
  memcpy(stdvpkt->laser_powers, pxdata->laser_powers,
         sizeof(stdvpkt->laser_powers));

  auto time_full = ptpTimeMonotonic((struct time_point_t){
      .s = pxdata->timestamp >> 30, .ns = 0x3fffffffU & pxdata->timestamp});
  stdvpkt->reference_system_time_usec =
      (time_full.ns / 1000U) + (time_full.s * 1000000U);
  stdvpkt->encoder = pxdata->encoder;
  stdvpkt->encoder_dir = pxdata->encoder_direction;
  stdvpkt->ambval = pxdata->ambient_enabled;
  stdvpkt->ssync_type = 1;

  for (size_t i = 0; i < GEN2_PIXEL_PER_SCAN; i++)
    stdvpkt->points[i] = (struct gen2_stdv_point){
        .distance_a = pxdata->distances_a[i],
        .intensity_a = pxdata->intensities_a[i],
        .distance_b = 0,
        .intensity_b_l6 = 0,
        .intensity_b_h4 = 0,
        .interference = pxdata->interferences_a[i],
        .type = pxdata->pixel_types[i],
    };
}

/// @brief Process pixel ranging data and send out STDV packet
/// @param data pointer to PixelIpcData
void process_pixel_ranging_data(const void *data) {
  struct gen2_stdv_packet stdvpkt;

  Xil_DCacheInvalidateRange((INTPTR)data, sizeof(PixelIpcData));

  write_pixel_data_packet(data, &stdvpkt);

  stdvpkt.seq_id = stdv_seq_id++;

  udp_transmit_data(&stdvpkt, sizeof(stdvpkt));
}
