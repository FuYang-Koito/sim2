#include <assert.h>
#include <stddef.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#include "firmware_time.h"
#include "message.h"
#include "network.h"
#include "number_utilities.h"
#include "ptp_internal.h"
#include "random.h"
#include "task_queue.h"

static uint8_t PTP_MESSAGE_TWO_STEP_FLAG = 0x2U;
static uint8_t const PTP_MESSAGE_MAC_ADDR[6] = {0x01, 0x1B, 0x19,
                                                0x00, 0x00, 0x00};
static uint8_t const PTP_MESSAGE_MAC_ADDR_P2P[6] = {0x01, 0x80, 0xC2,
                                                    0x00, 0x00, 0x0E};
static uint16_t const PTP_UDP_EVENT_MESSAGE_PORT = 319,
                      PTP_UDP_GENERAL_MESSAGE_PORT = 320;

struct parent_data_set {
  // Set to true when an announce message is received.  The other fields are
  // only valid when this field is set.  Once set, this field does not get
  // reset.
  bool found;
  struct ptp_announce_message_grandmaster grandmaster;
  // In host byte order.
  uint16_t steps_removed;
  struct port_identity parent_port_identity;
  // The raw monotonic time when the last announce message was received.
  struct time_point_t last_announce;
};
struct ptp_sync_state {
  // The sequence from the message already received in host byte order.  Only
  // valid when state is either SYNC_GOT_SYNC or SYNC_GOT_FOLLOW_UP.
  uint16_t sequence;
  enum {
    SYNC_IDLE,
    SYNC_GOT_SYNC,
    SYNC_GOT_FOLLOW_UP,
  } state;
  // When state is SYNC_GOT_SYNC, the raw monotonic clock when the message was
  // received.  When state is SYNC_GOT_FOLLOW_UP, the master's time when it sent
  // the request.
  struct time_point_t time;
};
struct entire_state_t {
  struct ptp_clock_identity clock_identity;
  uint8_t domain_number;
  struct parent_data_set parent_dataset;
  struct ptp_sync_state sync;
  struct ptp_e2e_delay_state e2e_delay;
  // An approximation of what the sync message's origin timestamp will be if one
  // is received right now.
  struct ptp_pll_state real_minus_delay;
  struct ptp_p2p_delay_state p2p_delay;
  enum ptp_port_delay_mechanism delay_mechanism;
  enum ptp_transport_type transport;
  int8_t request_message_interval_log;
  struct ptp_pll_state calculated_real_time;
  struct udp_pcb* sock;
};

static struct entire_state_t entire_state;

static void p2PDelayEvent(void* discard);

static void encode_header_configurable_fields(struct ptp_header* header) {
  header->domain_number = entire_state.domain_number;
  header->log_message_interval = entire_state.request_message_interval_log;
  header->source_port_identity.clock_identity = entire_state.clock_identity;
  utilStore8Beu16(1, &header->source_port_identity.port_number);
}

static void udp_sendto_opt(bool pdelay, const void* data, size_t len,
                           void (*callback)(uint32_t, struct time_point_t),
                           uint32_t identity) {
  uint8_t original_ttl = *udp_mcast_ttl(entire_state.sock);
  if (pdelay) {
    *udp_mcast_ttl(entire_state.sock) = 1U;
  }
  udp_transmit_data_full(entire_state.sock, data, len,
                         pdelay ? 0xe000006bU : 0xe0000181U,
                         PTP_UDP_EVENT_MESSAGE_PORT, callback, identity);
  *udp_mcast_ttl(entire_state.sock) = original_ttl;
}

