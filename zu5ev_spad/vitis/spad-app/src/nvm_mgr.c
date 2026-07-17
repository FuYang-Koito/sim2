#include <driver/sony_imx459.h>
#include <driver/sony_imx459_reg.h>
#include <driver/sony_imx479.h>
#include <driver/imx4x9_signal_ctrl.h>
#include <driver/qspi_flash.h>
#include <lwip/ip.h>
#include <string.h>
#include <math.h>
#include <system_config.h>
#include <version.h>
#include <peripheral.h>

#include "bootinfo.h"
#include "app/vmem.h"
#include "app/retro_classification.h"
#include "nvm_mgr.h"
#include "utils.h"
#include "stdv.h"

static uint8_t DEFAULT_HW_ADDR[] = {
    0x18, 0x12, 0x12, 0x00, 0x00, 0x01,
};

/// @brief The 6th tap is 64 as B2 has only 13-taps FIR filter
static uint8_t DEFAULT_FIR_PARAMS[] = {
    0, 1, 3, 7, 10, 11, 11, 10, 8, 3, 0,
    0, 0, 0, 0,  0,  0,  0,  0, 0, 0, 0,
    0, 0, 0, 0,  0,  0,  0,  0, 0, 0,
};

static int32_t DEFAULT_ENCODER_FILTER_PARAMS[] = {
    0x7f54ee,   0x100ab56, 0x1002353, 0xf51f,
    0x007fbb82, 0x10044bf, 0x1000610, 0x5649a,
};

static float DEFAULT_SIGNAL_LADDERS[] = {
  5.09259259e-04, 1.62500000e-02, 3.30324074e-02, 5.10416667e-02,
  7.05092593e-02, 9.17824074e-02, 1.15312500e-01, 1.41770833e-01,
  1.72187500e-01, 2.08333333e-01, 2.53506944e-01, 3.14965278e-01,
  4.09722222e-01, 5.32766204e-01, 6.18969907e-01, 6.76215278e-01,
  7.19178241e-01, 7.53981481e-01, 7.83495370e-01, 8.09293981e-01,
  8.32314815e-01, 8.53194444e-01, 8.72361111e-01, 8.90104167e-01,
  9.06655093e-01, 9.22210648e-01, 9.36886574e-01, 9.50798611e-01,
  9.64039352e-01, 9.76678241e-01, 9.88796296e-01, 1.0
};

BootInfo appimg_boot_info;

Tx2RxMap tx2rx_fast_map = { 0 };

bool jumping_to_factory = false;

static void spad_timing_config_init()
{
  struct spad_trg_ctl_lut *c = &imx4x9_sigctrl_config;

  memset((void *)c, 0, sizeof(*c));

  c->n_slot = 64;         // # of S_SYNC pulses in a F_SYNC pulse
  c->n_trg_i = 16;        // # of TRG_I pulses in a S_SYNC pulse (max 24 pulses)
  c->t_trg_s = 8;         // 80ns (S_SYNC rise to 1st TRG_I rise interval, min 25ns)
  c->t_ssync_l = 15000;   // 150us (S_SYNC low time, min 5us)
  c->t_ssync_s = 100;     // 1us (F_SYNC rise to S_SYNC rise interval, min 800ns)
  c->t_ssync_e = 10;      // 100ns (S_SYNC drop to F_SYNC drop, min 25ns)
  c->t_fsync_l = 1000000; // 10ms (F_SYNC drop to F_SYNC rise interval)

  // TRG_I config
  for (int i = 0; i < ARRAY_SIZE(c->trgs); i++) {
    c->trgs[i].t_trg = 400;       // 4us   (min 3us)
    c->trgs[i].t_trgh = 20;       // 200ns (min 100ns)
    c->trgs[i].trig_l1_ofst = 0;  // no delay
  }

  // PST_TRG config
  c->pst_trg.t_ptrgs = 127; // 100ns (TRI_I end to PST_TRG rise interval)
  c->pst_trg.t_ptrgh = 15;  // 150ns (PST_TRG pulse width, min 100ns)
  c->pst_trg.t_ptrge = 20;  // 200ns (PST_TRG drop to S_SYNC drop, min 125ns)
}

