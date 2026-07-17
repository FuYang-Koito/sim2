#include <assert.h>
#include <intc.h>

#include "pl_dma_sg.h"

/* Timeout loop counter for reset
 */
#define RESET_TIMEOUT_COUNTER 10000

static void pl_dma_sg_data_recv_irq(void *arg)
{
  u32 irq_status;
  int timeout;
  struct pl_dma_sg *pl_dma = (struct pl_dma_sg *)arg;
  XAxiDma_BdRing *rx_bd_ring = XAxiDma_GetRxRing(&pl_dma->axi_dma);

  /* Read pending interrupts */
  irq_status = XAxiDma_BdRingGetIrq(rx_bd_ring);

  /* Acknowledge pending interrupts */
  XAxiDma_BdRingAckIrq(rx_bd_ring, irq_status);

  /*
   * If no interrupt is asserted, we do not do anything
   */
  if (!(irq_status & XAXIDMA_IRQ_ALL_MASK)) {
    return;
  }

  /*
   * If error interrupt is asserted, raise error flag, reset the
   * hardware to recover from the error, and return with no further
   * processing.
   */
  if ((irq_status & XAXIDMA_IRQ_ERROR_MASK)) {
    XAxiDma_BdRingDumpRegs(rx_bd_ring);

    /* Reset could fail and hang
     * NEED a way to handle this or do not call it??
     */
    XAxiDma_Reset(&pl_dma->axi_dma);

    timeout = RESET_TIMEOUT_COUNTER;

    while (timeout-- > 0) {
      if (XAxiDma_ResetIsDone(&pl_dma->axi_dma)) {
        break;
      }
    }

    return;
  }

  /*
   * If completion interrupt is asserted, call RX call back function
   * to handle the processed BDs and then raise the according flag.
   */
  if ((irq_status & (XAXIDMA_IRQ_DELAY_MASK | XAXIDMA_IRQ_IOC_MASK)) != 0 &&
      pl_dma->rx_bd_done_handler != NULL)
  {
    pl_dma->rx_bd_done_handler(pl_dma->rx_bd_done_handler_arg);
  }
}

XStatus csi2_dma_init(struct pl_dma_sg *pl_dma)
{
  XAxiDma_Config *cfg = XAxiDma_LookupConfig(pl_dma->dev_id);
  XStatus status;

  if (cfg == NULL) {
    return XST_NOT_ENABLED;
  }

  status = XAxiDma_CfgInitialize(&pl_dma->axi_dma, cfg);

  if (status != XST_SUCCESS) {
    return status;
  }

  status = Intc_ConnectISR(pl_dma->rx_irq_num, pl_dma_sg_data_recv_irq, pl_dma);

  return status;
}

XStatus csi2_dma_setup_rx_bd_ring(struct pl_dma_sg *pl_dma, uintptr_t bd_base,
                              size_t bd_count)
{
  XAxiDma_BdRing *rx_ring_ptr = XAxiDma_GetRxRing(&pl_dma->axi_dma);
  XStatus status;
  XAxiDma_Bd bd_template = { 0 };

  XAxiDma_BdRingIntDisable(rx_ring_ptr, XAXIDMA_IRQ_ALL_MASK);

  status = XAxiDma_BdRingCreate(rx_ring_ptr, bd_base, bd_base,
                                XAXIDMA_BD_MINIMUM_ALIGNMENT, bd_count);

  if (status != XST_SUCCESS) {
    return status;
  }

  status = XAxiDma_BdRingClone(rx_ring_ptr, &bd_template);

  if (status != XST_SUCCESS) {
    return status;
  }

  XAxiDma_BdRingIntEnable(rx_ring_ptr, XAXIDMA_IRQ_ALL_MASK);

  pl_dma->rx_bd_space = bd_base;
  pl_dma->rx_bd_count = bd_count;

  return XST_SUCCESS;
}