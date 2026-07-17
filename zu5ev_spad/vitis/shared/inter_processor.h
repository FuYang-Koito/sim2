#ifndef INTER_PROCESSOR_H
#define INTER_PROCESSOR_H

#include <inttypes.h>
#include <stdatomic.h>
#include "system_config.h"

#define PIXEL_RING_SIZE 4096

#define PIXEL_TYPES_RING_DEPTH 256

#define GEN2_PIXEL_PER_SCAN    520

#define PIXEL_RANGING_DATA_RING_DEPTH 4000
#define PIXEL_IPC_DATA_RING_DEPTH 4096

// For communication between the processors.
typedef struct {
  // The nanosecond part of the wall clock minus the hardware clock.  The part
  // of the program that is in charge of synchronizing to the network does not
  // adjust the rate of the hardware clock.  This number drifts.  There is a
  // delay between when the processor writes this number and when the other
  // processor reads it.  The error is not corrected.
  atomic_uint_least32_t wall_clock_offset;
  // The number to add to encoder readings for the mirror.
  atomic_int_least32_t encoder_correction_big;
  // Number to write to the DAC for biasing the detector.
  atomic_uint_least16_t bias_dac;
  // The motion profile that the mirror should follow.
  atomic_uint_least8_t profile;
  // Set by the application processor when the drive configuration has been
  // written.
  atomic_bool parameters_set;
} master_a53_to_r5_shm_t;
extern master_a53_to_r5_shm_t inter_processor __attribute__((externally_visible));

typedef union {
  struct {
    uint32_t startup : 1;
    uint32_t new_mapping : 1;
    uint32_t new_params : 1;
    uint32_t new_retro_params : 1;
    uint32_t new_dist_corr_table : 1;
    uint32_t unused : 27;
  };
  uint32_t u;
} slave_events_t;

typedef union {
  struct {
    uint32_t slv_active : 1;
    uint32_t unused : 31;
  };
  uint32_t u;
} slave_status_t;

typedef struct {
  slave_events_t events[2];
  slave_status_t status;
  // Buffer ring for probing pixels from A53_0
  uint32_t pixel_ring_head;
  uint32_t pixel_ring_tail;
  uint32_t padded[10];
  uint32_t px_ranging_writpos;
  uint32_t px_ranging_readpos;
  // Aligned on 64 bytes boundary
  void *pixel_ring[PIXEL_RING_SIZE];
  // Sync copy of system_config from A53_0
  struct system_config syscfg;
} master2slave_a53_shm_t;
extern master2slave_a53_shm_t a53_ipc_shm __attribute__((externally_visible));

struct ClusterInfo_s {
  u16 pix_start;
  u16 pix_end;
  u32 is_small : 1;
  u32 other_flags : 31; // Reserved for future use
};

typedef struct ClusterInfo_s ClusterInfo;

typedef struct __aligned(64) {  // alignment of 64 bytes
  u8 types[GEN2_PIXEL_PER_SCAN];
} Gen2PixelTypes;

typedef struct __aligned(64) {
  u16 distances[GEN2_PIXEL_PER_SCAN];
} Gen2PixelDistances;

typedef struct __aligned(64) {
  int clus_info_count;
  ClusterInfo clus_info[LASER_COUNT];
} Gen2ClusterInfo;

extern Gen2PixelTypes pixel_types_ring[PIXEL_TYPES_RING_DEPTH] __attribute__((externally_visible));
extern Gen2PixelDistances pixel_dists_ring[PIXEL_TYPES_RING_DEPTH] __attribute__((externally_visible));

typedef struct __aligned(64) {
  u16 distances_a[GEN2_PIXEL_PER_SCAN];
  u16 distances_b[GEN2_PIXEL_PER_SCAN];
  u16 intensities_a[GEN2_PIXEL_PER_SCAN];
  u16 intensities_b[GEN2_PIXEL_PER_SCAN];
  u8  interferences_a[GEN2_PIXEL_PER_SCAN];
  u8  interferences_b[GEN2_PIXEL_PER_SCAN];
  u8  pixel_types[GEN2_PIXEL_PER_SCAN];
  // In the format emitted by the hardware.  34 bits of seconds and 30 bits of
  // nanoseconds.
  u64 timestamp;
  u8  laser_powers[40];
  u32 encoder;
  u32 encoder_direction : 1;
  u32 ambient_enabled : 1;
  u32 reserved : 30;
} PixelIpcData;

const static size_t PIXEL_IPC_DATA_SIZE = sizeof(PixelIpcData);

typedef struct __aligned(64) {
  PixelIpcData         data[PIXEL_IPC_DATA_RING_DEPTH];
} PixelIpcDataRingBuffer;

typedef struct __aligned(64) {
  u32 write_index;
  u32 read_index;
  void *data[PIXEL_RANGING_DATA_RING_DEPTH];
} PixelRangingDataRingBuffer;

extern PixelIpcDataRingBuffer pixel_ipc_ring __attribute__((externally_visible));
extern PixelRangingDataRingBuffer pixel_ranging_data_ring __attribute__((externally_visible));
#endif