static void nvm_set_sys_conf_defaults() {
  sys_conf = (struct system_config){};

  sys_conf.serial_number = 1;
  memcpy(sys_conf.src_mac, DEFAULT_HW_ADDR, 6);
  sys_conf.src_ip = PP_HTONL(LWIP_MAKEU32(192, 168, 32, 32));

  sys_conf.spad_trigger_ctrl.nr_trg_i = SONY_IMX459_TRG_I_PER_SSYNC;
  sys_conf.nr_slot = SONY_IMX459_SLOT_PER_FSYNC;
  // unit in 10ns, due to hardware clock is 100mhz
  sys_conf.spad_trigger_ctrl.t_trg = 400;
  sys_conf.spad_trigger_ctrl.t_ssyn = 15000;
  sys_conf.imx4x9_devsts_active = IMX_DEVST_NOT_CONNECTED;
  sys_conf.spad_hist_sample_start = 0;
  sys_conf.spad_hist_sample_end = 641;
  sys_conf.spad_sw_trigger_en = 0;
  sys_conf.spad_sw_trigger_period = 10000000 / 10;  // default 0.01s
  sys_conf.pixel_format = PIXEL_FORMAT_STDV;

#if SONY_IMX459_HISTOGRAM_MODE
  sys_conf.spad_device_mode = SONY_IMX459_OUT_DATA_MODE_HISTOGRAM_MODE;
#else
  sys_conf.spad_device_mode = SONY_IMX459_OUT_DATA_MODE_RANGING_MODE;
#endif

  // MST related
  sys_conf.mst_dac = 100;
  sys_conf.mst_half_period = 9900990;
  sys_conf.mst_drive_period = 6250;

  sys_conf.mst_enc_cnt_init = 0;
  sys_conf.mst_enc_inc_per_rev = 0;
  sys_conf.mst_enc_z_per_period = 1;
  sys_conf.mst_enc_measure_int = 0;
  sys_conf.mst_enc_time_ent_ld = 0;

  sys_conf.spad_trg_encoder_check = 0;
  // The default is ±20°.
  sys_conf.spad_trg_enc_lower = -40960;
  sys_conf.spad_trg_enc_higher = 40960;
  sys_conf.spad_trg_enc_dir_invert = 0;

  sys_conf.spad_trg_enc_lower_roi = sys_conf.spad_trg_enc_lower / 2;
  sys_conf.spad_trg_enc_higher_roi = sys_conf.spad_trg_enc_higher / 2;

  sys_conf.drive_big_mirror = 1;
  sys_conf.drive_small_mirror = 1;

  sys_conf.spad_charge_mask = -1;

  sys_conf.power_level = 1;

  // By the time we get to having more than 1 setup, we should make this number
  // 0 and use the firmware tool.
  sys_conf.encoder_correction_small = -800;

  sys_conf.cluster_merge_max_dist_delta = 500;
  sys_conf.cluster_merge_max_vsize = 1500;

  // FIR
  sys_conf.spad_fir_use_32taps = 1;

  // ENC dc flt
  for (int i = 0; i < 8; ++i) {
    // coefficient from ASIC team comes as 25-bit signed number
    // we do signed extension here, as a temporary solution, so ASIC team's data
    // set can be easily converted
    sys_conf.enc_dc_fle_coeff[i] = (DEFAULT_ENCODER_FILTER_PARAMS[i] << 7) >> 7;
  }

  sys_conf.psi = NVM_CONFIG_PSI;
}

static void nvm_set_charging_table_defaults() {
  // default charge table
  for (int lid = 0; lid < CHARGE_TABLE_LASER_COUNT; ++lid) {
    for (int pl = 0; pl < MAX_POWER_LEVEL; ++pl) {
      for (int i = 0; i < MAX_LASER_CHARGES_PER_SSYNC; ++i) {
        charging_table.active_charging_table.tables[lid].rails[pl].times[i] = 100;
      }
    }
  }

  for (int lid = 0; lid < CHARGE_TABLE_LASER_COUNT; ++lid) {
    for (int pl = 0; pl < MAX_POWER_LEVEL; ++pl) {
      charging_table.ref_charging_table.tables[lid].times[pl] = 30;
    }
  }
}

