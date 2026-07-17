#pragma once

#include <stdint.h>

#include "firmware_time.h"
#include "message.h"
#include "network.h"
#include "task_queue.h"

#ifdef __cplusplus
extern "C" {
#endif

typedef enum ptp_port_state {
  PTP_PORT_STATE_INITIALIZING,
  PTP_PORT_STATE_FAULTY,
  PTP_PORT_STATE_DISABLED,
  PTP_PORT_STATE_LISTENING,
  PTP_PORT_STATE_PRE_MASTER,
  PTP_PORT_STATE_MASTER,
  PTP_PORT_STATE_PASSIVE,
  PTP_PORT_STATE_UNCALIBRATED,
  PTP_PORT_STATE_SLAVE,
} ptp_port_state;

struct default_data_set {
  struct ptp_clock_identity clock_identity;
  uint8_t domain_number;
};

struct ptp_pll_state {
  // The raw monotonic time, the corrected monotonic time, and the real time
  // last time the correction was calculated.
  struct time_point_t last_raw, last_monotonic, last_real;
  // Whether the samples exist.
  bool samples_known;
  // The correction to apply to the raw monotonic clock.  The decimal point is 8
  // bits to the left of the most significant bit.  When the number is at the
  // negative full scale, the frequency of the real clock is 0.99805 times the
  // frequency of the raw monotonic clock.  When the number is at the positive
  // full scale, the frequency of the real clock is 1.00195 times the frequency
  // of the raw monotonic clock.
  int32_t frequency_correction_total;
  // The part of the correction that comes from the integrated time error.
  int32_t frequency_correction_integral;
  // If this many updates cause a jump, something is likely wrong with the
  // frequency correction.  The program resets it.
  uint8_t frequency_correction_lifetime;
};
struct optional_link_delay {
  // Positive means a delay.  The number is usually positive.  The input to the
  // filter can be negative if the end-to-end method is employed and the master
  // has a jittery clock.  For example if it uses software timestamping.
  int32_t link_delay_ns;
  bool known;
};
struct ptp_link_delay_filter_state {
  // The 8 latest entries in a circular buffer.  The number stored is twice the
  // link delay.
  struct optional_link_delay previous_twice[8];
  size_t last_index;
};
struct ptp_p2p_delay_request_state {
  // The ID from the last response received.
  struct port_identity last_server;
  // Stuff from the response message.  The low 16 bits of the correction field
  // are saved in the separate variable.  The other bits are added to the
  // timestamp.
  struct time_point_t response_request_receipt_timestamp;
  struct time_point_t response_received_raw;
  uint16_t response_correction_field;
  // The raw monotonic time when the request was sent.
  struct time_point_t request_sent_raw;
  bool request_sent_raw_known;
  // What has been received since the last request was sent.
  enum {
    P2P_DELAY_NOT_STARTED,
    P2P_DELAY_SENT,
    P2P_DELAY_GOT_RESPONSE,
    P2P_DELAY_GOT_RESPONSE_FOLLOW_UP,
    P2P_DELAY_GOT_BOTH,
    P2P_DELAY_GOT_MULTIPLE_RESPONSES,
  } state;
  // Stuff from the response follow up message.
  uint16_t response_follow_up_correction_field;
  struct time_point_t response_origin_timestamp;
};
struct ptp_p2p_delay_state {
  struct task* task_handle;
  // The stuff from previous requests.
  struct ptp_link_delay_filter_state saved;
  // The sequence ID of the last request in host byte order.
  uint16_t sequence;
  // The stuff from the most recent request.
  struct ptp_p2p_delay_request_state current_request;
};
struct ptp_e2e_delay_request_state {
  enum {
    E2E_DELAY_NOT_STARTED,
    E2E_DELAY_SENT,
    E2E_DELAY_GOT_REQUEST_TIME,
    E2E_DELAY_GOT_RESPONSE,
  } state;
  // When state is E2E_DELAY_GOT_REQUEST_TIME, the raw monotonic clock when the
  // request was sent.  When state is E2E_DELAY_GOT_RESPONSE, the master's time
  // when it received the request.
  struct time_point_t time;
};
struct ptp_e2e_delay_state {
  // The stuff from previous requests.
  struct ptp_link_delay_filter_state saved;
  // The stuff from the most recent request.
  struct ptp_e2e_delay_request_state current_request;
  struct task* task_handle;
  // The sequence ID of the last request in host byte order.
  uint16_t sequence;
};

// The program waits this long for the response after it sends a message.
#define RESPONSE_TIMEOUT_NS 100000000

// Get the link delay as measured by the real clock.
struct optional_link_delay ptpE2EDelayReal(
    const struct ptp_e2e_delay_state* state);
// Start a new request.  Return the new sequence ID in host byte order.  The
// caller should send a message containing that sequence ID.
uint16_t ptpE2EDelayStart(struct ptp_e2e_delay_state* state);
// When a message is received, the application should check for the requesting
// port identity field and the source port identity field.  If they are correct,
// it should call these functions.
void ptpE2EDelayReceiveResp(struct ptp_e2e_delay_state* state,
                            const struct ptp_pll_state* real_minus_delay,
                            const struct ptp_delay_resp_message* message);
void ptpE2EDelaySendTimestamp(struct ptp_e2e_delay_state* state,
                              const struct ptp_pll_state* real_minus_delay,
                              uint16_t sequence,
                              struct time_point_t timestamp_raw);
void ptpE2EDelayMasterChanges(struct ptp_e2e_delay_state* state);

struct optional_link_delay ptpP2PDelayReal(struct ptp_p2p_delay_state* state,
                                           struct time_point_t now_raw,
                                           int32_t frequency_correction);
uint16_t ptpP2PDelayStart(struct ptp_p2p_delay_state* state,
                          struct time_point_t now_raw,
                          int32_t frequency_correction);
// Unlike for end-to-end messages, the boundary clock that responds to the
// peer-to-peer message is generally different from the master clock.  These
// functions check the source port identity.  The application should only check
// for the requesting port identity.
void ptpP2PDelayReceiveRespOrRespFollowUp(
    struct ptp_p2p_delay_state* state,
    const struct ptp_pdelay_resp_message* message, struct time_point_t time_raw,
    bool is_follow_up, int32_t frequency_correction);
void ptpP2PDelaySendTimestamp(struct ptp_p2p_delay_state* state,
                              uint16_t sequence, struct time_point_t time_raw);

bool ptpPortMatches(struct port_identity a, struct port_identity b);
struct time_point_t ptpDecodeTimestamp(struct ptp_message_timestamp packed);

// This function calculates the real time given the raw monotonic time.  The raw
// monotonic time given to this function should be equal to or after the raw
// monotonic time given to the update function.
struct time_point_t ptpPllOutputReal(const struct ptp_pll_state* state,
                                     struct time_point_t raw);
struct time_point_t ptpPllOutputMonotonic(const struct ptp_pll_state* state,
                                          struct time_point_t raw);
// This function should be called when the application knows that the next
// sample should cause a jump.  For example, when the link delay is not
// accounted for before time goes to the PLL, and the link delay changes.
void ptpPllResetOffset(struct ptp_pll_state* state);
// This function should be called every time a new real time is acquired.  The
// raw monotonic time given to this function should increase from one invocation
// to the next.  The function does not have an argument to indicate whether
// another master is selected.  It is intentional.  Even if another master is
// selected, the relation between the slave's clock and the real clock should
// not change.  The log update interval can come from the PTP message.  Even if
// it is not the actual update interval, the code does not crash.  The time just
// takes longer to settle.  The argument `now_raw' should be the live raw
// monotonic clock.  It is there to prevent the real clock from jumping.
void ptpPllUpdate(struct ptp_pll_state* state, struct time_point_t real,
                  struct time_point_t receive_raw, int8_t log_update_interval,
                  struct time_point_t now_raw);
#ifdef __cplusplus
}
#endif
