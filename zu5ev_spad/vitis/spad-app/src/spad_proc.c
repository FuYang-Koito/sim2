#include <assert.h>
#include <driver/sony_imx459_reg.h>
#include <evflag.h>
#include <lwip/netif.h>
#include <lwip/pbuf.h>
#include <lwip/prot/ethernet.h>
#include <lwip/prot/ip4.h>
#include <lwip/prot/udp.h>
#include <network.h>
#include <peripheral.h>
#include <sleep.h>
#include <spad_format.h>
#include <stdatomic.h>
#include <stdv.h>
#include <system_config.h>
#include <utils.h>
#include <xil_cache.h>
#include <xil_mmu.h>
#include <xil_printf.h>
#include <xparameters.h>
#include <xpseudo_asm.h>
#include <xtime_l.h>

#include "app/stdv_packet_combine.h"
#include "driver/sony_imx459.h"
#include "spad_proc.h"
#include "inter_processor.h"
#include "pixel_ipc_data.h"

#define MIPI_AMBIENT_SIGNATURE    (0x32495343) // "CSI2"
#define MIPI_RANGING_SIGNATURE    (0x44415053) // "SPAD"
#define MIPI_HISTOGRAM_SIGNATURE  (0x53434441) // "ADCS"

#define IS_DMA_MEMORY_BUF_COHERENT  0

#define MIPI_LINE_BUFFER_SIZE (8 * 1024 - 64)
#define PL_DMA_CHNL_COUNT     (2)
#define PL_DMA_BD_RING_COUNT  (32768)

#define AMBIENT_DATA_BUFFER_RING_INDEX (0)
#define PIXEL_DATA_BUFFER_RING_INDEX   (1)

#if defined(__aarch64__)
# define MEMORY_SECTION_SIZE  0x200000
#else
# define MEMORY_SECTION_SIZE  0x100000
#endif

uint32_t dma_bd_errors = 0;
uint32_t dma_no_free_bd_errors = 0;

struct csi2_dma_data_buffer {
  struct eth_hdr eth_hdr;
  struct ip_hdr ip_hdr;
  struct udp_hdr udp_hdr;

  // application packet
  // - needs to make sure PC application received the correct packet
  // - however, a 32-bit number here is not naturally aligned. Thus needs to
  // divide it to 2 16-bit number
  uint16_t signature_l;
  uint16_t signature_h;
  uint16_t frame_id_l;
  uint16_t frame_id_h;

  uint8_t padding[14];

  uint8_t dma_rx_buffer[MIPI_LINE_BUFFER_SIZE];
} __attribute__((aligned(MEM_ALIGNMENT * 2)));

static_assert(sizeof(struct csi2_dma_data_buffer) == 8 * 1024,
              "DMA buffer should be 8KB");

static_assert(offsetof(struct csi2_dma_data_buffer, signature_l) ==
              (sizeof(struct eth_hdr) + sizeof(struct ip_hdr) + sizeof(struct udp_hdr)),
              "SPAD Proc buffer no hidden padding");

static_assert(offsetof(struct csi2_dma_data_buffer, dma_rx_buffer) %
              MEM_ALIGNMENT == 0,
              "SPAD Proc buffer DMA part aligned with DMA requirement");

/// @brief DMA ring buffers
static struct csi2_dma_data_buffer mc_dma_buffer_ring[PL_DMA_BD_RING_COUNT]
__attribute__((aligned(MEMORY_SECTION_SIZE))) = { 0 };

/// @brief DMA BD descriptor memory space
static uint8_t pixel_bd_space[MEMORY_SECTION_SIZE]
__attribute__((aligned(MEMORY_SECTION_SIZE)));

static_assert(sizeof(mc_dma_buffer_ring) % MEMORY_SECTION_SIZE == 0,
              "Size of DMA buffers should be multiple of 1MB");

static_assert(PL_DMA_BD_RING_COUNT *align_up(sizeof(XAxiDma_Bd), XAXIDMA_BD_MINIMUM_ALIGNMENT)
              <= sizeof(pixel_bd_space), "Pixel BD space too small");

// -- Pixel data
struct csi2_rx_dma_buffer_ring {
  size_t reader;
  size_t writer;
  size_t last_bd;
  size_t buffer_sizes[PL_DMA_BD_RING_COUNT];
};

static struct csi2_rx_dma_buffer_ring dma_buffer_rx_ring = { 0 };

