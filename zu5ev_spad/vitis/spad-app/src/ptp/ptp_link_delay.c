#include <assert.h>
#include <stdint.h>

#include "message.h"
#include "number_utilities.h"
#include "ptp_internal.h"
#include "utils.h"

// A link delay outside this range is treated as a transient problem.
#define TWICE_LINK_DELAY_LIMIT_NS RESPONSE_TIMEOUT_NS
// The end-to-end delay mechanism relies on the frequency error being corrected
// for.  It takes time for the frequency to lock.  During that time, the link
// delay acquired using the end-to-end method can be off by half the time error.
// We chose a tolerance of 25 ms for twice the link delay.  It is larger than
// the max time error for twice the link delay.
//
// The time error due to the frequency taking time to lock can be calculated
// like this.
//
// The PLL that the program uses gives a ratio between the output frequency and
// input frequency of this.  kp and ki are the gains.  s is the complex
// frequency.
//
//    1 - 1 / (1 + kp / s + ki / s**2)
//
// The output time in response to a step in the input frequency is this.
//
//    1 / s**2 - 1 / (s**2 + kp * s + ki)
//
// When the gain ki is kp**2 / 3, it becomes this.
//
//    1 / s**2 - 1 / ((s + (1 - 1/√3j) / 2 * kp) * (s + (1 + 1/√3j) / 2 * kp))
//
//    t - 2 * √3 / kp * exp(-kp / 2 * t) * sin(1 / 2√3 * kp * t)
//
// The max difference between it and the straight line is this.
//
//    0.699 / kp
//
// The program uses a kp of 1.25e-1 / s and a ki of 5e-3 / s**2.  The number
// comes out to 5.6 s.  The program allows a max frequency error of 2 parts per
// thousand.  They multiply to this.
//
//    11.2 ms
//
// The device can be connected to a master whose frequency is at one end of
// the range after being disconnected from a master whose frequency is at the
// other end of the range.  So the number is doubled.
static const int32_t TWICE_LINK_DELAY_LIMIT_NS_NEGATIVE = -25000000;

// Add a sample to the filter.  The number should be twice the link delay as
// measured by the real clock.  This function treats numbers outside the range
// as invalid.
static void filterAddTwiceSample(struct ptp_link_delay_filter_state* state,
                                 struct optional_link_delay sample) {
  if (!sample.known ||
      sample.link_delay_ns < TWICE_LINK_DELAY_LIMIT_NS_NEGATIVE ||
      sample.link_delay_ns > TWICE_LINK_DELAY_LIMIT_NS) {
    sample = (struct optional_link_delay){};
  }
  state->last_index =
      (state->last_index + 1U) % ARRAY_SIZE(state->previous_twice);
  state->previous_twice[state->last_index] = sample;
}

static bool sequenceMatches(const struct ptp_header* message,
                            uint16_t expected) {
  return utilLoad8Beu16((uint8_t*)&message->sequence_id) == expected;
}

// Update the link delay if waiting for the response is complete.
static void p2PCheckRequestComplete(struct ptp_p2p_delay_state* state,
                                    struct time_point_t now_raw,
                                    int32_t frequency_correction) {
  const struct ptp_p2p_delay_request_state* request = &state->current_request;
  int32_t discard;
  if (!request->request_sent_raw_known ||
      timeSubtractModCheckedNsS32(now_raw, request->request_sent_raw, 0,
                                  RESPONSE_TIMEOUT_NS, &discard) <= 0) {
    return;
  }
  struct optional_link_delay result = {};
  int32_t slave;
  int32_t master;
  if (request->state == P2P_DELAY_GOT_BOTH &&
      timeSubtractModCheckedNsS32(request->response_received_raw,
                                  request->request_sent_raw, 0,
                                  TWICE_LINK_DELAY_LIMIT_NS, &slave) == 0 &&
      // The lower limit for the calculation is 2 less than the overall limit
      // because the correction field can increase it by 2.
      timeSubtractModCheckedNsS32(request->response_origin_timestamp,
                                  request->response_request_receipt_timestamp,
                                  TWICE_LINK_DELAY_LIMIT_NS_NEGATIVE - 2,
                                  TWICE_LINK_DELAY_LIMIT_NS, &master) == 0) {
    slave += (int32_t)utilS64DownShiftRound(
        (int64_t)frequency_correction * (int64_t)slave, 40);
    static_assert(TWICE_LINK_DELAY_LIMIT_NS < (INT32_MAX / 2) - 2,
                  "The sum should not overflow.");
    master += (int32_t)utilU32DownShiftRound(
        (uint32_t)request->response_follow_up_correction_field +
            (uint32_t)request->response_correction_field,
        16);
    int32_t total = slave - master;
    if (master >= TWICE_LINK_DELAY_LIMIT_NS_NEGATIVE) {
      result =
          (struct optional_link_delay){.link_delay_ns = total, .known = true};
    }
  }
  filterAddTwiceSample(&state->saved, result);
  state->current_request = (struct ptp_p2p_delay_request_state){};
}

