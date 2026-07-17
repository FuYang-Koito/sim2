#pragma once

#include <stdint.h>
#include <spad_format.h>

/// IMX459 192 pixels / ssync in 24 long packet lines (8 / line)
/// IMX479 520 pixels / ssync in 10 long packet lines (52 / line)
#if 1
# define PIXEL_SG_DMA_BATCH_SIZE   (1 + (GEN2_PIXEL_PER_SCAN/GEN2_PIXEL_PER_LINE))
# define SPAD_PIXEL_PER_SCAN_LINE  (GEN2_PIXEL_PER_SCAN)
#else
# define PIXEL_SG_DMA_BATCH_SIZE   (24)
# define SPAD_PIXEL_PER_SCAN_LINE  (192)
#endif

extern uint32_t dma_bd_errors;
extern uint32_t dma_no_free_bd_errors;

int spad_proc_init(void);
void process_pixel_data_dma_buffers(void);
void process_pixel_ipc_data_buffers(void);

void imx4x9_register_access_enable(void);
void imx4x9_register_access_disable(void);

uint32_t csi2_dma_buffer_use_count(void);
uint32_t csi2_dma_free_bd_count(void);