static void csi2_dma_setup_new_transfer(int batch_size)
{
  XStatus status;
  XAxiDma_BdRing *rx_bd_ring = XAxiDma_GetRxRing(&csi2_pxl_data_dma.axi_dma);
  XAxiDma_Bd *bd_set, *bd;
  uintptr_t bufa;
  int q;

  status = XAxiDma_BdRingAlloc(rx_bd_ring, batch_size, &bd_set);

  if (status != XST_SUCCESS) {
    xil_printf("Failed to submit PIXEL data sg batch\r\n");
    dma_no_free_bd_errors++;
    return;
  }

  bd = bd_set;

  for (int i = 0; i < batch_size; ++i) {
    q = (dma_buffer_rx_ring.last_bd + i) % PL_DMA_BD_RING_COUNT;

    bufa = (uintptr_t)mc_dma_buffer_ring[q].dma_rx_buffer;

    XAxiDma_BdSetBufAddr(bd, bufa);

    XAxiDma_BdSetLength(bd, MIPI_LINE_BUFFER_SIZE, rx_bd_ring->MaxTransferLen);

    XAxiDma_BdSetCtrl(bd, 0);

    XAxiDma_BdSetId(bd, bufa);

    bd = (XAxiDma_Bd *)XAxiDma_BdRingNext(rx_bd_ring, bd);
  }

  dma_buffer_rx_ring.last_bd = (dma_buffer_rx_ring.last_bd + batch_size) % PL_DMA_BD_RING_COUNT;

  status = XAxiDma_BdRingToHw(rx_bd_ring, batch_size, bd_set);

  if (status != XST_SUCCESS) {
    xil_printf("csi2_dma_setup_new_transfer/XAxiDma_BdRingToHw(..) returns error %d\r\n",
               status);
  }
}

/// @brief Enqueue a batch of pixel DMA buffers to the IPC pixel ring for slave core processing
/// @param p start index in the DMA buffer ring
/// @param count number of DMA buffers to process
/// @return number of buffers enqueued, or negative value on error
int slave_pixel_ring_batch_enq(size_t p, int count) {
  int n;
  struct csi2_dma_data_buffer *buf;
  const struct spad_gen2_range_dma *ranging_data;
  size_t q, msize;
  u32 ring_tail;

  if (sys_conf.spad_device_mode == SONY_IMX459_OUT_DATA_MODE_HISTOGRAM_MODE ||
      sys_conf.pixel_format != PIXEL_FORMAT_STDV) {
    return -1;
  }

  // Process probing data line
  // ssync_type - 0: probing, 1: main
  if (sys_conf.single_laser_col_enable != 0) {
      // || sys_conf.probing_ffwd_enabled == 0) {
    return -2;
  }

  ring_tail = a53_ipc_shm.pixel_ring_tail;

  // u32 px_data_writepos = pixel_ranging_data_ring.write_index;

  for (int i = 0; i < count; i++) {
    q = (p + i) % PL_DMA_BD_RING_COUNT;
    msize = dma_buffer_rx_ring.buffer_sizes[q];

    if (msize < SPADGen2RangingDMASize)
      continue;

    buf = (struct csi2_dma_data_buffer *)&mc_dma_buffer_ring[q];

    Xil_DCacheInvalidateLine((uintptr_t)buf->dma_rx_buffer);

    ranging_data = (const struct spad_gen2_range_dma *)buf->dma_rx_buffer;

    /// @note assume all the lines in this batch is of same ssync_type
    if (ranging_data->mixed.ssync_type != 0) {
      // pixel_ranging_data_ring.data[px_data_writepos] = (void *)buf->dma_rx_buffer;
      // px_data_writepos = (px_data_writepos + 1) % PIXEL_RANGING_DATA_RING_DEPTH;
    } else {
      a53_ipc_shm.pixel_ring[ring_tail] = (void *)buf->dma_rx_buffer;
      ring_tail = (ring_tail + 1) % PIXEL_RING_SIZE;
    }

    n++;
  }

  // pixel_ranging_data_ring.write_index = px_data_writepos;
  a53_ipc_shm.pixel_ring_tail = ring_tail;

  return n;
}

