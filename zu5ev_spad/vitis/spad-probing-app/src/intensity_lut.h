
#pragma once

#include "xil_types.h"

#define A2Q_TABLE_SIZE 1024

extern u32 intenisty_a2q_table[A2Q_TABLE_SIZE];

void CalcIntensityLookupTable(u32 *table, int size, u16 max_signal, u32 max_value);