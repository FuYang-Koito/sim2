#pragma once

#include <stdv.h>

#define STDV_RAW_BUFFER_COUNT (2048)

void stdv_combine_init(void);

void process_pixel_ranging_data(const void *data);
