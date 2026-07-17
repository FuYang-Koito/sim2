#include <app/ethernet_command.h>
#include <assert.h>
#include <lwip/init.h>
#include <lwip/pbuf.h>
#include <lwip/udp.h>
#include <lwip/ip.h>
#include <lwip/prot/ethernet.h>
#include <netif/xadapter.h>
#include <network.h>
#include <stdatomic.h>
#include <string.h>
#include <system_config.h>
#include <xil_printf.h>
#include <xparameters.h>

#include "evflag.h"
#include "lwip/prot/ethernet.h"
#include "lwipopts.h"
#include "utils.h"
#include "xemacps_hw.h"
#include "xil_exception.h"

#define RAW_PBUF_COUNT (8192)

struct eth_hdr packet_eth_hdr = {
    .dest.addr = {0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF},
    .src.addr = {0x18, 0x12, 0x12, 0x00, 0x00, 0x01},
    .type = PP_HTONS(ETHTYPE_IP),
};

struct ip_hdr packet_ip_hdr = {
    .dest.addr = PP_HTONL(LWIP_MAKEU32(255, 255, 255, 255)),
    .src.addr = PP_HTONL(LWIP_MAKEU32(192, 168, 32, 32)),
    ._proto = 17,
    ._v_hl = 0x45,
    ._ttl = 255,
};

struct udp_hdr packet_udp_hdr = {
    .dest = PP_HTONS(8808),
    .src = PP_HTONS(443),
};

// Table 1-109.
static const size_t TSU_TIMER_MSB_SEC_OFFSET = 0x1c0;
// Table 1-271.
static const size_t TX_BD_CONTROL_OFFSET = 0x4cc;

static struct netif netif;
static struct udp_pcb *data_udp_pcb;
static struct udp_pcb *eth_cmd_udp_pcb;

static struct pbuf eth_pbuf_rings[RAW_PBUF_COUNT] = { 0 };
static size_t eth_pbuf_index = 0;

// Timestamps for packets that are sent.  The counters contain the number of
// entries read and written mod the array size.  The process that reads updates
// the counter after reading the content.  The counters being equal means that
// the buffer is empty.  The buffer is never full.  The process that writes
// drops the data if the buffer only has space for 1 entry.  This prevents the 2
// processes accessing the data together.
static struct transmitted_packet_info transmitted_metadata[16];
static atomic_size_t transmitted_metadata_read, transmitted_metadata_write;

uint32_t raw_pbuf_nomem_errors = 0;
uint16_t lwip_pkt_tx_errors = 0;

/// The second part of the current time.
static uint64_t tsu_time_sec() {
  uint32_t high_before =
      XEmacPs_ReadReg(XPAR_XEMACPS_0_BASEADDR, TSU_TIMER_MSB_SEC_OFFSET);
  uint32_t low =
      XEmacPs_ReadReg(XPAR_XEMACPS_0_BASEADDR, XEMACPS_1588_SEC_OFFSET);
  uint32_t high_after =
      XEmacPs_ReadReg(XPAR_XEMACPS_0_BASEADDR, TSU_TIMER_MSB_SEC_OFFSET);
  // See the comment in the timeMonotonicRaw function.
  return (uint64_t)(low >= 0x80000000u ? high_before : high_after) << 32 | low;
}

/// @brief Expand the 32 bit timestamp in the DMA descriptor written by the
/// hardware, assuming less than 4 seconds has past since the packet was
/// received.
static struct time_point_t network_expand_timestamp(uint32_t timestamp_hw) {
  uint64_t upper_s = tsu_time_sec();
  return (struct time_point_t){
      .s = upper_s - (0x3u & (upper_s - (timestamp_hw >> 30))),
      .ns = 0x3fffffffu & timestamp_hw};
}

/// When the interrupt handler exits, this function calls the callbacks.
static void call_callbacks(void*) {
  size_t i = transmitted_metadata_read;
  assert(i < ARRAY_SIZE(transmitted_metadata));
  for (; i != transmitted_metadata_write;) {
    auto packet = transmitted_metadata[i];
    i = (i + 1U) % ARRAY_SIZE(transmitted_metadata);
    transmitted_metadata_read = i;
    assert(packet.call_back);
    packet.call_back(packet.identity,
                     network_expand_timestamp(packet.timestamp));
  }
}