void nvm_sanitize_spad_config(void) {
  /// Left column laser RX config
  if (sys_conf.laser_spad_hbins[0] < 1 ||
      sys_conf.laser_spad_hbins[0] > 21) {
    sys_conf.laser_spad_hbins[0] = 18;
  }

  if (sys_conf.laser_spad_hoffsts[0] + sys_conf.laser_spad_hbins[0] > 105)
  {
    sys_conf.laser_spad_hoffsts[0] = 105 - sys_conf.laser_spad_hbins[0];
  }

  /// Right column laser RX config
  if (sys_conf.laser_spad_hbins[1] < 1 ||
      sys_conf.laser_spad_hbins[1] > 21) {
    sys_conf.laser_spad_hbins[1] = 18;
  }

  if (sys_conf.laser_spad_hoffsts[1] + sys_conf.laser_spad_hbins[1] > 105)
  {
    sys_conf.laser_spad_hoffsts[1] = 105 - sys_conf.laser_spad_hbins[1];
  }

  if (sys_conf.h_bin_factor < 1 ||
      sys_conf.h_bin_factor > 21)
    sys_conf.h_bin_factor = 18;

  if (sys_conf.h_roi_offset > 104)
    sys_conf.h_roi_offset = 0;

  if (sys_conf.spad_trigger_ctrl.nr_trg_i < 1)
    sys_conf.spad_trigger_ctrl.nr_trg_i = 1;

  if (sys_conf.spad_trigger_ctrl.nr_trg_i > 16)
    sys_conf.spad_trigger_ctrl.nr_trg_i = 16;

  /// Make sure ref TRG_I count is not greater than total TRG_I count
  if (sys_conf.spad_ref_pulse_count > sys_conf.spad_trigger_ctrl.nr_trg_i)
    sys_conf.spad_ref_pulse_count = sys_conf.spad_trigger_ctrl.nr_trg_i;

  if (sys_conf.probing_trig_cnt < 1)
    sys_conf.probing_trig_cnt = 1;

  if (sys_conf.probing_trig_cnt > 16)
    sys_conf.probing_trig_cnt = 16;

  /// Make sure ref TRG_I count is not greater than total TRG_I count
  if (sys_conf.probing_ref_trig_cnt > sys_conf.probing_trig_cnt)
    sys_conf.probing_ref_trig_cnt = sys_conf.probing_trig_cnt;

  if (sys_conf.distmask > 1023 || sys_conf.distmask < 1)
    sys_conf.distmask = 6;

  bool bad_signal_ladders = false;

  for (int i = 1; i < ARRAY_SIZE(sys_conf.power_signal_ladders); i++)
  {
    if (sys_conf.power_signal_ladders[i] < sys_conf.power_signal_ladders[i - 1]) {
      bad_signal_ladders = true;
      break;
    }
  }

  if (bad_signal_ladders) {
    memcpy(sys_conf.power_signal_ladders, DEFAULT_SIGNAL_LADDERS,
           sizeof(sys_conf.power_signal_ladders));
  }
  // Make sure Temp/HV linear coeffs is in valid range
  if (isnan(sys_conf.dynamic_hv_kp) ||
      isnan(sys_conf.dynamic_hv_kc) ||
      isinf(sys_conf.dynamic_hv_kp) ||
      isinf(sys_conf.dynamic_hv_kc)
      )
  {
    sys_conf.dynamic_hv_kp = 15.0f;
    sys_conf.dynamic_hv_kc = 1900.0;
  }

  if (sys_conf.dynamic_hv_kp < 0.0f || sys_conf.dynamic_hv_kp > 30.0f)
    sys_conf.dynamic_hv_kp = 15.0f;

  if (sys_conf.dynamic_hv_kc < 1000.0f || sys_conf.dynamic_hv_kc > 2500.0f)
    sys_conf.dynamic_hv_kc = 1900.0;

  if (sys_conf.prob_main_line_delay > 40)
    sys_conf.prob_main_line_delay = 40;

  if (sys_conf.probe_int_cut_thresh > 216)    // FIXME Joe: max probe signal with 4 pulse and 6 column is 6 * 3 *3 * 4
    sys_conf.probe_int_cut_thresh = 216;

  if (sys_conf.adaptive_power_retro_offset > MAX_POWER_LEVEL - 1)
    sys_conf.adaptive_power_retro_offset = MAX_POWER_LEVEL - 1;

  if (sys_conf.adaptive_power_bloom_offset > MAX_POWER_LEVEL - 1)
    sys_conf.adaptive_power_bloom_offset = MAX_POWER_LEVEL - 1;

  if (sys_conf.small_retro_neighbor_count > GEN2_PIXEL_PER_SCAN - 1)
    sys_conf.small_retro_neighbor_count = GEN2_PIXEL_PER_SCAN - 1;

  if (sys_conf.small_retro_entry_padding > 5)
    sys_conf.small_retro_entry_padding = 5;

  int roi_p2m_delay = sys_conf.spad_trg_enc_incr *
    sys_conf.prob_main_line_delay / sys_conf.spad_trg_enc_incr_roi;

  if (abs(roi_p2m_delay - sys_conf.roi_prob_main_line_delay) > 2) {
    sys_conf.roi_prob_main_line_delay = roi_p2m_delay;
  }
}

