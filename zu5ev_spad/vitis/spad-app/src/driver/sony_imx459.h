#pragma once

#include <spad_format.h>
#include <spad_trg_ctl.h>
#include <stdint.h>
#include <xil_printf.h>
#include <sleep.h>

#define SONY_IMX459_HISTOGRAM_MODE  (0)
#define SONY_IMX459_TRG_I_PER_SSYNC (16)
#define SONY_IMX459_SLOT_PER_FSYNC  (64)

#define SONY_IMX459_PIXEL_PER_SCAN                   (192)
#define SONY_IMX459_RANGING_MODE_PIXEL_PER_MIPI_LINE (PIXEL_PER_LINE)
#define SONY_IMX459_RANGING_MODE_ECHO_PER_PIXEL      (ECHO_PER_PIXEL)

#define SONY_IMX459_IIC_ADDRESS (0x1A)

#define SONY_IMX459_FIRE_CTRL_CLOCK_PERIOD_NS (10)

void imx459_operation_mode_config(void);
void imx459_config_resync(void);

u8 imx459_get_devsts(void);

void imx459_digital_test(void);
void imx459_analog_test(void);

int imx459_set_standby_state(void);
int imx459_set_active_state(void);
void imx459_set_mipi_test_mode(uint8_t mode);

/// @brief Configure the # of reference pulses for SPAD
/// @param num number of pulses
void imx459_set_ref_trigger_count(u8 num);
