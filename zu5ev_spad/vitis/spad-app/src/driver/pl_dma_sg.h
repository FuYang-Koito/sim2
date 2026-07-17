#pragma once

#include <xaxidma.h>
#include <xparameters.h>

struct pl_dma_sg {
  XAxiDma axi_dma;

  uint32_t dev_id;
  uint16_t tx_irq_num;
  uint16_t rx_irq_num;

  uintptr_t rx_bd_space;
  size_t rx_bd_count;

  void (*rx_bd_done_handler)(void *);
  void *rx_bd_done_handler_arg;

  uintptr_t tx_bd_space;
  size_t tx_bd_count;
};

/// @brief Initialize scatter-gather DMA instance
/// @param pl_dma pointer to scatter-gather DMA instance
/// @return XST_SUCCESS | XST_FAILURE
XStatus csi2_dma_init(struct pl_dma_sg *pl_dma);

/// @brief Set up BD ring for given scatter-gather DMA instance
/// @param pl_dma pointer to DMA instance
/// @param bd_base base address of bd memory space
/// @param bd_count number of bd items in given memory space
/// @return XST_SUCCESS | XST_FAILURE
XStatus csi2_dma_setup_rx_bd_ring(struct pl_dma_sg *pl_dma, uintptr_t bd_base,
                              size_t bd_count);