static void transport_send_ptp_message(
    const void* message_buffer, uint16_t length,
    void (*callback)(uint32_t, struct time_point_t), uint8_t message_type,
    uint32_t identity) {
  static const uint16_t ETH_TYPE_PTP = 0x88F7U;

  /**
   * [IEEE1588-2019 Table27]
   * A PTP Port in LISTENING state shall not transmit any PTP related message
   * In our case, should only transmit message in SLAVE state
   *
   * [IEEE1588-2019 Table C.1 IPv4 multi-case address]
   * All peer-to-peer delay mechanism messages should be sent to IP address
   * PTP-pdelay All other ptp messages should be sent to IP address PTP-primary
   *
   * [IEEE1588-2019 C.2]
   * UDP port number for multicast PTP general messages shall be 320
   * UDP port number for PTP event messages shall be 319
   *
   * [IEEE1588-2019 13.3.2.10 Table 39]
   * Event message class  : Sync, Delay_Req, Pdelay_Req, Pdelay_Resp
   * General message class: Follow_up, Delay_Resp. Pdelay_Resp_Follow_Up,
   * Announce, Signaling, Management
   *
   */

  bool pdelay = message_type == PTP_MESSAGE_TYPE_PDELAY_REQ;

  switch (entire_state.transport) {
    case PTP_PORT_NETWORK_CONFIG_UDP:
    case PTP_PORT_NETWORK_AUTO_UDP:
      udp_sendto_opt(pdelay, message_buffer, length, callback, identity);
      break;

    case PTP_PORT_NETWORK_CONFIG_L2:
    case PTP_PORT_NETWORK_AUTO_L2:
      netif_transmit_data_full(
          pdelay ? PTP_MESSAGE_MAC_ADDR_P2P : PTP_MESSAGE_MAC_ADDR,
          ETH_TYPE_PTP, message_buffer, length, callback, identity);
      break;

    default:
      // When what transport to use is not known, the message is dropped.
      break;
  }
}

/**
 * Decide whether the master clock represented by the input announce
 * message is a better master clock BMCA comparison: for each field
 * value(priority1, clock_class, clock_accuracy, priority2), smaller value =>
 * better clock
 * @param announce_message the incoming announce message data buffer
 * @return Negative if the master clock represented by the input
 * announce message is better or better by topology.  0 if they are the
 * same.  Positive if the current is better or better by topology.
 */
static int is_better_master_clock(
    const struct ptp_announce_message* announce_message,
    const struct parent_data_set* current, struct time_point_t time) {
  if (!current->found) {
    return -1;
  }
  if (timeSubtractMod(time, entire_state.parent_dataset.last_announce).s >= 5) {
    // The old master is disconnected.  Some computers send announce messages
    // every 2 seconds by default.  The timeout should be more than 4 seconds so
    // that a single message getting lost is not a problem.
    return -1;
  }
  int compare_identity = memcmp(&announce_message->header.source_port_identity,
                                &current->parent_port_identity,
                                sizeof(current->parent_port_identity));
  if (compare_identity == 0) {
    return 0;
  }
  // Figure 34 in IEEE Std 1588-2019.
  int compare_grandmaster =
      memcmp(&announce_message->grandmaster, &current->grandmaster,
             sizeof(current->grandmaster));
  if (compare_grandmaster != 0) {
    return compare_grandmaster;
  }
  // Figure 35.
  uint16_t new_steps_removed = utilLoad8Beu16(&announce_message->step_removed);
  if (new_steps_removed < current->steps_removed) {
    return -1;
  }
  if (new_steps_removed > current->steps_removed) {
    return 1;
  }
  return compare_identity;
}

/**
 * Check if the input PTP message header is valid, by comparing the message
 * header's source port identity with current parent port identity
 * @param header PTP message's header
 * @return true if the inout PTP message header is valid, otherwise false
 */
static bool check_message_source_port_identity(
    const struct ptp_header* header) {
  return entire_state.parent_dataset.found &&
         memcmp(&entire_state.parent_dataset.parent_port_identity,
                &header->source_port_identity,
                sizeof(entire_state.parent_dataset.parent_port_identity)) == 0;
}

/**
 * Check if the input PTP message is valid, by comparing the message's
 * requesting port identity with current self port identity
 * @param port_id PTP message's requesting port identity
 * @return zero if the PTP message is valid, otherwise one
 */
