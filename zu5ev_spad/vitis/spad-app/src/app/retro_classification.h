#pragma once

#include "xil_types.h"
#include "spad_format.h"
#include "system_config.h"

/// @brief Calculate max power levels given a full line of pixel data
/// @param pixels array of pixels
/// @param pixel_count number of pixels in array
/// @param laser_max_powers output max power levels for each laser channel
void calculate_max_power_levels(const struct spad_gen2_range_pixel *pixels, int pixel_count, u8 *laser_max_powers);

/// @brief Function check and sanitize max power distance LUTs to make sure they are all sorted
/// @return 0 if no invalid value, otherwise error code
int sanitize_mp_dst_tables(void);