/// @brief Interrupt hanlder for received CSI2 data DMA transfer
/// @param arg Always NULL
static void csi2_data_dma_done_handler(void *arg)
{
  XAxiDma_BdRing *rx_bd_ring = XAxiDma_GetRxRing(&csi2_pxl_data_dma.axi_dma);
  XAxiDma_Bd *bd_set, *bd;
  int q;
  u32 errmask;

  int n = XAxiDma_BdRingFromHw(rx_bd_ring, XAXIDMA_ALL_BDS, &bd_set);

  // assert(n == PIXEL_SG_DMA_BATCH_SIZE);

  bd = bd_set;

  for (int i = 0; i < n; ++i) {
    q = (dma_buffer_rx_ring.writer + i) % PL_DMA_BD_RING_COUNT;

    errmask = XAxiDma_BdGetSts(bd);

    if ((errmask & XAXIDMA_BD_STS_ALL_ERR_MASK) ||
        (!(errmask & XAXIDMA_BD_STS_COMPLETE_MASK))) {
      dma_bd_errors++;

      // Set size to 0 to indicate error
      dma_buffer_rx_ring.buffer_sizes[q] = 0;
    } else {
      // Set actual transferred data size
      dma_buffer_rx_ring.buffer_sizes[q] =
        XAxiDma_BdGetActualLength(bd, XAXIDMA_MCHAN_MAX_TRANSFER_LEN);

      // Hook to push data to slave core early
      // process_csi2_data_hook(&mc_dma_buffer_ring[q], dma_buffer_rx_ring.buffer_sizes[q]);
    }

    bd = (XAxiDma_Bd *)XAxiDma_BdRingNext(rx_bd_ring, bd);
  }

  slave_pixel_ring_batch_enq(dma_buffer_rx_ring.writer, n);

  dma_buffer_rx_ring.writer += n;

  XAxiDma_BdRingFree(rx_bd_ring, n, bd_set);

  csi2_dma_setup_new_transfer(n);

  // XAxiDma_BdRingStart(rx_bd_ring);
}

const size_t DMA_PER_SSYNC = (SONY_IMX479_PIXEL_PER_SCAN /
                              SONY_IMX479_RANGING_MODE_PIXEL_PER_MIPI_LINE);

const static int IPC_BUF_PROC_LIMIT = DMA_PER_SSYNC * 40;

void process_pixel_data_dma_buffers(void)
{
  u32 px_data_writepos = pixel_ranging_data_ring.write_index;
  u32 next_px_data_writepos;
  u32 px_last = pixel_ranging_data_ring.read_index;

  size_t last = atomic_load_explicit(&dma_buffer_rx_ring.writer,
                                     memory_order_relaxed);

  int nbuf = 0;

  next_px_data_writepos = (px_data_writepos + 1) % PIXEL_RANGING_DATA_RING_DEPTH;

  while (last != dma_buffer_rx_ring.reader &&
         next_px_data_writepos != px_last
         && nbuf++ < IPC_BUF_PROC_LIMIT) {
    size_t buffer_index = dma_buffer_rx_ring.reader % PL_DMA_BD_RING_COUNT;
    size_t len = dma_buffer_rx_ring.buffer_sizes[buffer_index];

    if (len < SPADGen2RangingDMASize) {
      dma_buffer_rx_ring.reader++;
      continue;
    }

    struct csi2_dma_data_buffer *pkt =
      &mc_dma_buffer_ring[buffer_index];

    Xil_DCacheInvalidateLine((uintptr_t)pkt->dma_rx_buffer);

    const struct spad_gen2_range_dma *ranging_data =
      (const struct spad_gen2_range_dma *)pkt->dma_rx_buffer;

    if (ranging_data->mixed.ssync_type != 0) {
      pixel_ranging_data_ring.data[px_data_writepos] = (void *)ranging_data;
      px_data_writepos = next_px_data_writepos;
      next_px_data_writepos = (px_data_writepos + 1) % PIXEL_RANGING_DATA_RING_DEPTH;
      nbuf++;

      if (!(nbuf & 0x3)) {
        pixel_ranging_data_ring.write_index = px_data_writepos;
      }
    }

    dma_buffer_rx_ring.reader++;
  }

  pixel_ranging_data_ring.write_index = px_data_writepos;
}

void process_pixel_ipc_data_buffers(void)
{
  size_t readpos = a53_ipc_shm.px_ranging_readpos;
  size_t last = a53_ipc_shm.px_ranging_writpos;
  int nbuf = 0;

  while (readpos != last &&
         nbuf < 6) {

    process_pixel_ranging_data((const void *)&pixel_ipc_ring.data[readpos]);

    readpos = (readpos + 1) % PIXEL_IPC_DATA_RING_DEPTH;
    nbuf++;
  }

  a53_ipc_shm.px_ranging_readpos = readpos;
}

const static int CSI2_SG_DMA_INIT_BATCH_SIZE =
  (PL_DMA_BD_RING_COUNT / 2 / PIXEL_SG_DMA_BATCH_SIZE) * PIXEL_SG_DMA_BATCH_SIZE;