static inline int check_message_requesting_port_identity(
    const struct port_identity* port_id) {
  if (memcmp(&port_id->clock_identity, &entire_state.clock_identity,
             sizeof(entire_state.clock_identity)) != 0) {
    // clock_id doesn't match
    return 1;
  }

  if (utilLoad8Beu16(&port_id->port_number) != 1) {
    // port_number doesn't match
    return 1;
  }

  return 0;
}

// Find the delay from the previous delay request to the new delay request.
//
// An end-to-end request completes as soon as the response comes back.  The
// interval for end-to-end delay requests follow a uniform distribution between
// 0 and twice the nominal according to section 9.5.11.2 in the spec.
//
// A peer-to-peer request may result in multiple responses.  A request needs to
// take a specific time to ensure all responses are received.  This program does
// not support multiple ongoing requests.  A new request con only start after
// the previous one finishes.  Section 9.5.13.2 does not require that the
// interval follow a distribution that covers 0.  The way peer-to-peer requests
// are scheduled follows the spec.
static uint32_t randomDelayRequestDelay(bool peer_to_peer) {
  // The number from the config is clamped so that the number does not exceed
  // the range of the type.
  uint32_t limit_high =
      (UINT32_C(2000) << 20 >>
       (20 - utilS8Clamp(entire_state.request_message_interval_log, -11, 20)));
  uint32_t limit_low =
      peer_to_peer ? (uint32_t)RESPONSE_TIMEOUT_NS / 1000000U : 0U;
  if (limit_high < limit_low) {
    return limit_low;
  }
  return limit_low + randomUint32Less(limit_high - limit_low + 1U);
}

static struct optional_link_delay linkDelay(struct time_point_t now) {
  struct optional_link_delay e2e_link_delay =
      ptpE2EDelayReal(&entire_state.e2e_delay);
  struct optional_link_delay p2p_link_delay =
      ptpP2PDelayReal(&entire_state.p2p_delay, now,
                      entire_state.real_minus_delay.frequency_correction_total);
  return e2e_link_delay.known ? e2e_link_delay : p2p_link_delay;
}

/**
 * Used when the entire sync sequence consisting of the sync message and the
 * follow up message is complete.
 */
static void syncComplete(struct time_point_t t2, struct time_point_t t1,
                         const struct ptp_sync_message* message) {
  struct time_point_t process_time = timeMonotonicRaw();
  int8_t log_update_interval = message->header.log_message_interval;
  ptpPllUpdate(&entire_state.real_minus_delay, t1, t2, log_update_interval, t2);
  struct optional_link_delay link_delay = linkDelay(process_time);
  if (link_delay.known) {
    ptpPllUpdate(&entire_state.calculated_real_time,
                 timeAddMod(t1, timeDurationFromNs(link_delay.link_delay_ns)),
                 t2, log_update_interval, process_time);
  }
}

// callback function to update the t3
static void update_ts34_t3(uint32_t packet_identity,
                           struct time_point_t timestamp) {
  ptpE2EDelaySendTimestamp(&entire_state.e2e_delay,
                           &entire_state.real_minus_delay,
                           (uint16_t)packet_identity, timestamp);
}

static struct time_point_t syncOriginTimeStamp(
    const struct ptp_sync_message* message) {
  return timeAddMod(
      ptpDecodeTimestamp(message->origin_timestamp),
      timeDurationFromNs(utilS64DownShiftRound(
          utilLoad8Bes64(&message->header.correction_field), 16)));
}

static void update_ts1234_p2p_t1(uint32_t packet_identity,
                                 struct time_point_t timestamp) {
  ptpP2PDelaySendTimestamp(&entire_state.p2p_delay, (uint16_t)packet_identity,
                           timestamp);
}

