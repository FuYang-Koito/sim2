#include <evflag.h>
#include <gpio.h>
#include <intc.h>
#include <lwip/timeouts.h>
#include <peripheral.h>
#include <sleep.h>
#include <task_queue.h>
#include <utils.h>
#include <xgpiops.h>
#include <xparameters.h>
#include <xttcps.h>
#include <xttcps_hw.h>

#include "driver/imx4x9_dev.h"
#include "mipiss.h"
#include "infz.h"

static XTtcPs ttc_ps0;
XIicPs iic_cis;
XGpioPs gpio_ps;
QspiFlashDev flash_dev;
UltraLaserPowerController ultra_power_control;
struct imx4x9_device *imx4x9_spad_dev = NULL;

bool imx4x9_detected = false;

struct pl_dma_sg csi2_pxl_data_dma;

static XStatus iic_periperal_init(void)
{
  XStatus status;
  XIicPs_Config *devconf = XIicPs_LookupConfig(XPAR_XIICPS_0_DEVICE_ID);

  if (!devconf) {
    xil_printf("xiic ps device %d not found\r\n",
               XPAR_XIICPS_0_DEVICE_ID);
    return XST_DEVICE_NOT_FOUND;
  }

  // @note: it always return success
  XIicPs_CfgInitialize(&iic_cis, devconf,
                       devconf->BaseAddress);

  status = XIicPs_SelfTest(&iic_cis);

  if (status != XST_SUCCESS) {
    xil_printf("xiic ps self test fail\r\n");
    return status;
  }

  // set IIC clock rate to 400k
  status = XIicPs_SetSClk(&iic_cis, 400000);

  return status;
}

static void gpio_peripheral_init(void)
{
  XGpioPs_Config *devconf = XGpioPs_LookupConfig(XPAR_XGPIOPS_0_DEVICE_ID);

  if (!devconf) {
    xil_printf("gpio ps device %d not found\r\n",
               XPAR_XGPIOPS_0_DEVICE_ID);
    return;
  }

  XGpioPs_CfgInitialize(&gpio_ps, devconf, devconf->BaseAddr);

  // init pins to their direction and default levels
  gpio_pins_init(&gpio_ps);
}

static void ttc_tick_handler(void *arg)
{
  XTtcPs *timer = (XTtcPs *)arg;
  uint32_t event;
  event = XTtcPs_GetInterruptStatus(timer);
  evflag_post(EVFLAG_SYS_TICK);
  XTtcPs_ClearInterruptStatus(timer, event);
}

static void system_tick(void *arg)
{
  task_queue_tick();
  sys_check_timeouts();
}

static void system_tick_init(void)
{
  XTtcPs_Config *cfg;
  XStatus status;
  XInterval interval;
  uint8_t prescaler;
  cfg = XTtcPs_LookupConfig(XPAR_XTTCPS_0_DEVICE_ID);
  if (!cfg) {
    return;
  }

  Xil_Out32(cfg->BaseAddress + XTTCPS_CNT_CNTRL_OFFSET,
            XTTCPS_CNT_CNTRL_DIS_MASK);
  status = XTtcPs_CfgInitialize(&ttc_ps0, cfg, cfg->BaseAddress);
  if (status != XST_SUCCESS) {
    return;
  }

  XTtcPs_SetOptions(&ttc_ps0,
                    XTTCPS_OPTION_INTERVAL_MODE | XTTCPS_OPTION_WAVE_DISABLE);

  XTtcPs_CalcIntervalFromFreq(&ttc_ps0, SYSTEM_TICK_FREQUENCY, &interval,
                              &prescaler);

  XTtcPs_SetInterval(&ttc_ps0, interval);

  XTtcPs_SetPrescaler(&ttc_ps0, prescaler);

  Intc_ConnectISR(XPAR_XTTCPS_0_INTR, ttc_tick_handler, (void *)&ttc_ps0);

  XTtcPs_EnableInterrupts(&ttc_ps0, XTTCPS_IXR_INTERVAL_MASK);
  XTtcPs_Start(&ttc_ps0);
}

static void spi_flash_init() {
  XStatus status = QspiFlashOpen(&flash_dev, XPAR_PSU_QSPI_0_DEVICE_ID);

  if (status != XST_SUCCESS) {
    xil_printf("QSPI flash init error %d\r\n", status);
  }
}

static void imx4x9_init(void)
{
  imx4x9_spad_dev = imx4x9_deivce_probe();

  Xil_AssertVoid(imx4x9_spad_dev != NULL);

  int err = imx4x9_powerup_sequence(imx4x9_spad_dev);

  lidar_info.sys_diag.imx4x9_init_errcode = (s16)err;

  if (err != 0)
  {
    /// @note diable HV if power up sequence failed
    set_cis_vop(false);
    return;
  }

  imx4x9_detected = true;
}

static void xsysmon_init(void)
{
  XStatus status = PsSysMonInit();

  if (status != XST_SUCCESS) {
    xil_printf("PsSysMonInit() returns error %d\r\n", status);
  }
}

void peripheral_init(void)
{
  iic_periperal_init();
  gpio_peripheral_init();
  xsysmon_init();
  gpio_set(GPIO_EMIO_SPAD_SUBSYS_VOLT_EN_ID, 1);
  usleep(1000);
  system_tick_init();
  task_queue_init();
  evflag_register_handler(EVFLAG_SYS_TICK, system_tick, NULL);
  imx4x9_init();
  mipiss_init();
  spi_flash_init();
  UltraLaserPowerController_Init(&ultra_power_control);
}

void peripheral_poll(void)
{
}
