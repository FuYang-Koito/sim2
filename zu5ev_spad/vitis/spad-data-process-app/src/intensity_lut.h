
#pragma once

#include "xil_types.h"

#define A2Q_TABLE_SIZE 1024

extern u32 intenisty_a2q_table[A2Q_TABLE_SIZE];

void CalcIntensityLookupTable(u32 *table, int size, u16 max_signal, u32 max_value);

#ifndef INTERFERENCE_ALGO_LUT_H
#define INTERFERENCE_ALGO_LUT_H
#include <stdint.h>

#define SAMB_CUTOFF (32)
#define LUT_SIGNAL_LEN (19)
#define LUT_AMBIENT_LEN (17)
#define LUT_INTERFDECISION_LEN (LUT_SIGNAL_LEN * LUT_AMBIENT_LEN)
extern const uint16_t LUT_interfDecision[LUT_INTERFDECISION_LEN];

#endif /* INTERFERENCE_ALGO_LUT_H */