static void ptp_send_delay_req_message() {
  uint16_t current_delay_req_sequence_id =
      ptpE2EDelayStart(&entire_state.e2e_delay);

  struct ptp_delay_req_message delay_req_message = {};
  struct ptp_header* hdr = &delay_req_message.header;
  hdr->major_sdo_id_message_type = PTP_MESSAGE_TYPE_DELAY_REQ;
  hdr->version = PTP_MAJOR_VERSION;
  utilStore8Beu16(sizeof(delay_req_message), &hdr->message_length);
  utilStore8Beu16(current_delay_req_sequence_id, &hdr->sequence_id);
  encode_header_configurable_fields(hdr);

  // set callback function pointer
  uint16_t len = sizeof(delay_req_message);

  // transport send
  transport_send_ptp_message(&delay_req_message, len, update_ts34_t3,
                             PTP_MESSAGE_TYPE_DELAY_REQ,
                             current_delay_req_sequence_id);
}

static void ptp_send_pdelay_req_message(struct time_point_t time) {
  uint16_t current_pdelay_req_sequence_id = ptpP2PDelayStart(
      &entire_state.p2p_delay, time,
      entire_state.real_minus_delay.frequency_correction_total);

  struct ptp_pdelay_req_message pdelay_req_message = {};
  struct ptp_header* hdr = &pdelay_req_message.header;
  hdr->major_sdo_id_message_type = PTP_MESSAGE_TYPE_PDELAY_REQ;
  hdr->version = PTP_MAJOR_VERSION;
  utilStore8Beu16(sizeof(pdelay_req_message), &hdr->message_length);
  utilStore8Beu16(current_pdelay_req_sequence_id, &hdr->sequence_id);
  encode_header_configurable_fields(hdr);

  // set callback function pointer
  uint16_t len = sizeof(pdelay_req_message);

  // transport send
  transport_send_ptp_message(&pdelay_req_message, len, update_ts1234_p2p_t1,
                             PTP_MESSAGE_TYPE_PDELAY_REQ,
                             current_pdelay_req_sequence_id);
}

// Check the configuration.  Request end-to-end delay if allowed by the
// configuration.
static void e2EDelayEvent(void* /*unused*/) {
  if (entire_state.delay_mechanism == PTP_PORT_DELAY_MECHANISM_P2P) {
    entire_state.e2e_delay.saved = (struct ptp_link_delay_filter_state){};
    entire_state.e2e_delay.current_request =
        (struct ptp_e2e_delay_request_state){};
  } else {
    ptp_send_delay_req_message();
  }
  task_queue_schedule_non_periodic(entire_state.e2e_delay.task_handle,
                                   randomDelayRequestDelay(false));
}

// Check the configuration.  Request the peer-to-peer delay if allowed by the
// configuration.
static void checkStartP2PDelay(struct time_point_t now) {
  if (entire_state.delay_mechanism == PTP_PORT_DELAY_MECHANISM_E2E) {
    entire_state.p2p_delay.saved = (struct ptp_link_delay_filter_state){};
    entire_state.p2p_delay.current_request =
        (struct ptp_p2p_delay_request_state){};
  } else {
    ptp_send_pdelay_req_message(now);
  }
  task_queue_schedule_non_periodic(entire_state.p2p_delay.task_handle,
                                   randomDelayRequestDelay(true));
}

static void p2PDelayEvent(void* /*unused*/) {
  checkStartP2PDelay(timeMonotonicRaw());
}

/**
 * Get the step flag of the PTP message header
 * @param header the PTP message's header
 * @return two if the message header's two-step flag is set, otherwise one
 */
static inline int get_step_flag(const struct ptp_header* header) {
  if ((header->flag_field[0] & PTP_MESSAGE_TWO_STEP_FLAG) ==
      PTP_MESSAGE_TWO_STEP_FLAG) {
    return 2;
  }
  return 1;
}