int setup_netif_and_connections(void)
{
  transmitted_metadata_read = 0;
  transmitted_metadata_write = 0;
  ip_addr_t ip = { .addr = sys_conf.src_ip };
  ip_addr_t mask = IPADDR4_INIT_BYTES(255, 255, 0, 0);
  ip_addr_t gw = IPADDR4_INIT_BYTES(0, 0, 0, 0);

  lwip_init();

  if (!xemac_add(&netif, &ip, &mask, &gw, sys_conf.src_mac,
                 XPAR_XEMACPS_0_BASEADDR)) {
    return -1;
  }
  // Configure the clock.  The unit for the increment is 2**-24 ns.
  const uint32_t increment_per_cycle =
      ((UINT64_C(1000000000) << 24) +
       XPAR_XEMACPS_0_ENET_TSU_CLK_FREQ_HZ / 2u) /
      XPAR_XEMACPS_0_ENET_TSU_CLK_FREQ_HZ;
  // tsu_timer_incr_sub_nsec
  XEmacPs_WriteReg(
      XPAR_XEMACPS_0_BASEADDR, 0x1bcu,
      increment_per_cycle << 24 | (0xffff00u & increment_per_cycle) >> 8);
  XEmacPs_WriteReg(XPAR_XEMACPS_0_BASEADDR, XEMACPS_1588_INC_OFFSET,
                   0x101u * (increment_per_cycle >> 24));
  XEmacPs_WriteReg(XPAR_XEMACPS_0_BASEADDR, XEMACPS_1588_NANOSEC_OFFSET, 0u);
  XEmacPs_WriteReg(XPAR_XEMACPS_0_BASEADDR, XEMACPS_1588_SEC_OFFSET, 0u);
  XEmacPs_WriteReg(XPAR_XEMACPS_0_BASEADDR, TSU_TIMER_MSB_SEC_OFFSET, 0U);
  // Enable the timestamp for PTP frames.
  XEmacPs_WriteReg(XPAR_XEMACPS_0_BASEADDR, TX_BD_CONTROL_OFFSET, 0x20U);
  XEmacPs_WriteReg(
      XPAR_XEMACPS_0_BASEADDR, XEMACPS_DMACR_OFFSET,
      XEMACPS_DMACR_TXEXTEND_MASK | XEMACPS_DMACR_RXEXTEND_MASK |
          XEmacPs_ReadReg(XPAR_XEMACPS_0_BASEADDR, XEMACPS_DMACR_OFFSET));
  // Receive the PTP frames.
  XEmacPs_WriteReg(XPAR_XEMACPS_0_BASEADDR, XEMACPS_LADDR1L_OFFSET + 0x8U,
                   0x00c28001U);
  XEmacPs_WriteReg(XPAR_XEMACPS_0_BASEADDR, XEMACPS_LADDR1H_OFFSET + 0x8U,
                   0x0e00U);
  XEmacPs_WriteReg(XPAR_XEMACPS_0_BASEADDR, XEMACPS_LADDR1L_OFFSET + 0x10U,
                   0x00191b01U);
  XEmacPs_WriteReg(XPAR_XEMACPS_0_BASEADDR, XEMACPS_LADDR1H_OFFSET + 0x10U,
                   0x0000U);

  netif_set_default(&netif);
  netif_set_up(&netif);

  // update address for point data packet pbufs
  memcpy(packet_eth_hdr.src.addr, sys_conf.src_mac, sizeof(sys_conf.src_mac));
  memcpy(packet_eth_hdr.dest.addr, sys_conf.dest_mac, sizeof(sys_conf.dest_mac));
  packet_ip_hdr.src.addr = sys_conf.src_ip;
  packet_ip_hdr.dest.addr = sys_conf.point_dest_ip;
  packet_udp_hdr.src = htons(sys_conf.point_src_port);
  packet_udp_hdr.dest = htons(sys_conf.point_dest_port);

  // create UDP pcb and register ethernet command server
  if ((data_udp_pcb = udp_socket(443, nullptr)) == nullptr) return -1;
  if ((eth_cmd_udp_pcb = udp_socket(8809, eth_command_udp_handler)) == nullptr)
    return -1;

  // We choose random numbers as the last 2 bytes of the clock identity.
  ptpInit((struct ptp_config){
      .clock_identity = {netif.hwaddr[0], netif.hwaddr[1], netif.hwaddr[2],
                         netif.hwaddr[3], netif.hwaddr[4], netif.hwaddr[5],
                         0xbcU, 0x08U}});

  evflag_register_handler(EVFLAG_NETWORK, call_callbacks, nullptr);

  return 0;
}

