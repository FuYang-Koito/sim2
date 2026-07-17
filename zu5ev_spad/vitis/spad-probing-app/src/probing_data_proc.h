

#pragma once

#include "spad_format.h"

/// @brief Process probing MIPI data from SPAD
/// @param ranging_data pointer to ranging data
/// @return 0 if no error, otherwise it is an error code
int process_probing_data(const struct spad_gen2_range_dma *ranging_data);