static void process_sync_message(const struct ptp_sync_message* sync_message,
                                 struct time_point_t ingress_timestamp) {
  if (!check_message_source_port_identity(&sync_message->header)) {
    // message's port identity is invalid
    return;
  }

  struct ptp_sync_state* state = &entire_state.sync;
  int step_flag = get_step_flag(&sync_message->header);
  uint16_t new_sequence = utilLoad8Beu16(&sync_message->header.sequence_id);

  if (step_flag == 1) {
    // one-step message
    syncComplete(ingress_timestamp, syncOriginTimeStamp(sync_message),
                 sync_message);
  } else if (state->state != SYNC_GOT_FOLLOW_UP ||
             (int16_t)(state->sequence - new_sequence) < 0) {
    *state = (struct ptp_sync_state){
        .sequence = new_sequence,
        .state = SYNC_GOT_SYNC,
        .time = ingress_timestamp,
    };
  } else if (new_sequence == state->sequence) {
    syncComplete(ingress_timestamp, state->time, sync_message);
  }

  // The end-to-end delay mechanism requires sync messages.  So it is only
  // started after the sync message is received.
  if (!task_queue_is_scheduled(entire_state.e2e_delay.task_handle)) {
    e2EDelayEvent(nullptr);
  }
}

static void process_follow_up_message(
    const struct ptp_sync_message* follow_up_message) {
  // check source_port_identity
  if (!check_message_source_port_identity(&follow_up_message->header)) {
    // message's port identity is invalid
    return;
  }

  struct ptp_sync_state* state = &entire_state.sync;
  uint16_t sequence_id = utilLoad8Beu16(&follow_up_message->header.sequence_id);
  struct time_point_t follow_up_time = syncOriginTimeStamp(follow_up_message);
  if (state->state != SYNC_GOT_SYNC ||
      (int16_t)(state->sequence - sequence_id) < 0) {
    *state = (struct ptp_sync_state){
        .sequence = sequence_id,
        .state = SYNC_GOT_FOLLOW_UP,
        .time = follow_up_time,
    };
  } else if (state->sequence == sequence_id) {
    syncComplete(state->time, follow_up_time, follow_up_message);
  }
}

/**
 * [IEEE1588-2019 9.5.7 & Figure 40]
 * Receipt of Delay_req message logic
 */
static void process_delay_resp_message(
    const struct ptp_delay_resp_message* delay_resp_message) {
  if (!check_message_source_port_identity(&delay_resp_message->header)) {
    // message's port identity is invalid
    return;
  }
  if (check_message_requesting_port_identity(
          &delay_resp_message->requesting_port_identity) != 0) {
    // delay_resp message is not requested by this clock
    return;
  }

  ptpE2EDelayReceiveResp(&entire_state.e2e_delay,
                         &entire_state.real_minus_delay, delay_resp_message);
}

static void process_pdelay_resp_or_pdelay_resp_follow_up_message(
    const struct ptp_pdelay_resp_message* pdelay_resp_message,
    struct time_point_t ingress_timestamp, bool is_follow_up) {
  if (check_message_requesting_port_identity(
          &pdelay_resp_message->requesting_port_identity) != 0) {
    // pdelay_resp message is not requested by this clock
    return;
  }

  ptpP2PDelayReceiveRespOrRespFollowUp(
      &entire_state.p2p_delay, pdelay_resp_message, ingress_timestamp,
      is_follow_up, entire_state.real_minus_delay.frequency_correction_total);
}

/**
 * Process PTP Announce messages, do BMCA and update parent information if a
 * better master clock is found
 * @param data incoming message buffer
 * @param ingress_timestamp incoming message's ingress timestamp
 * @return true when the new master is either same as or better than the old one
 */
static bool process_announce_message(
    const struct ptp_announce_message* announce_message,
    struct time_point_t ingress_timestamp) {
  int compare = is_better_master_clock(
      announce_message, &entire_state.parent_dataset, ingress_timestamp);
  if (compare > 0) {
    // The new master is worse.
    return false;
  }
  // Even if the new announce message comes from the same master, how the time
  // goes from the grandmaster to the master may have changed.  So the cached
  // master info is updated even when the master is the same.
  entire_state.parent_dataset = (struct parent_data_set){
      .found = true,
      .grandmaster = announce_message->grandmaster,
      .steps_removed = utilLoad8Beu16(&announce_message->step_removed),
      .parent_port_identity = announce_message->header.source_port_identity,
      .last_announce = ingress_timestamp,
  };
  if (compare != 0) {
    // If the master changes, the delay is reset.
    ptpE2EDelayMasterChanges(&entire_state.e2e_delay);
    ptpPllResetOffset(&entire_state.real_minus_delay);
  }

  // The new master may not support the end-to-end delay mechanism.  A
  // peer-to-peer delay request is started right away.
  if (compare != 0 ||
      !task_queue_is_scheduled(entire_state.p2p_delay.task_handle)) {
    checkStartP2PDelay(ingress_timestamp);
  }

  return true;
}