struct incoming_packet_info incoming_pbuf_extract(const struct pbuf* packet) {
  return (struct incoming_packet_info){
      .timestamp =
          network_expand_timestamp(packet->custom_data.receive_timestamp),
      .data = packet->payload,
      .size = packet->len};
}

void process_netif_inputs(void)
{
  xemacif_input(&netif);
}

int lwip_hook_unknown_eth_protocol(struct pbuf* buf,
                                   struct netif const* /*unused*/) {
  if (buf->len >= SIZEOF_ETH_HDR &&
      ntohs(((const struct eth_hdr*)buf->payload)->type) == 0x88f7U) {
    ptp_l2_receive(
        buf->payload + SIZEOF_ETH_HDR, buf->len - SIZEOF_ETH_HDR,
        network_expand_timestamp(buf->custom_data.receive_timestamp));
  }
  pbuf_free(buf);
  // This function needs to return OK since it always frees the buf.
  return ERR_OK;
}

int udp_transmit_data(const void* data, size_t size) {
  if (!netif_is_link_up(&netif) || !data_udp_pcb) {
    return -1;
  }
  return udp_transmit_data_full(
      data_udp_pcb, data, size,
      ntohl(sys_conf.point_dest_ip ?: IPADDR_BROADCAST),
      sys_conf.point_dest_port ?: 8808U, nullptr, 0);
}

struct time_point_t timeMonotonicRaw() {
  // There is no particular reason for the order in which the high and low parts
  // of the seconds are read.
  uint32_t sec_high_before =
      XEmacPs_ReadReg(XPAR_XEMACPS_0_BASEADDR, TSU_TIMER_MSB_SEC_OFFSET);
  uint32_t sec_low_before =
      XEmacPs_ReadReg(XPAR_XEMACPS_0_BASEADDR, XEMACPS_1588_SEC_OFFSET);
  uint32_t nsec =
      XEmacPs_ReadReg(XPAR_XEMACPS_0_BASEADDR, XEMACPS_1588_NANOSEC_OFFSET);
  uint32_t sec_low_after =
      XEmacPs_ReadReg(XPAR_XEMACPS_0_BASEADDR, XEMACPS_1588_SEC_OFFSET);
  uint32_t sec_high_after =
      XEmacPs_ReadReg(XPAR_XEMACPS_0_BASEADDR, TSU_TIMER_MSB_SEC_OFFSET);
  // The hardware does not latch the timer registers when the software reads
  // them.  It is possible for the nanoseconds counter to overflow between
  // reading the nanoseconds part and reading the seconds part.  We do not know
  // how long it takes to read these registers, but we can safely assume it
  // takes less than 500 ms.  Therefore we read the seconds before and after
  // reading the nanoseconds.  If the nanoseconds reading is less than 500 ms,
  // then it is not possible for the hardware counter to overflow between nsec
  // and sec_low_after, based on our assumption.  If the nanoseconds reading is
  // greater than (or equal to) 500 ms, then it is not possible for the hardware
  // counter to overflow in between sec_low_before and nsec.  Since reading
  // registers is much faster than 500 ms, we expect in most cases that the
  // hardware counter should not overflow during this function and
  // sec_low_before and sec_low_after will be equal.
  bool choose_sec_before = nsec >= 500000000U;
  return (struct time_point_t){
      .s = (uint64_t)(choose_sec_before ? sec_high_before : sec_high_after)
               << 32 |
           (choose_sec_before ? sec_low_before : sec_low_after),
      .ns = nsec,
  };
}

int udp_transmit_data_full(struct udp_pcb* sock, const void* data, size_t size,
                           uint32_t addr_host, uint16_t port_host,
                           void (*send_done)(uint32_t, struct time_point_t),
                           uint32_t identity) {
  if (sock == nullptr) {
    return -1;
  }
  struct pbuf* pbuf = pbuf_alloc(PBUF_TRANSPORT, size, PBUF_RAM);

  if (!pbuf) {
    raw_pbuf_nomem_errors++;
    xil_printf("pbuf_alloc failed\r\n");
    return -2;
  }

  memcpy(pbuf->payload, data, size);
  pbuf->custom_data = (union lwip_pbuf_custom_data_t){
      .transmit_done = send_done, .transmit_identity = identity};

  err_t e = udp_sendto(sock, pbuf, &(struct ip4_addr){lwip_htonl(addr_host)},
                       port_host);

  pbuf_free(pbuf);

  if (e != ERR_OK) {
    lwip_pkt_tx_errors++;
    xil_printf("udp_sendto(..) returns error %d\r\n", e);
    return -3;
  }

  return 0;
}