static XStatus read_dist_correction_table() {
  XStatus status;

  status = QspiFlashRead(&flash_dev, NVM_DST_CORR_TABLE_OFFSET,
                         (u8 *)dist_correction_table, NVM_DST_CORR_TABLE_SIZE);

  u32 psi = dist_correction_table[DIST_CORR_TABLE_SIZE - 1];

  if (status != XST_SUCCESS || psi != NVM_DST_CORR_TABLE_PSI) {
    memcpy(dist_correction_table, DIST_CORRECTION_TABLE,
           sizeof(DIST_CORRECTION_TABLE));
  }

  return status;
}

static XStatus nvm_read_config() {
  XStatus status;
  u32 psi;

  status = QspiFlashRead(&flash_dev, NVM_CONFIG_OFFSET, (u8 *)&sys_conf, NVM_CONFIG_SIZE);

  if (status != XST_SUCCESS) {
    return XST_FAILURE;
  }

  if (sys_conf.psi != NVM_CONFIG_PSI) {
    nvm_set_sys_conf_defaults();

    status = QspiFlashWrite(&flash_dev, NVM_CONFIG_OFFSET, (u8 *)&sys_conf, NVM_CONFIG_SIZE);

    if (status != XST_SUCCESS) {
      xil_printf("Unable to write sysconf to flash\r\n");
      return XST_FAILURE;
    }
  }

  if (sys_conf.h_bin_factor < 1 ||
      sys_conf.h_bin_factor > 21)
    sys_conf.h_bin_factor = 10;

  if (sys_conf.h_roi_offset > 150)
    sys_conf.h_roi_offset = 3;

  if (sys_conf.spad_trigger_ctrl.nr_trg_i <= sys_conf.spad_ref_pulse_count)
  {
    sys_conf.spad_trigger_ctrl.nr_trg_i = 16;
    sys_conf.spad_ref_pulse_count = 0;
  }

  /// FIXME(Tracy): Remove hard-coded context config values after test
  for (int i = 0; i < ARRAY_SIZE(DEFAULT_FIR_PARAMS); ++i) {
    sys_conf.spad_fir_param[i] = DEFAULT_FIR_PARAMS[i];
  }

  if (sys_conf.probing_power_level < 1 ||
      sys_conf.probing_power_level > 32) {
    sys_conf.probing_power_level = 15;
  }

  // These numbers would cause program to die if not set correctly
  if (sys_conf.yy0_k1 < -2.0f ||
      sys_conf.yy0_k1 > 2.0f) {
    sys_conf.yy0_k1 = 1.0f;
  }

  if (sys_conf.yy0_k2 < -2.0f ||
      sys_conf.yy0_k2 > 2.0f) {
    sys_conf.yy0_k2 = 1.0f;
  }

  if (sys_conf.yy0_c < -2.0f ||
      sys_conf.yy0_c > 2.0f) {
    sys_conf.yy0_c = 1.0f;
  }

  if (sys_conf.yy2_k1 < -2.0f ||
      sys_conf.yy2_k1 > 2.0f) {
    sys_conf.yy2_k1 = 1.0f;
  }

  if (sys_conf.yy2_k2 < -2.0f ||
      sys_conf.yy2_k2 > 2.0f) {
    sys_conf.yy2_k2 = 1.0f;
  }

  if (sys_conf.yy2_c < -2.0f ||
      sys_conf.yy2_c > 2.0f) {
    sys_conf.yy2_c = 1.0f;
  }

  if (sys_conf.yy_ref_k1 < 0.0f ||
      sys_conf.yy_ref_k1 > 500.0f) {
    sys_conf.yy_ref_k1 = 1.0f;
  }

  // Use yy_ref_k2 for new retro_threshold logic 
  if (sys_conf.yy_ref_k2 < 0 ||
      sys_conf.yy_ref_k2 > 1000.0f) {
    sys_conf.yy_ref_k2 = 0.0f;
  }

  if (sys_conf.yy_ref_c < 0.0f ||
      sys_conf.yy_ref_c > 1000.0f) {
    sys_conf.yy_ref_c = 1.0f;
  }

  if (sys_conf.pxl_overlap_count > 5)
    sys_conf.pxl_overlap_count = 5;

  if (sys_conf.cluster_merge_max_dist_delta > 2000 ||
      sys_conf.cluster_merge_max_dist_delta < 5) {
    sys_conf.cluster_merge_max_dist_delta = 500;
  }

  if (sys_conf.cluster_merge_max_vsize > 5000 ||
      sys_conf.cluster_merge_max_vsize < 10) {
    sys_conf.cluster_merge_max_vsize = 1500;
  }

  if (sys_conf.small_retro_dist_cutoff < 100 * 1000) {
    sys_conf.small_retro_dist_cutoff = 150 * 1000;
  }

  /// @note this is just to test the default config for ambient active illumination
  // sys_conf.trigger_period = 50;   // 500ns per trigger
  // sys_conf.start_delay = 3;       // 30ns delay
  // sys_conf.trigger_count = 3;     // 4 fires
  // sys_conf.charging_time = 200/2; // 200ns
  // sys_conf.charging_period = 30;  // 300ns
  // sys_conf.fire_signal_width = 4; // 40ns wide fire pulse 
  // sys_conf.charging_enabled = 1;  // enable charging

  // sys_conf.spad_trg_enc_lower_roi = sys_conf.spad_trg_enc_lower / 2;
  // sys_conf.spad_trg_enc_higher_roi = sys_conf.spad_trg_enc_higher / 2;
  // sys_conf.spad_trg_enc_incr_roi = sys_conf.spad_trg_enc_incr / 2;

  nvm_sanitize_spad_config();

  sanitize_mp_dst_tables();

  buildFastIdMappings();

  QspiFlashRead(&flash_dev, NVM_CHARGE_TABLE_PSI_OFFSET, (u8 *)&psi, 4);

  if (psi != NVM_CHARGE_TABLE_PSI_MAGIC) {
    nvm_set_charging_table_defaults();

    status = QspiFlashWrite(&flash_dev, NVM_CHARGE_TABLE_OFFSET, (u8 *)&charging_table,
                            NVM_CHARGE_TABLE_SIZE);

    if (status != XST_SUCCESS) {
      xil_printf("Unable to write charge table to flash\r\n");
      return XST_FAILURE;
    }

    psi = NVM_CHARGE_TABLE_PSI_MAGIC;

    status = QspiFlashWrite(&flash_dev, NVM_CHARGE_TABLE_PSI_OFFSET, (u8 *)&psi,
                            4);

    if (status != XST_SUCCESS) {
      xil_printf("Unable to write charge table PSI to flash\r\n");
      return XST_FAILURE;
    }

  } else {
    status = QspiFlashRead(&flash_dev, NVM_CHARGE_TABLE_OFFSET, (u8 *)&charging_table,
                           NVM_CHARGE_TABLE_SIZE);

    if (status != XST_SUCCESS) {
      xil_printf("Unable to read charge table from flash\r\n");

      // @note: set table to default to prevent any potential damage to lasers
      nvm_set_charging_table_defaults();

      return XST_FAILURE;
    }
  }

  status = QspiFlashRead(&flash_dev, NVM_REGISTER_INIT_OFFSET, (u8 *)&register_init_data[0],
                         sizeof(register_init_data));

  if (status != XST_SUCCESS) {
    xil_printf("Unable to read register init data from flash\r\n");
  }

  status = read_dist_correction_table();

  if (status != XST_SUCCESS) {
    xil_printf("Unable to read dist correction table from flash\r\n");
  }

  sys_conf.model_enum = X120_ULTRA_MODEL_ENUM;
  sys_conf.sw_version = SPAD_VERSION_NUMBER;

  spad_timing_config_init();

  if (sys_conf.spad_ref_pulse_count > 3)
    sys_conf.spad_ref_pulse_count = 3;

  // @note: disable fire on power up if not in ranging mode, else use stored value, fix this
  if (sys_conf.spad_device_mode != SONY_IMX459_OUT_DATA_MODE_RANGING_MODE)
    sys_conf.spad_sw_trigger_en = 0;

  // This field is supposed to be only set by the computer and cleared
  // automatically.
  sys_conf.encoder_calibration_request = 0;

  // @note: do not send ambient data packet by default
  sys_conf.ambient_data_pkts_enabled = 0;

  // @note: do not enable single column mode by default
  sys_conf.single_laser_col_enable = 0;

  // By default we don't send out probe packets, this is assumed as a debug feature
  sys_conf.probe_pkt_enabled = 0;

  sys_conf.retro_label_enabled = 0;

  return XST_SUCCESS;
}

