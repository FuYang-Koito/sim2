#pragma once

#include <spad_format.h>
#include <stdint.h>
#include "xil_types.h"

#define SONY_IMX479_HISTOGRAM_MODE  (0)
#define SONY_IMX479_TRG_I_PER_SSYNC (16)
#define SONY_IMX479_SLOT_PER_FSYNC  (64)

#define SONY_IMX479_ACTIVE_REGION_COUNT (13)

#define SONY_IMX479_PIXEL_PER_SCAN                   (GEN2_PIXEL_PER_SCAN)
#define SONY_IMX479_RANGING_MODE_PIXEL_PER_MIPI_LINE (GEN2_PIXEL_PER_LINE)
#define SONY_IMX479_PIXEL_PER_LINE                   SONY_IMX479_RANGING_MODE_PIXEL_PER_MIPI_LINE
#define SONY_IMX479_LINES_PER_SCAN                   (SONY_IMX479_PIXEL_PER_SCAN/SONY_IMX479_PIXEL_PER_LINE)
#define SONY_IMX479_RANGING_MODE_ECHO_PER_PIXEL      (ECHO_PER_PIXEL)

#define SONY_IMX479_IIC_ADDRESS (0x1A)

#define SONY_IMX479_FIRE_CTRL_CLOCK_PERIOD_NS (10)

void imx479_operation_mode_config(void);
void imx479_config_resync(void);

u8 imx479_get_devsts(void);

void imx479_digital_test(void);
void imx479_analog_test(void);

int imx479_set_standby_state(void);
int imx479_set_active_state(void);

void imx479_config_contexts(bool mdir);

/// @brief Enbale SPAD context switching feature
void imx479_enable_contexts(void);

/// @brief Disable context switching and set the single context to the correct laser column
/// @param laser_col laser column index (only valid indices is 0 and 1)
void imx479_disable_contexts(int laser_col);

void imx479_set_mipi_test_mode(u8 mode);

void imx479_set_ref_trigger_count(u8 num);

void imx479_set_hard_distmask(u16 msk);