static int get_ptp_message_type(const struct ptp_header* message_header) {
  int type;
  type = message_header->major_sdo_id_message_type & 0x0f;

  return type;
}

bool ptpPortMatches(struct port_identity a, struct port_identity b) {
  return memcmp(&a, &b, sizeof(a)) == 0;
}

struct time_point_t ptpDecodeTimestamp(struct ptp_message_timestamp packed) {
  struct time_point_t timestamp = {};
  for (unsigned i = 0U; i < 6U; i++) {
    timestamp.s = timestamp.s << 8 | ((const unsigned char*)&packed)[i];
  }
  timestamp.ns = utilLoad8Beu32(&packed.nanoseconds);
  return timestamp;
}

static void process_ptp_message(const void* data, uint16_t len,
                                struct time_point_t ingress_timestamp,
                                int type) {
  assert(len >= sizeof(struct ptp_header));
  struct ptp_header* hdr = (struct ptp_header*)data;
  if (hdr->domain_number != entire_state.domain_number) {
    // if incoming message's domain number doesn't match, ignore the message
    return;
  }

  switch (type) {
    case PTP_MESSAGE_TYPE_SYNC:
      if (len < sizeof(struct ptp_sync_message)) {
        return;
      }
      process_sync_message(data, ingress_timestamp);
      break;
    case PTP_MESSAGE_TYPE_FOLLOW_UP:
      if (len < sizeof(struct ptp_sync_message)) {
        return;
      }
      process_follow_up_message(data);
      break;
    case PTP_MESSAGE_TYPE_DELAY_RESP:
      if (len < sizeof(struct ptp_delay_resp_message)) {
        return;
      }
      process_delay_resp_message(data);
      break;
    case PTP_MESSAGE_TYPE_ANNOUNCE:   // already processed
    case PTP_MESSAGE_TYPE_DELAY_REQ:  // ignore
    case PTP_MESSAGE_TYPE_PDELAY_REQ:
      break;
    case PTP_MESSAGE_TYPE_PDELAY_RESP:
    case PTP_MESSAGE_TYPE_PDELAY_RESP_FOLLOW_UP:
      if (len < sizeof(struct ptp_pdelay_resp_message)) {
        return;
      }
      process_pdelay_resp_or_pdelay_resp_follow_up_message(
          data, ingress_timestamp,
          type == PTP_MESSAGE_TYPE_PDELAY_RESP_FOLLOW_UP);
      break;
    default:
      // ignore
      break;
  }
}

static void pre_process_ptp_message(const void* data, size_t packet_len,
                                    struct time_point_t timestamp,
                                    bool from_udp) {
  if (packet_len < sizeof(struct ptp_header)) {
    return;  // Ensure size
  }
  uint16_t inner_len =
      utilLoad8Beu16(&((const struct ptp_header*)data)->message_length);
  if (inner_len > packet_len || inner_len < sizeof(struct ptp_header)) {
    return;
  }

  int ptp_message_type = get_ptp_message_type(data);

  bool accept;
  switch (entire_state.transport) {
    default:
      accept = true;
      break;
    case PTP_PORT_NETWORK_CONFIG_L2:
      accept = !from_udp;
      break;
    case PTP_PORT_NETWORK_CONFIG_UDP:
      accept = from_udp;
      break;
    case PTP_PORT_NETWORK_AUTO_L2:
      // When the transport mechanism is determined automatically, a better one
      // can be selected once a better announce message is received.
      accept = !from_udp || ptp_message_type == PTP_MESSAGE_TYPE_ANNOUNCE ||
               ptp_message_type == PTP_MESSAGE_TYPE_PDELAY_REQ;
      break;
    case PTP_PORT_NETWORK_AUTO_UDP:
      accept = from_udp || ptp_message_type == PTP_MESSAGE_TYPE_ANNOUNCE ||
               ptp_message_type == PTP_MESSAGE_TYPE_PDELAY_REQ;
      break;
  }
  if (!accept) {
    return;
  }

  switch (ptp_message_type) {
    case PTP_MESSAGE_TYPE_ANNOUNCE:
      if (inner_len < sizeof(struct ptp_announce_message)) {
        return;
      }
      if (process_announce_message(data, timestamp) &&
          entire_state.transport != PTP_PORT_NETWORK_CONFIG_L2 &&
          entire_state.transport != PTP_PORT_NETWORK_CONFIG_UDP) {
        entire_state.transport =
            from_udp ? PTP_PORT_NETWORK_AUTO_UDP : PTP_PORT_NETWORK_AUTO_L2;
      }
      return;
    default:
      // no operation
      break;
  }

  process_ptp_message(data, inner_len, timestamp, ptp_message_type);
}

