

#include <stdbool.h>
#include <sleep.h>
#include <string.h>
#include "xil_cache.h"
#include "xil_exception.h"
#include "xstatus.h"
#include "asm_includes.h"
#include "inter_processor.h"
#include "retro_classification.h"
#include "probing_data_proc.h"
#include "platform.h"
#include "utils.h"

#define SET_PS_STATE(x)   a53_ipc_shm.status.slv_active = (x)

static void update_parameters(void) {
  parameters_conf.yy0_k2 = a53_ipc_shm.syscfg.yy0_k2;
  parameters_conf.yy0_k1 = a53_ipc_shm.syscfg.yy0_k1;
  parameters_conf.yy0_c = a53_ipc_shm.syscfg.yy0_c;
  parameters_conf.yy2_k2 = a53_ipc_shm.syscfg.yy2_k2;
  parameters_conf.yy2_k1 = a53_ipc_shm.syscfg.yy2_k1;
  parameters_conf.yy2_c = a53_ipc_shm.syscfg.yy2_c;

  /// This is used as sliding window size
  u8 sws = a53_ipc_shm.syscfg.max_power_delay_exit_padding;

  // Invalid range is 1..60
  sws = MAX(sws, 1);
  sws = MIN(sws, 60);

  parameters_conf.max_power_delay_exit_padding = sws;
  parameters_conf.max_power_delay = a53_ipc_shm.syscfg.max_power_delay;
  parameters_conf.power_level = a53_ipc_shm.syscfg.power_level & 0x1f;

  memcpy(&parameters_conf.retro_power_limits[0],
         &a53_ipc_shm.syscfg.retro_power_limits[0],
         sizeof(parameters_conf.retro_power_limits));

  parameters_conf.ref_pulse_dist_start = a53_ipc_shm.syscfg.ref_pulse_dist_start;
  parameters_conf.ref_pulse_dist_end = a53_ipc_shm.syscfg.ref_pulse_dist_end;
  parameters_conf.img_pulse_dist = a53_ipc_shm.syscfg.img_pulse_dist;
  parameters_conf.etalon_dist_thresh = a53_ipc_shm.syscfg.etalon_dist_thresh;
  parameters_conf.etalon_int_ratio = ((float)a53_ipc_shm.syscfg.etalon_int_ratio) / 100.0f;
  parameters_conf.etalon_int_thresh = a53_ipc_shm.syscfg.etalon_int_thresh;
  parameters_conf.yy_ref_k2 = a53_ipc_shm.syscfg.yy_ref_k2;
  parameters_conf.yy_ref_k1 = a53_ipc_shm.syscfg.yy_ref_k1;
  parameters_conf.yy_ref_c = a53_ipc_shm.syscfg.yy_ref_c;

  memcpy(parameters_conf.int_cut_mp_lut,
         a53_ipc_shm.syscfg.mp_int_cut_distance_lut,
         sizeof(parameters_conf.int_cut_mp_lut) * 3);

  parameters_conf.probe_int_cut_thresh = a53_ipc_shm.syscfg.probe_int_cut_thresh;
  parameters_conf.probe_int_cut_bloom_thresh = a53_ipc_shm.syscfg.probe_int_cut_bloom_thresh;
  parameters_conf.adaptive_power_bloom_count = a53_ipc_shm.syscfg.adaptive_power_bloom_count;
  parameters_conf.adaptive_power_retro_offset = a53_ipc_shm.syscfg.adaptive_power_retro_offset;
  parameters_conf.adaptive_power_bloom_offset = a53_ipc_shm.syscfg.adaptive_power_bloom_offset;

  uint8_t retro_enable_flags = a53_ipc_shm.syscfg.retro_enable_flags;
  parameters_conf.retro_en[0] = (retro_enable_flags & RETRO_REF_EN) > 0;
  parameters_conf.retro_en[1] = (retro_enable_flags & RETRO_IMG_EN) > 0;
  parameters_conf.retro_en[2] = (retro_enable_flags & RETRO_ETA_EN) > 0;
  parameters_conf.retro_en[3] = (retro_enable_flags & RETRO_ADP_EN) > 0;

  parameters_conf.enc_inc = a53_ipc_shm.syscfg.spad_trg_enc_incr;
  parameters_conf.ff_enabled = a53_ipc_shm.syscfg.probing_ffwd_enabled != 0;

  parameters_conf.small_retro_max_count = a53_ipc_shm.syscfg.small_retro_max_count;
  parameters_conf.retro_max_px_gap = a53_ipc_shm.syscfg.retro_max_px_gap;
  parameters_conf.small_retro_neighbor_count = a53_ipc_shm.syscfg.small_retro_neighbor_count;
  parameters_conf.small_retro_delta_d = a53_ipc_shm.syscfg.small_retro_delta_d;
  parameters_conf.small_retro_fwhm_c = a53_ipc_shm.syscfg.small_retro_fwhm_c;
  parameters_conf.small_retro_max_span = a53_ipc_shm.syscfg.small_retro_max_span;
  parameters_conf.small_retro_entry_padding = a53_ipc_shm.syscfg.small_retro_entry_padding;

  parameters_conf.spad_probe_max_signal = a53_ipc_shm.syscfg.spad_probe_max_signal;
  parameters_conf.border_pxl_pl_offset = a53_ipc_shm.syscfg.border_pxl_pl_offset;
  // parameters_conf.ratio_thresh = a53_ipc_shm.syscfg.ratio_thresh;

  clsmerge_ddelta_max = a53_ipc_shm.syscfg.cluster_merge_max_dist_delta / 1000.0f;
  clsmerge_vsize_max = a53_ipc_shm.syscfg.cluster_merge_max_vsize * 1.0f;
  small_retro_dist_cutoff = a53_ipc_shm.syscfg.small_retro_dist_cutoff / 1000.0f;
}

