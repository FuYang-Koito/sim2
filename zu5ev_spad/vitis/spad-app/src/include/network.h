#pragma once

#include <stddef.h>
#include <stdint.h>

#include "firmware_time.h"

#ifdef __cplusplus
extern "C" {
#endif

struct udp_pcb;
struct ip4_addr;
struct pbuf;
struct incoming_packet_info {
  struct time_point_t timestamp;
  const void* data;
  size_t size;
};

// Information about a transmitted packet.  Used by the driver.
struct transmitted_packet_info {
  void (*call_back)(uint32_t, struct time_point_t);
  uint32_t identity;
  uint32_t timestamp;
};

/// @brief number of underflow errors occurred for application managed pbuf ring
extern uint32_t raw_pbuf_nomem_errors;

extern uint16_t lwip_pkt_tx_errors;

extern struct eth_hdr packet_eth_hdr;
extern struct ip_hdr packet_ip_hdr;
extern struct udp_hdr packet_udp_hdr;

/// @brief The TTL of outgoing multicast packets.
uint8_t* udp_mcast_ttl(struct udp_pcb*);

/// @brief Create a socket.
/// @param local_port The port should be in host byte order.
/// @param recv The function to be called when a packet is received.  May be
///             nullptr.  If it is not nullptr, it needs to call `pbuf_free'.
struct udp_pcb* udp_socket(uint16_t local_port,
                           void (*recv)(void*, struct udp_pcb*, struct pbuf*,
                                        const struct ip4_addr*, uint16_t));

/// @brief The library calls this function when a PTP packet is received.
extern void ptp_l2_receive(const void* data, size_t len,
                           struct time_point_t timestamp);

/// @brief Transmit data via UDP packet (port 8808)
/// @param data pointer to udp packet payload data
/// @param size length of data
/// @return error code - 0 for success, otherwise it is an error
int udp_transmit_data(const void* data, size_t size);

/// @brief Transmit data.
/// @param addr_host The address in host byte order.
/// @param port_host The port in host byte order.
/// @param send_done The function to be called when the packet is sent.  May be
///                  nullptr.
/// @param identity The number passed to the callback.  So it can tell apart
///                 callbacks for several instances of the same kind of packet.
/// @return error code - 0 for success, otherwise it is an error
int udp_transmit_data_full(struct udp_pcb* sock, const void* data, size_t size,
                           uint32_t addr_host, uint16_t port_host,
                           void (*send_done)(uint32_t, struct time_point_t),
                           uint32_t identity);

/// @brief Send data via application managed `pbuf` ring (fast linkoutput without memcpy!)
/// @param data pointer to the data to transmit
/// @param size length of the data
/// @return error code - 0 for success, otherwise it is an error
int netif_low_level_linkoutput(const uint8_t *data, size_t size);

/// @brief Transmit data (the library copies the data).
/// @param type The type in host byte order.
/// @param callback Called when the packet is sent.  May be nullptr.
/// @param identity The number passed to the callback.  So it can tell apart
///                 callbacks for several instances of the same kind of packet.
/// @return error code - 0 for success, otherwise it is an error
int netif_transmit_data_full(uint8_t const destination[6], uint16_t type,
                             const void* data, size_t size,
                             void (*callback)(uint32_t, struct time_point_t),
                             uint32_t identity);

/// @brief Function to initialize `netif`
int setup_netif_and_connections(void);

/// @brief Function to poll in order to process recieved network packets
void process_netif_inputs(void);

/// @brief Get the current active `struct netif` instance
struct netif *get_network_iff();

uint8_t pbuf_free(struct pbuf*);

/// @brief This function should be called by the driver when a packet with a
/// call back is sent.  The function must be called when interrupts are
/// disabled.  Then the call back will be called outside the interrupt routine.
void network_driver_transmit_done(struct transmitted_packet_info);

/// @brief Take down the current network interface
void network_set_down();

/// The function extracts info from the packet.  This way the data structure can
/// be different in the application and the test.
struct incoming_packet_info incoming_pbuf_extract(const struct pbuf*);

#ifdef __cplusplus
}
#endif