static struct udp_pcb* udp_socket_inner(
    uint16_t local_port, void (*recv)(void*, struct udp_pcb*, struct pbuf*,
                                      const struct ip4_addr*, uint16_t)) {
  struct udp_pcb* pcb = udp_new();
  if (pcb == nullptr) return nullptr;
  ip_set_option(pcb, SOF_BROADCAST);
  if (udp_bind(pcb, IPADDR_ANY, local_port) != ERR_OK) return nullptr;
  if (recv != nullptr) udp_recv(pcb, recv, nullptr);
  return pcb;
}
struct udp_pcb* udp_socket(uint16_t local_port,
                           void (*recv)(void*, struct udp_pcb*, struct pbuf*,
                                        const struct ip4_addr*, uint16_t)) {
  struct udp_pcb* pcb = udp_socket_inner(local_port, recv);
  assert(pcb != nullptr);
  return pcb;
}

/* Initialize members of struct pbuf after allocation */
static void
pbuf_init_alloced_pbuf(struct pbuf *p, void *payload, u16_t tot_len, u16_t len, pbuf_type type, u8_t flags)
{
  p->next = NULL;
  p->payload = payload;
  p->tot_len = tot_len;
  p->len = len;
  p->type_internal = (u8_t)type;
  p->flags = flags;
  p->ref = 1;
  p->if_idx = NETIF_NO_INDEX;
}

int netif_low_level_linkoutput(const uint8_t *data, size_t size)
{
  struct pbuf *p = &eth_pbuf_rings[eth_pbuf_index];

  if (p->ref > 1) {
    // only DMA and us would keep the buffer, thus greater than 1 indicates Eth
    // tx is not fast enough
    xil_printf("pbuf object ring underflow\r\n");

    raw_pbuf_nomem_errors++;

    return ERR_MEM;
  }

  pbuf_init_alloced_pbuf(p, (void *)data, size, size, PBUF_REF, 0);

  err_t ec = netif.linkoutput(&netif, p);

  if (ec != ERR_OK) {
    lwip_pkt_tx_errors++;
    xil_printf("netif.linkoutput(..) returns error %d\r\n", ec);
    return (int)ec;
  }

  eth_pbuf_index = (eth_pbuf_index + 1) % RAW_PBUF_COUNT;

  /// @note Don't call `pbuf_free(p)` cause LWIP driver will decrement p->ref when packet was sent, which makes sure
  ///   p->ref will always be positive and no memp_free(..) was called for `MEMP_REF` mem pool. we are managing the pbuf now
  ///   instead of LWIP!

  return 0;
}

int netif_transmit_data_full(uint8_t const destination[6], uint16_t type,
                             const void* data, size_t size,
                             void (*callback)(uint32_t, struct time_point_t),
                             uint32_t identity) {
  struct pbuf* p = pbuf_alloc(PBUF_LINK, size, PBUF_RAM);
  if (p == nullptr) return ERR_MEM;
  p->custom_data = (union lwip_pbuf_custom_data_t){
      .transmit_done = callback, .transmit_identity = identity};
  memcpy(p->payload, data, size);
  auto result = ethernet_output(&netif, p, netif.hwaddr, destination, type);
  pbuf_free(p);
  return result;
}

struct netif *get_network_iff() {
  return &netif;
}

void network_driver_transmit_done(struct transmitted_packet_info packet) {
  // Interrupts should be disabled.  Otherwise an interrupt service routine can
  // write to the array at the same time.
  assert((mfcpsr() & XIL_EXCEPTION_IRQ) != 0U);
  if (packet.call_back == nullptr) return;
  size_t cur = transmitted_metadata_write,
         next = (1U + cur) % ARRAY_SIZE(transmitted_metadata);
  assert(cur < ARRAY_SIZE(transmitted_metadata));
  if (next == transmitted_metadata_read) return;
  transmitted_metadata[cur] = packet;
  transmitted_metadata_write = next;
  evflag_post(EVFLAG_NETWORK);
}

void network_set_down() {
  netif_set_down(&netif);
}

uint8_t* udp_mcast_ttl(struct udp_pcb* sock) { return &sock->mcast_ttl; }
