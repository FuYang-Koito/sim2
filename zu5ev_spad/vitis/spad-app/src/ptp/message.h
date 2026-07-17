#pragma once

#include <stdint.h>

#include "firmware_time.h"

#ifdef __cplusplus
extern "C" {
#endif

#pragma pack(push, 1)

// Version definition for IEEE 1588-2019
static const uint8_t PTP_MAJOR_VERSION = 2;

// Values for messageType field
enum {
  PTP_MESSAGE_TYPE_SYNC = 0x0,
  PTP_MESSAGE_TYPE_DELAY_REQ = 0x1,
  PTP_MESSAGE_TYPE_PDELAY_REQ = 0x2,
  PTP_MESSAGE_TYPE_PDELAY_RESP = 0x3,
  PTP_MESSAGE_TYPE_FOLLOW_UP = 0x8,
  PTP_MESSAGE_TYPE_DELAY_RESP = 0x9,
  PTP_MESSAGE_TYPE_PDELAY_RESP_FOLLOW_UP = 0xA,
  PTP_MESSAGE_TYPE_ANNOUNCE = 0xB,
  PTP_MESSAGE_TYPE_SIGNALING = 0xC,
  PTP_MESSAGE_TYPE_MANAGEMENT = 0xD
};

// Bits for flag_field[0]
static const uint8_t ALT_MASTER = (1 << 0), TWO_STEP = (1 << 1),
                     UNICAST = (1 << 2);

// Bits for flag_field[1]
static const uint8_t LEAP_61 = (1 << 0), LEAP_59 = (1 << 1),
                     UTC_OFF_VALID = (1 << 2), PTP_TIMESCALE = (1 << 3),
                     TIME_TRACEABLE = (1 << 4), FREQ_TRACEABLE = (1 << 5),
                     SYNC_UNCERTAIN = (1 << 6);

struct clock_quality {
  uint8_t clock_class;
  uint8_t clock_accuracy;
  uint16_t offset_scaled_log_variance;
};

/**
 * following data struct are used in ptp_XXX_message,
 * need to add __attribute__((packed)) key word to guarantee the message space
 */
// On the wire timestamp format
struct ptp_message_timestamp {
  uint16_t second_higher16b;  // front 16 bits of the second field
  uint32_t second_lower32b;   // behind 32 bits of the second field
  uint32_t nanoseconds;
};

struct port_identity {
  struct ptp_clock_identity clock_identity;
  uint16_t port_number;
};

struct ptp_header {
  uint8_t major_sdo_id_message_type; /*transport specific | messageType*/
  uint8_t version;                   /*minorVersionPTP | versionPTP*/
  uint16_t message_length;
  uint8_t domain_number;
  uint8_t minor_sdo_id;
  uint8_t flag_field[2];
  int64_t correction_field;
  uint32_t message_type_specific;
  struct port_identity source_port_identity;
  uint16_t sequence_id;
  uint8_t control;
  int8_t log_message_interval;
};

struct ptp_announce_message_grandmaster {
  uint8_t grandmaster_priority1;
  struct clock_quality grandmaster_clock_quality;
  uint8_t grandmaster_priority2;
  struct ptp_clock_identity grandmaster_identity;
};
struct ptp_announce_message {
  struct ptp_header header;
  struct ptp_message_timestamp origin_timestamp;
  int16_t current_utc_offset;
  uint8_t reserved;
  struct ptp_announce_message_grandmaster grandmaster;
  uint16_t step_removed;
  uint8_t time_source;
};

struct ptp_sync_message {
  struct ptp_header header;
  struct ptp_message_timestamp origin_timestamp;
};

struct ptp_delay_req_message {
  struct ptp_header header;
  struct ptp_message_timestamp origin_timestamp;
};

struct ptp_delay_resp_message {
  struct ptp_header header;
  struct ptp_message_timestamp receive_timestamp;
  struct port_identity requesting_port_identity;
};

struct ptp_pdelay_req_message {
  struct ptp_header header;
  struct ptp_message_timestamp origin_timestamp;
  struct port_identity reserved;
};

struct ptp_pdelay_resp_message {
  struct ptp_header header;
  struct ptp_message_timestamp receive_timestamp;
  struct port_identity requesting_port_identity;
};

struct ptp_pdelay_resp_follow_up_message {
  struct ptp_header header;
  struct ptp_message_timestamp precise_receive_timestamp;
  struct port_identity requesting_port_identity;
};

#pragma pack(pop)

static_assert(sizeof(struct ptp_header) == 34, "ptp_header size mismatch");
static_assert(sizeof(struct ptp_sync_message) == 44,
              "ptp_sync_message size mismatch");
static_assert(sizeof(struct ptp_delay_req_message) == 44,
              "ptp_delay_req_message size mismatch");
static_assert(sizeof(struct ptp_delay_resp_message) == 54,
              "ptp_delay_resp size mismatch");
static_assert(sizeof(struct ptp_pdelay_req_message) == 54,
              "ptp_pdelay_req_message size mismatch");
static_assert(sizeof(struct ptp_pdelay_resp_message) == 54,
              "ptp_pdelay_resp_message size mismatch");
static_assert(sizeof(struct ptp_pdelay_resp_follow_up_message) == 54,
              "ptp_pdelay_resp_follow_up_message size mismatch");
static_assert(sizeof(struct ptp_announce_message) == 64,
              "ptp_announce_message size mismatch");

#ifdef __cplusplus
}
#endif
