
#pragma once

#include <stdbool.h>
#include "xsysmonpsu.h"

/// @brief Initialize the PS system monitor instance
/// @return XST_SUCCESS or XST_xxx if fails 
XStatus PsSysMonInit(void);

/// @brief Read out onchip temperatures from PS system monitor
/// @param t pointer to current temperature to write to
/// @param max_t pointer to max temperature to write to
/// @param min_t pointer to min temperature to write to
void PsSysMonReadOnchipTempsKelvin(float *t, float *max_t, float *min_t);

/// @brief Check the EOS Intr status
/// @return end of sequence status is set or not 
bool PsSysMonEosIsSet(void);