/// @brief Initialize application states
/// @return XST_SUCCESS if no error, otherwise return error status 
XStatus appinit(void) {
  retroClassficationInit();
  buildFastChnlMaps();
  return XST_SUCCESS;
}

/// @brief Wait for A53 core_0 to release token before initialize states
void wait_master(void) {
  a53_ipc_shm.events[0].u = 0;

  while (a53_ipc_shm.events[0].u == 0) {
    nop();
  }
}

void process_events(void) {
  u32 u;
  slave_events_t ev;

  u = a53_ipc_shm.events[0].u;

  if (u != 0) {
    a53_ipc_shm.events[0].u = 0;
    ev.u = u;

    if (ev.new_mapping != 0) {
      buildFastChnlMaps();
    }

    if (ev.new_params != 0) {
      update_parameters();
    }

    if (ev.new_retro_params != 0) {
      retroClassificationTablesUpdate();
    }
  }
}

/// @brief Function to run periodically in main loop
/// @return 0 if no error, otherwise error code that will cause main loop to break 
int process_pixel_ranging_data(void) {
  u32 p = a53_ipc_shm.pixel_ring_head;
  u32 tail = a53_ipc_shm.pixel_ring_tail;

  while (p != tail) {
    Xil_DCacheInvalidateRange((INTPTR)a53_ipc_shm.pixel_ring[p],
                              sizeof(struct spad_gen2_range_dma));

    process_probing_data((const struct spad_gen2_range_dma *)a53_ipc_shm.pixel_ring[p]);

    p = (p + 1) % PIXEL_RING_SIZE;
  }

  a53_ipc_shm.pixel_ring_head = p;

  return 0;
}

int main()
{
  int e;

  Xil_ExceptionDisable();
  Xil_ExceptionInit();

  init_platform();

  wait_master();

  Xil_ExceptionEnable();

  if (appinit() != XST_SUCCESS)
    return -1;

  SET_PS_STATE(1);

  do {
    // Process events from master core
    process_events();

    // Try to process data and do power updates
    e = process_pixel_ranging_data();
  } while (e == 0);

  SET_PS_STATE(0);

  cleanup_platform();

  return e;
}