#pragma once

#include "pixel_ipc_data.h"
#include "spad_format.h"

/// Initialize pixel data processing module
void pixel_processinit(void);

void dst2thresh_table_update(void);

bool processRawPixels(const struct spad_gen2_range_dma *ranging_data,
                      PixelIpcData *pxdata);