static void ptpUdpRecvFrom(void* /*unused*/, struct udp_pcb* /*unused*/,
                           struct pbuf* packet,
                           const struct ip4_addr* /*unused*/,
                           uint16_t /*unused*/) {
  auto info = incoming_pbuf_extract(packet);
  pre_process_ptp_message(info.data, info.size, info.timestamp, true);
  pbuf_free(packet);
}

void ptp_l2_receive(const void* data, size_t len,
                    struct time_point_t timestamp) {
  pre_process_ptp_message(data, len, timestamp, false);
}

void ptpInit(struct ptp_config config) {
  /* Initialize the default_dataset */
  entire_state = (struct entire_state_t){
      .clock_identity = config.clock_identity,
      // When the SDO ID is 0, 128 to 255 are reserved according to table 2.
      .domain_number = config.domain_number < 128U ? config.domain_number : 0U,
      .delay_mechanism =
          config.delay_mechanism == PTP_PORT_DELAY_MECHANISM_E2E ||
                  config.delay_mechanism == PTP_PORT_DELAY_MECHANISM_P2P
              ? config.delay_mechanism
              : PTP_PORT_DELAY_MECHANISM_UNDEFINED,
      .transport = config.transport == PTP_PORT_NETWORK_CONFIG_L2 ||
                           config.transport == PTP_PORT_NETWORK_CONFIG_UDP
                       ? config.transport
                       : PTP_PORT_NETWORK_AUTO_UNKNOWN,
      .request_message_interval_log =
          config.request_message_log_interval >= -3 &&
                  config.request_message_log_interval <= 3
              ?
              // Version 21 of the linter is falsely positive.  The problem will
              // likely be fixed in version 22.
              // https://github.com/llvm/llvm-project/issues/139467
              // NOLINTNEXTLINE(bugprone-narrowing-conversions)
              config.request_message_log_interval
              : 0};

  entire_state.sock = udp_socket(PTP_UDP_EVENT_MESSAGE_PORT, ptpUdpRecvFrom);
  // This socket is discarded.  It is only used to receive.  It is not used to
  // send.
  (void)udp_socket(PTP_UDP_GENERAL_MESSAGE_PORT, ptpUdpRecvFrom);
  entire_state.e2e_delay.task_handle =
      task_queue_register_non_periodic(e2EDelayEvent, nullptr);
  entire_state.p2p_delay.task_handle =
      task_queue_register_non_periodic(p2PDelayEvent, nullptr);
}

struct time_point_t ptpTimeMonotonic(struct time_point_t raw) {
  return ptpPllOutputMonotonic(&entire_state.calculated_real_time, raw);
}

struct time_point_t ptpTimeMonotonicNow(void) {
  return ptpTimeMonotonic(timeMonotonicRaw());
}

struct time_point_t ptpTimeTai(struct time_point_t raw) {
  return ptpPllOutputReal(&entire_state.calculated_real_time, raw);
}