XStatus read_boot_info() {
  XStatus status;

  status = QspiFlashRead(&flash_dev, BOOT_INFO_OFFSET,
                         (u8 *)&appimg_boot_info, sizeof(appimg_boot_info));

  if (status != XST_SUCCESS) {
    xil_printf("Unable to read boot info from flash\r\n");
    return status;
  }

  if (appimg_boot_info.psi != BOOT_INFO_PSI) {
    return XST_FAILURE;
  }

  return status;
}

void nvm_mgr_init(void)
{
  if (nvm_read_config() != XST_SUCCESS) {
    xil_printf("Unable to load nvm config from flash\r\n");
  }

  if (read_boot_info() != XST_SUCCESS) {
    xil_printf("Unable to load bootinfo config from flash\r\n");
  }
}

XStatus likely_set_boot_auto() {
  XStatus status = XST_SUCCESS;

  if (appimg_boot_info.psi != BOOT_INFO_PSI)
    return XST_FAILURE;

  /// Set auto bit on if this is the first time after OTA
  if (appimg_boot_info.newly_booted) {
    appimg_boot_info.newly_booted = 0;
    appimg_boot_info.boot_auto = 1;

    status = QspiFlashWrite(&flash_dev, BOOT_INFO_OFFSET,
                            (u8 *)&appimg_boot_info, sizeof(appimg_boot_info));
  }

  return status;
}