// Calculate the average of the previous samples.
static struct optional_link_delay filterOutput(
    const struct ptp_link_delay_filter_state* state) {
  static_assert(TWICE_LINK_DELAY_LIMIT_NS <=
                    INT32_MAX / (int32_t)ARRAY_SIZE(state->previous_twice),
                "The sum should not overflow.");
  int32_t count = 0;
  int32_t sum = 0;
  for (const struct optional_link_delay* p = state->previous_twice;
       p != state->previous_twice + ARRAY_SIZE(state->previous_twice); p++) {
    if (p->known) {
      count++;
      assert(p->link_delay_ns <= TWICE_LINK_DELAY_LIMIT_NS);
      sum += p->link_delay_ns;
    }
  }
  if (count == 0U) {
    return (struct optional_link_delay){};
  }
  // The stored numbers are twice the link delay.  The result is divided by 2.
  count *= 2;
  struct util_div_s32 parts = utilS32DivMod(sum, count);
  return (struct optional_link_delay){
      .link_delay_ns =
          parts.quot + ((2 * parts.mod) + (1 & parts.quot) > count ? 1 : 0),
      .known = true,
  };
}

static void ptpP2PDelayReceiveResp(
    struct ptp_p2p_delay_state* state,
    const struct ptp_pdelay_resp_message* message,
    struct time_point_t time_raw) {
  struct ptp_p2p_delay_request_state* request = &state->current_request;
  int64_t correction =
      utilLoad8Bes64((uint8_t*)&message->header.correction_field);
  struct time_duration_t correction_high = timeDurationFromNs(correction >> 16);
  if ((message->header.flag_field[0] & TWO_STEP) != 0U) {
    switch (request->state) {
      case P2P_DELAY_SENT:
        state->current_request.state = P2P_DELAY_GOT_RESPONSE;
        break;
      case P2P_DELAY_GOT_RESPONSE_FOLLOW_UP:
        state->current_request.state = P2P_DELAY_GOT_BOTH;
        break;
      default:
        return;
    }
    request->response_request_receipt_timestamp = timeAddMod(
        ptpDecodeTimestamp(message->receive_timestamp), correction_high);
  } else {
    // According to paragraph 11.4.2.d.3, only the correction field is used.
    if (request->state != P2P_DELAY_SENT &&
        request->state != P2P_DELAY_GOT_RESPONSE &&
        request->state != P2P_DELAY_GOT_RESPONSE_FOLLOW_UP) {
      return;
    }
    state->current_request.state = P2P_DELAY_GOT_BOTH;
    request->response_request_receipt_timestamp = (struct time_point_t){};
    request->response_follow_up_correction_field = 0;
    request->response_origin_timestamp =
        timeAddMod((struct time_point_t){}, correction_high);
  }
  request->last_server = message->header.source_port_identity;
  request->response_received_raw = time_raw;
  request->response_correction_field = (uint16_t)correction;
}

static void ptpP2PDelayReceiveRespFollowUp(
    struct ptp_p2p_delay_state* state,
    const struct ptp_pdelay_resp_message* message) {
  struct ptp_p2p_delay_request_state* request = &state->current_request;
  switch (request->state) {
    case P2P_DELAY_SENT:
      state->current_request.state = P2P_DELAY_GOT_RESPONSE_FOLLOW_UP;
      break;
    case P2P_DELAY_GOT_RESPONSE:
      state->current_request.state = P2P_DELAY_GOT_BOTH;
      break;
    default:
      return;
  }
  int64_t correction =
      utilLoad8Bes64((uint8_t*)&message->header.correction_field);
  request->last_server = message->header.source_port_identity;
  request->response_follow_up_correction_field = (uint16_t)correction;
  request->response_origin_timestamp =
      timeAddMod(ptpDecodeTimestamp(message->receive_timestamp),
                 timeDurationFromNs(correction >> 16));
}

static void e2EDelayRequestComplete(
    struct ptp_e2e_delay_state* state,
    const struct ptp_pll_state* real_minus_delay, struct time_point_t t3,
    struct time_point_t t4) {
  struct optional_link_delay new_entry = {};
  int32_t new_delay_ns;
  // The `samples_known' field being false means that the sync message has not
  // yet been received.  A link delay cannot be calculated.
  //
  // It can happen this way.  The slave synchronizes to a master.  It sends a
  // delay request message.  Another master sends an announce message.  The
  // slave receives the announce message.  It selects the new master and clears
  // the `samples_known' field to indicate that a sync message from the new
  // master is not received yet.  Then the slave receives the delay response
  // message from the first master.
  if (real_minus_delay->samples_known &&
      (timeSubtractModCheckedNsS32(t4, ptpPllOutputReal(real_minus_delay, t3),
                                   TWICE_LINK_DELAY_LIMIT_NS_NEGATIVE,
                                   TWICE_LINK_DELAY_LIMIT_NS,
                                   &new_delay_ns) == 0)) {
    new_entry = (struct optional_link_delay){.link_delay_ns = new_delay_ns,
                                             .known = true};
  }
  filterAddTwiceSample(&state->saved, new_entry);
  state->current_request = (struct ptp_e2e_delay_request_state){};
}

