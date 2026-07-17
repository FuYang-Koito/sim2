#include <charge_control.h>
#include <evflag.h>
#include <gpio.h>
#include <intc.h>
#include <lwip/igmp.h>
#include <lwip/ip.h>
#include <monitor.h>
#include <network.h>
#include <peripheral.h>
#include <sleep.h>
#include <stdio.h>
#include <system_config.h>
#include <task_queue.h>
#include <utils.h>
#include <xiicps.h>
#include <xil_printf.h>
#include <xparameters.h>

#include "app/stdv_packet_combine.h"
#include "bootinfo.h"
#include "driver/imx4x9_dev.h"
#include "driver/imx4x9_signal_ctrl.h"
#include "driver/mst_driver.h"
#include "driver/sony_imx479.h"
#include "imx_register_init.h"
#include "inter_processor.h"
#include "multiboot.h"
#include "nvm_mgr.h"
#include "pixel_ipc_data.h"
#include "platform.h"
#include "random.h"
#include "spad_proc.h"
#include "xpseudo_asm.h"

#define SONY_IMX_IIC_ADDRESS (0x1A)

static void application_setup(void)
{
  peripheral_init();
  nvm_mgr_init();
  randomSetup(sys_conf.serial_number);
  setup_netif_and_connections();
  monitor_init();

  UltraLaserPowerController_Sync(&ultra_power_control);

  ChargeControlWirteChargeTable(XPAR_CHARGE_CONTROL_0_S00_AXI_BASEADDR,
                                (const u32 *)&ACTIVE_CHARGING_TABLE, 0,
                                sizeof(ACTIVE_CHARGING_TABLE) / 4);

  ChargeControlWriteRefChargeTable(&ultra_power_control,
                                   (const u32 *)&REF_CHARGING_TABLE, 0,
                                   sizeof(REF_CHARGING_TABLE) / 4);

  ChargeControlSetPower(XPAR_CHARGE_CONTROL_0_S00_AXI_BASEADDR,
                        sys_conf.power_level & 0x1f, sys_conf.is_auto_power_enabled);

  ChargeControlSetProbingPower(XPAR_CHARGE_CONTROL_0_S00_AXI_BASEADDR,
                               sys_conf.probing_power_level);

  ChargeControlWirteChannelOnMask(XPAR_CHARGE_CONTROL_0_S00_AXI_BASEADDR,
                                  sys_conf.spad_charge_mask);

  imx4x9_trg_ctrl_config();

  spad_proc_init();
  stdv_combine_init();
  mst_driver_param_sync();
}

static void ipc_init()
{
  inter_processor.bias_dac = HV_TO_DAC(sys_conf.hv);

  // copy system config to a53 shared memory
  memcpy(&a53_ipc_shm.syscfg, &sys_conf, sizeof(sys_conf));
  a53_ipc_shm.pixel_ring_head = 0;
  a53_ipc_shm.pixel_ring_tail = 0;
  a53_ipc_shm.status.u = 0;

  dmb();

  // set events flag to allow core-1 to startup
  a53_ipc_shm.events[0].u = 0xF;
  a53_ipc_shm.events[1].u = 0x1F;
}

/// @brief Pre-config contexts and enable them if contexts were configured successfully
static void imx479_preconfig_contexts()
{
  if (imx4x9_config_contexts(false))
  {
    imx479_enable_contexts();
  }
}

/// @brief All config that need to be done before SPAD is enabled
static void imx4x9_post_config()
{
  imx4x9_set_ref_trigger_count(sys_conf.spad_ref_pulse_count);
  imx4x9_set_distmask(sys_conf.distmask);
  imx479_preconfig_contexts();
}

static void delayed_spad_fire_enable(void *param)
{
  bool enable_fire = *((bool *)param);

  // Enable SPAD control signals generating if SPAD is active and enable is set
  spad_trg_ctl_config(XPAR_SPAD_TRG_CTL_0_S00_AXI_BASEADDR, enable_fire,
    false, sys_conf.spad_trg_encoder_check,
    sys_conf.spad_trg_enc_dir_invert);
}

int main()
{
  Xil_ExceptionDisable();
  // Enable the cycle counter.  The function Xpm_EnableEventCounters does not do
  // so.
  mtcp(pmcntenset_el0, 0x80000000U);
  mtcp(pmcr_el0, 0x41U);
  Xil_ExceptionInit();
  init_platform();
  // when packed in FLASH bootable image, due to the power up sequencing on the
  // board is not controlled by the software, a few seconds of blindly wait is
  // required to wait for the powerup of the adaptor board.
  usleep(10000);
  Intc_Init(INTC_DEVICE_ID);
  xil_printf("Setup Application\r\n");
  application_setup();

  xil_printf("Initializing IMX4x9 Device\r\n");

  sys_conf.imx4x9_devsts_active = IMX_DEVST_NOT_CONNECTED;

  if (imx4x9_detected) {
    // load preset registers
    imx4x9_operation_mode_config();

    // resync SPAD config before setting post config registers
    imx4x9_config_resync();

    // load config that will overwrite its current values
    imx4x9_post_config();

    // load stored register init list if valid
    LoadRegisterInitData(register_init_data, NVM_REGISTER_INIT_SIZE);

    // activate SPAD after all registers are initialized
    imx4x9_set_active_state();
  }

  init_pixel_ipc_memory();

  xil_printf("Application Start\r\n");

  // Enable exception handling
  Xil_ExceptionEnable();

  ip_addr_t mc_addr = IPADDR4_INIT_BYTES(224, 168, 32, 32);
  err_t ec = igmp_joingroup(IP_ADDR_ANY, &mc_addr);
  const ip4_addr_t ptp_primary = IPADDR4_INIT_BYTES(224, 0, 1, 129);
  ec = igmp_joingroup(IP_ADDR_ANY, &ptp_primary) ?: ec;
  const ip4_addr_t ptp_pdelay = IPADDR4_INIT_BYTES(224, 0, 0, 107);
  ec = igmp_joingroup(IP_ADDR_ANY, &ptp_pdelay) ?: ec;

  if (ec != ERR_OK) {
    xil_printf("Join multicast group failed: %d\r\n", ec);
  }

  set_laser_power(true);

  usleep(1000);

  // Inter-processor memory init
  ipc_init();

  // now set auto bit if necessary
  likely_set_boot_auto();

  bool enable_fire = sys_conf.spad_sw_trigger_en == 0x01 &&
    sys_conf.imx4x9_devsts_active == 0x01;

  task_queue_register_oneshot(delayed_spad_fire_enable, (void *)&enable_fire, 1500);

  while (!jumping_to_factory) {
    evflag_main();
    process_netif_inputs();
    // peripheral_poll();
    imx4x9_process_new_config();
    process_pixel_data_dma_buffers();
    process_pixel_ipc_data_buffers();
    mst_driver_poll();
  }

  // stop the fire
  spad_trg_ctl_config(XPAR_SPAD_TRG_CTL_0_S00_AXI_BASEADDR,
                      false, false, false, false);

  // wait for 2ms
  usleep(2000);

  // turn off auto boot before jump to factory
  unset_boot_auto();

  // take down the network
  network_set_down();

  // jump to factory
  Ssbl_UpdateMultiBoot(BLDIMG_MBVALUE);

  cleanup_platform();
  return 0;
}
