#include <gpio.h>
#include <infz.h>
#include <lwip/stats.h>
#include <mipiss.h>
#include <monitor.h>
#include <network.h>
#include <peripheral.h>
#include <string.h>
#include <system_config.h>
#include <task_queue.h>
#include <xil_printf.h>
#include <xtime_l.h>

#include "charge_control.h"
#include "firmware_time.h"
#include "inter_processor.h"
#include "lidar_model.h"
#include "spad_proc.h"
#include "version.h"
#include "xparameters.h"

struct infz lidar_info;

static u16 copy_embedded_data(u32 *dst, u32 count)
{
  uintptr_t base = XPAR_EMBEDDED_DATA_REGSIT_0_S_AXIL_BASEADDR;

  /// copy data from PL to PS
  for (u32 i = 0; i < count; i++) {
    dst[i] = Xil_In32(base + i * 4);
  }

  u8 *bview = (u8 *)dst;
  u16 k = 0;

  /// @note raw12 mipi data is sending out in the pattern of
  ///   [byte1, byte2, 0x55, byte3, byte4, 0x55, ...], we remove all 0x55 here
  for (u32 i = 0; i < count * 4; i++) {
    if ((i % 3) != 2)
      bview[k++] = bview[i];
  }

  return k;
}

/// @brief Parse and return the N side temperature from given embedded data
/// @param ebd pointer to embedded data
/// @param temp_nside pointer to destination float
/// @return valid or not
static bool get_imx4x9_temp_nside(const u8 *ebd, float *temp_nside) {
  s16 raw_temp_nside = *((s16 *)&ebd[0x4C]);

  if (raw_temp_nside == 0)
    return false;

  *temp_nside = raw_temp_nside / 128.0f;
  return true;
}

static void set_optimal_high_voltage(float temp_nside) {
  float digital = temp_nside * sys_conf.dynamic_hv_kp + sys_conf.dynamic_hv_kc;

  if (digital < 0.0)
    digital = 0;

  if (digital > 4000.0f)
    digital = 4000;

  u16 dac_output = (u16)digital;
  inter_processor.bias_dac = HV_TO_DAC(dac_output);
}

static void update_and_report_lidar_info(void *arg)
{
  XTime t;
  XTime_GetTime(&t);

  auto time_raw = timeMonotonicRaw();
  auto time_monotonic = ptpTimeMonotonic(time_raw);
  lidar_info.hdr.time_since_powerup =
      (time_monotonic.s * 1000000U) + (time_monotonic.ns / 1000U);

  auto time_offset = timeSubtractMod(ptpTimeTai(time_raw), time_monotonic);
  lidar_info.hdr.timeoffset_from_master =
      (time_offset.s * 1000000) + (time_offset.ns / 1000U);

  // set serial number
  lidar_info.hdr.serial_number = sys_conf.serial_number;

  // slave processor up
  // lidar_info.hdr.slave_ps_up = a53_ipc_shm.status.slv_active;

  // copy SPAD embbeded data
  lidar_info.sys_diag.length_of_data =
    copy_embedded_data(lidar_info.sys_diag.embedded_data, 65);

  // MIPI subsystem ISR mask for status
  lidar_info.sys_diag.mipi_csi2_event_mask = mipiss_isr_mask;

  // Network stats and errors
  lidar_info.sys_diag.net_raw_pbuf_alloc_ovfs = raw_pbuf_nomem_errors;
  lidar_info.sys_diag.net_lwip_link_drops = lwip_stats.link.drop;
  lidar_info.sys_diag.net_lwip_tx_errors = lwip_pkt_tx_errors;

  // SPAD Max Signal Values
  lidar_info.sys_diag.spad_max_signal = sys_conf.spad_max_signal;
  lidar_info.sys_diag.spad_max_unwrapped_signal = sys_conf.spad_max_unwrapped_signal;

  // CSI2 DMA erors
  lidar_info.sys_diag.csi2_dma_bd_errors = dma_bd_errors;
  lidar_info.sys_diag.csi2_dma_no_free_bd_errors = dma_no_free_bd_errors;

  lidar_info.sys_diag.csi2_dma_buffers_in_use = csi2_dma_buffer_use_count();
  lidar_info.sys_diag.csi2_dma_max_ring_level = csi2_dma_free_bd_count();

  if (PsSysMonEosIsSet()) {
    float sys_temp, sys_max_temp, sys_min_temp;

    PsSysMonReadOnchipTempsKelvin(&sys_temp, &sys_max_temp, &sys_min_temp);

    lidar_info.sys_diag.sysm_onchip_temp_k = INFZ_TEMPERATURE_UNIT(sys_temp);
    lidar_info.sys_diag.sysm_onchip_min_temp_k = INFZ_TEMPERATURE_UNIT(sys_min_temp);
    lidar_info.sys_diag.sysm_onchip_max_temp_k = INFZ_TEMPERATURE_UNIT(sys_max_temp);
  }

  // lidar_info.hdr.timestatus = imx459_get_devsts();
  udp_transmit_data((uint8_t *)&lidar_info, sizeof(lidar_info));

  float temp_nside;

  if (get_imx4x9_temp_nside((const u8 *)lidar_info.sys_diag.embedded_data, &temp_nside))
  {
    if (!STATIC_HV_ENABLED(sys_conf.hv))
      set_optimal_high_voltage(temp_nside);
  }
}

/// @brief Some system maintain daemon task
/// @param a this is unused, it should be NULL for now
void ultra_lidar_system_mtask(void *a) {
  u8 laser_powers[ALIGNED_LASER_COUNT] __aligned(4);

  // Set max power to all 31 if feed forward is off or in single laser mode
  if (sys_conf.single_laser_col_enable != 0 ||
      sys_conf.probing_ffwd_enabled == 0)
  {
    memset(laser_powers, 0x1f, LASER_COUNT);

    ChargeControlWriteLaserPowerLevelClamps(
      XPAR_CHARGE_CONTROL_0_S00_AXI_BASEADDR,
      (const u32 *)laser_powers,
      ALIGNED_LASER_COUNT / 4
    );
  }
}

void monitor_init(void)
{
  lidar_info.hdr.signature = INFZ_SIGNATURE;
  lidar_info.hdr.infz_header_magic = INFZ_HEADER_MAGIC;
  lidar_info.hdr.model_enum = X120_ULTRA_MODEL_ENUM;
  lidar_info.hdr.release_version.U = SPAD_VERSION_NUMBER;
  lidar_info.hdr.part_number[0] = DEFAULT_PARTNUM_0;
  lidar_info.hdr.part_number[1] = DEFAULT_PARTNUM_1;
  lidar_info.hdr.timeoffset_from_master = 0;
  lidar_info.hdr.timestatus = 0;
  lidar_info.hdr.slave_ps_up = 0;
  lidar_info.sys_diag.diagnosis_type = DIAG_TYPE_SPAD_GEN2_EBD;
  lidar_info.sys_diag.diagnosis_size = sizeof(lidar_info.sys_diag);
  lidar_info.sys_diag.sku_software = 1;

  strncpy((char *)lidar_info.hdr.model_name, MODEL_NAME,
          sizeof(lidar_info.hdr.model_name));

  task_queue_register_periodic(update_and_report_lidar_info, NULL, 500);
  task_queue_register_periodic(ultra_lidar_system_mtask, NULL, 100);
}