struct optional_link_delay ptpE2EDelayReal(
    const struct ptp_e2e_delay_state* state) {
  return filterOutput(&state->saved);
}

uint16_t ptpE2EDelayStart(struct ptp_e2e_delay_state* state) {
  // If there is an ongoing request, it is abandoned.
  if (state->current_request.state != E2E_DELAY_NOT_STARTED) {
    filterAddTwiceSample(&state->saved, (struct optional_link_delay){});
  }
  state->sequence++;
  state->current_request =
      (struct ptp_e2e_delay_request_state){.state = E2E_DELAY_SENT};
  return state->sequence;
}

void ptpE2EDelayReceiveResp(struct ptp_e2e_delay_state* state,
                            const struct ptp_pll_state* real_minus_delay,
                            const struct ptp_delay_resp_message* message) {
  struct ptp_e2e_delay_request_state* request = &state->current_request;
  if (!sequenceMatches(&message->header, state->sequence)) {
    return;
  }
  struct time_point_t t4 = timeAddMod(
      ptpDecodeTimestamp(message->receive_timestamp),
      timeDurationFromNs(utilS64DownShiftRound(
          utilLoad8Bes64((uint8_t*)&message->header.correction_field), 16)));
  switch (request->state) {
    case E2E_DELAY_SENT:
      request->state = E2E_DELAY_GOT_RESPONSE;
      request->time = t4;
      break;
    case E2E_DELAY_GOT_REQUEST_TIME:
      e2EDelayRequestComplete(state, real_minus_delay, request->time, t4);
      break;
    default:
      break;
  }
}

void ptpE2EDelaySendTimestamp(struct ptp_e2e_delay_state* state,
                              const struct ptp_pll_state* real_minus_delay,
                              uint16_t sequence,
                              struct time_point_t timestamp_raw) {
  struct ptp_e2e_delay_request_state* request = &state->current_request;
  if (sequence != state->sequence) {
    return;
  }
  switch (request->state) {
    case E2E_DELAY_SENT:
      request->state = E2E_DELAY_GOT_REQUEST_TIME;
      request->time = timestamp_raw;
      break;
    case E2E_DELAY_GOT_RESPONSE:
      e2EDelayRequestComplete(state, real_minus_delay, timestamp_raw,
                              request->time);
      break;
    default:
      break;
  }
}

void ptpE2EDelayMasterChanges(struct ptp_e2e_delay_state* state) {
  state->saved = (struct ptp_link_delay_filter_state){};
  state->current_request = (struct ptp_e2e_delay_request_state){};
}

struct optional_link_delay ptpP2PDelayReal(struct ptp_p2p_delay_state* state,
                                           struct time_point_t now_raw,
                                           int32_t frequency_correction) {
  p2PCheckRequestComplete(state, now_raw, frequency_correction);
  return filterOutput(&state->saved);
}

uint16_t ptpP2PDelayStart(struct ptp_p2p_delay_state* state,
                          struct time_point_t now_raw,
                          int32_t frequency_correction) {
  p2PCheckRequestComplete(state, now_raw, frequency_correction);
  // If there is an ongoing request, it is abandoned.
  if (state->current_request.state != P2P_DELAY_NOT_STARTED) {
    filterAddTwiceSample(&state->saved, (struct optional_link_delay){});
  }
  state->sequence++;
  state->current_request = (struct ptp_p2p_delay_request_state){
      .state = P2P_DELAY_SENT,
  };
  return state->sequence;
}

void ptpP2PDelayReceiveRespOrRespFollowUp(
    struct ptp_p2p_delay_state* state,
    const struct ptp_pdelay_resp_message* message, struct time_point_t time_raw,
    bool is_follow_up, int32_t frequency_correction) {
  struct ptp_p2p_delay_request_state* request = &state->current_request;
  p2PCheckRequestComplete(state, time_raw, frequency_correction);
  if (request->state == P2P_DELAY_NOT_STARTED ||
      request->state == P2P_DELAY_GOT_MULTIPLE_RESPONSES ||
      !sequenceMatches(&message->header, state->sequence)) {
    return;
  }
  // A request with multiple responses is discarded.
  if (request->state != P2P_DELAY_SENT &&
      !ptpPortMatches(message->header.source_port_identity,
                      request->last_server)) {
    request->state = P2P_DELAY_GOT_MULTIPLE_RESPONSES;
    return;
  }
  if (is_follow_up) {
    ptpP2PDelayReceiveRespFollowUp(state, message);
  } else {
    ptpP2PDelayReceiveResp(state, message, time_raw);
  }
}

void ptpP2PDelaySendTimestamp(struct ptp_p2p_delay_state* state,
                              uint16_t sequence, struct time_point_t time_raw) {
  if (state->current_request.state != P2P_DELAY_NOT_STARTED &&
      state->sequence == sequence &&
      !state->current_request.request_sent_raw_known) {
    state->current_request.request_sent_raw = time_raw;
    state->current_request.request_sent_raw_known = true;
  }
}
