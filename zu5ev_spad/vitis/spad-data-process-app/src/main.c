

#include "xil_types.h"
#include "xil_cache.h"
#include "xil_exception.h"
#include "xstatus.h"
#include "asm_includes.h"
#include "inter_processor.h"
#include "spad_format.h"
#include "platform.h"
#include "pixel_ipc_data.h"
#include "sys_config_copy.h"
#include "pixel_data_process.h"

#define UPDATE_SYSC_FIELD(field)  (dps_sysconf.field = a53_ipc_shm.syscfg.field)

/// @brief Wait for A53 core_0 to release token before initialize states
void wait_master(int core_id) {
  a53_ipc_shm.events[core_id].u = 0;

  while (a53_ipc_shm.events[core_id].u == 0) {
    nop();
  }
}

void update_parameters(void) {
  UPDATE_SYSC_FIELD(ambient_data_pkts_enabled);
  UPDATE_SYSC_FIELD(spad_trg_enc_incr);
  UPDATE_SYSC_FIELD(big_retro_delta_d);
  UPDATE_SYSC_FIELD(big_retro_fwhm_c);
  UPDATE_SYSC_FIELD(big_retro_neighbor_count);
  UPDATE_SYSC_FIELD(cluster_merge_max_dist_delta);
  UPDATE_SYSC_FIELD(cluster_merge_max_vsize);
  UPDATE_SYSC_FIELD(prob_main_line_delay);
  UPDATE_SYSC_FIELD(retro_max_px_gap);
  UPDATE_SYSC_FIELD(single_laser_col_enable);
  UPDATE_SYSC_FIELD(small_retro_delta_d);
  UPDATE_SYSC_FIELD(small_retro_dist_cutoff);
  UPDATE_SYSC_FIELD(small_retro_entry_padding);
  UPDATE_SYSC_FIELD(small_retro_fwhm_c);
  UPDATE_SYSC_FIELD(small_retro_max_span);
  UPDATE_SYSC_FIELD(small_retro_neighbor_count);
  UPDATE_SYSC_FIELD(spad_trg_enc_incr_roi);
  UPDATE_SYSC_FIELD(spad_trg_roi_enable);
  UPDATE_SYSC_FIELD(roi_prob_main_line_delay);
  UPDATE_SYSC_FIELD(softmask);
  UPDATE_SYSC_FIELD(peak_min);
  UPDATE_SYSC_FIELD(softmask_cutoff);
  dst2thresh_table_update();
}

void process_events(int core_id) {
  u32 bits;
  slave_events_t ev;

  bits = a53_ipc_shm.events[core_id].u;

  if (bits != 0) {
    a53_ipc_shm.events[core_id].u = 0;
    ev.u = bits;

    if (ev.new_params != 0) {
      update_parameters();
    }

    if (ev.new_dist_corr_table) {
      // Copy dist correction table from shared memory
      Xil_DCacheInvalidateRange((INTPTR)&dist_correction_table[0],
                                sizeof(dist_correction_table));
    }
  }
}

/// @brief Function to run periodically in main loop
/// @return 0 if no error, otherwise error code that will cause main loop to break 
int process_pixel_ranging_data(void) {
  u32 readpos = pixel_ranging_data_ring.read_index;
  u32 writepos = pixel_ranging_data_ring.write_index;
  u32 px_writepos = a53_ipc_shm.px_ranging_writpos;
  bool complete;

  while (readpos != writepos) {
    Xil_DCacheInvalidateRange((INTPTR)pixel_ranging_data_ring.data[readpos],
                              sizeof(struct spad_gen2_range_dma));

    complete = processRawPixels((const struct spad_gen2_range_dma *)pixel_ranging_data_ring.data[readpos],
                                &pixel_ipc_ring.data[px_writepos]);

    if (complete) {
      Xil_DCacheFlushRange((INTPTR)&pixel_ipc_ring.data[px_writepos],
                           sizeof(pixel_ipc_ring.data[px_writepos]));
      px_writepos = (px_writepos + 1) % PIXEL_IPC_DATA_RING_DEPTH;
      a53_ipc_shm.px_ranging_writpos = px_writepos;
    }

    readpos = (readpos + 1) % PIXEL_RANGING_DATA_RING_DEPTH;
  }

  pixel_ranging_data_ring.read_index = readpos;

  return 0;
}

int main(void) {
  int err;

  Xil_ExceptionDisable();
  Xil_ExceptionInit();

  init_platform();
  init_pixel_ipc_memory();

  Xil_ExceptionEnable();

  pixel_processinit();
  wait_master(1);

  do {
    // Process events from master core_id
    process_events(1);

    // Try to process data and do power updates
    err = process_pixel_ranging_data();
  } while (err == 0);

  cleanup_platform();

  return 0;
}