// const static int CSI2_SG_DMA_INIT_BATCH_SIZE = PIXEL_SG_DMA_BATCH_SIZE * 3;

// Initialization
int spad_proc_init(void)
{
#if IS_DMA_MEMORY_BUF_COHERENT
  uintptr_t maddr = (uintptr_t)mc_dma_buffer_ring;

  for (size_t msize = 0;
       msize < sizeof(mc_dma_buffer_ring);
       msize += MEMORY_SECTION_SIZE, maddr += MEMORY_SECTION_SIZE)
  {
    Xil_SetTlbAttributes(maddr, NORM_NONCACHE | INNER_SHAREABLE);
  }
#endif


  for (int i = 0; i < PL_DMA_BD_RING_COUNT; ++i) {
    mc_dma_buffer_ring[i].eth_hdr = packet_eth_hdr;
    mc_dma_buffer_ring[i].ip_hdr = packet_ip_hdr;
    mc_dma_buffer_ring[i].udp_hdr = packet_udp_hdr;
    IPH_ID_SET(&mc_dma_buffer_ring[i].ip_hdr,
               lwip_htons((u16_t)(i + 1)));

#if !IS_DMA_MEMORY_BUF_COHERENT
    Xil_DCacheFlushRange((uintptr_t)&mc_dma_buffer_ring[i],
                         sizeof(struct csi2_dma_data_buffer));
#endif

  }

  // Scatter-Gather DMA setup
  csi2_pxl_data_dma.dev_id = XPAR_AXI_DMA_1_DEVICE_ID;
  csi2_pxl_data_dma.rx_irq_num = XPAR_FABRIC_AXI_DMA_1_S2MM_INTROUT_INTR;
  csi2_pxl_data_dma.rx_bd_done_handler = csi2_data_dma_done_handler;

  csi2_dma_init(&csi2_pxl_data_dma);

  Xil_SetTlbAttributes((uintptr_t)pixel_bd_space, NORM_NONCACHE | INNER_SHAREABLE);

  csi2_dma_setup_rx_bd_ring(&csi2_pxl_data_dma, (uintptr_t)pixel_bd_space,
                            PL_DMA_BD_RING_COUNT);

  // enqueue half of buffers into BD ring to start with
  csi2_dma_setup_new_transfer(CSI2_SG_DMA_INIT_BATCH_SIZE);

  XAxiDma_BdRing *rx_bd_ring = XAxiDma_GetRxRing(&csi2_pxl_data_dma.axi_dma);

  XStatus status =
    XAxiDma_BdRingSetCoalesce(rx_bd_ring, PIXEL_SG_DMA_BATCH_SIZE, 0);

  if (status != XST_SUCCESS) {
    xil_printf("XAxiDma_BdRingSetCoalesce(..) returns error %d\r\n", status);
    return -1;
  }

  status = XAxiDma_BdRingStart(rx_bd_ring);

  if (status != XST_SUCCESS) {
    xil_printf("XAxiDma_BdRingStart(..) returns error %d\r\n", status);
    return -2;
  }

  return 0;
}

void imx4x9_register_access_enable(void)
{
  spad_trg_ctl_config(XPAR_SPAD_TRG_CTL_0_S00_AXI_BASEADDR, false, true,
                      sys_conf.spad_trg_encoder_check,
                      sys_conf.spad_trg_enc_dir_invert);
}

void imx4x9_register_access_disable(void)
{
  spad_trg_ctl_config(XPAR_SPAD_TRG_CTL_0_S00_AXI_BASEADDR,
                      sys_conf.spad_sw_trigger_en == 0x01 &&
                      sys_conf.imx4x9_devsts_active == 0x01,
                      false, sys_conf.spad_trg_encoder_check,
                      sys_conf.spad_trg_enc_dir_invert);
}

uint32_t csi2_dma_buffer_use_count(void) {
  size_t writepos = dma_buffer_rx_ring.writer;
  size_t readpos = dma_buffer_rx_ring.reader;
  return (uint32_t)((PL_DMA_BD_RING_COUNT + writepos - readpos) % PL_DMA_BD_RING_COUNT);
}

uint32_t csi2_dma_free_bd_count(void) {
  size_t last_bd_pos = dma_buffer_rx_ring.last_bd;
  size_t readpos = dma_buffer_rx_ring.reader;
  return (uint32_t)((PL_DMA_BD_RING_COUNT + readpos - last_bd_pos - 1) % PL_DMA_BD_RING_COUNT);
}