XStatus unset_boot_auto() {
  XStatus status = XST_SUCCESS;

  if (appimg_boot_info.psi != BOOT_INFO_PSI)
    return XST_FAILURE;

  // clear auto bit and set jmp from app bit before boot to factory
  appimg_boot_info.boot_auto = 0;
  appimg_boot_info.jmp_from_app = 1;

  status = QspiFlashWrite(&flash_dev, BOOT_INFO_OFFSET,
                          (u8 *)&appimg_boot_info, sizeof(appimg_boot_info));

  return status;
}

static Rx2TxMap rx2tx_fast_map = { 0 };

void buildFastChnlMapsImpl(void) {
  memset(&rx2tx_fast_map, 0, sizeof(rx2tx_fast_map));
  memset(&tx2rx_fast_map, 0, sizeof(tx2rx_fast_map));
  for (int pxl = 0; pxl < GEN2_PIXEL_PER_SCAN; pxl++)
  {
    Rx2TxMapEntry *re = &rx2tx_fast_map.entries[pxl];
    u8 laser_id = MIN(sys_conf.pixel2laser_map[pxl], LASER_COUNT - 1);
    Tx2RxMapEntry *te = &tx2rx_fast_map.entries[laser_id];
    te->pix_ids[te->count++] = pxl;
    re->laser_ids[re->count++] = laser_id;
  }

  for (int lid = 0; lid < LASER_COUNT; lid++)
  {
    Tx2RxMapEntry *te = &tx2rx_fast_map.entries[lid];
    u16 lower_pxl = te->pix_ids[0];
    u16 upper_pxl = te->pix_ids[te->count];
    for (int c = 0; c < sys_conf.pxl_overlap_count; c++) {
      if (lower_pxl - c > 0)
        te->border_pix_ids[te->border_count++] = lower_pxl - c;
      if (upper_pxl + c < GEN2_PIXEL_PER_SCAN)
        te->border_pix_ids[te->border_count++] = upper_pxl + c;
    }
  }
}

void buildFastIdMappings(void) {
  buildFastChnlMapsImpl();
}

void GetActiveAmbientConfig(ActiveAmbientConfig *aaconf)
{
  aaconf->trigger_period = sys_conf.trigger_period;
  aaconf->start_delay = sys_conf.start_delay;
  aaconf->trigger_count = sys_conf.trigger_count;
  aaconf->charging_time = sys_conf.charging_time;
  aaconf->charging_period = sys_conf.charging_period;
  aaconf->fire_signal_width = sys_conf.fire_signal_width;
  aaconf->charging_enabled = sys_conf.charging_enabled != 0;
}
