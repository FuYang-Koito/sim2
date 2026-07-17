#pragma once

#include <xiicps.h>
#include <xgpiops.h>
#include <xspips.h>

#include "driver/pl_dma_sg.h"
#include "driver/qspi_flash.h"
#include "driver/ultra_power_ctrl.h"
#include "driver/ps_sysmon.h"

#define SYSTEM_TICK_FREQUENCY (50)

extern XIicPs iic_cis;
extern QspiFlashDev flash_dev;
extern UltraLaserPowerController ultra_power_control;

extern struct pl_dma_sg csi2_pxl_data_dma;

extern bool imx4x9_detected;

void peripheral_init(void);
void peripheral_poll(void);
