#include "inter_processor.h"

master_a53_to_r5_shm_t inter_processor
    __attribute__((externally_visible, section("inter_processor_memory")));

// These variables use types that depend on the machine such as pointers.  They
// are only enabled for 1 machine.
#ifdef __aarch64__
master2slave_a53_shm_t a53_ipc_shm
    __attribute__((externally_visible, aligned(64), section(".a53_shared_memory")));

PixelRangingDataRingBuffer pixel_ranging_data_ring
    __attribute__((externally_visible, aligned(64), section(".a53_shared_memory")));

Gen2PixelTypes pixel_types_ring[PIXEL_TYPES_RING_DEPTH]
    __attribute__((externally_visible, aligned(64), section(".norm_ipc_memory")));
Gen2PixelDistances pixel_dists_ring[PIXEL_TYPES_RING_DEPTH]
    __attribute__((externally_visible, aligned(64), section(".norm_ipc_memory")));
PixelIpcDataRingBuffer pixel_ipc_ring
    __attribute__((externally_visible, aligned(64), section(".norm_ipc_memory")));

s32 dist_correction_table[DIST_CORR_TABLE_SIZE]
  __attribute__((externally_visible, aligned(64), section(".shared_coherent_memory"))) = { 0 };
#endif
