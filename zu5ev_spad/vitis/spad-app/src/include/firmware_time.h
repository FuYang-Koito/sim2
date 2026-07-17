#pragma once

// The PTP module does not adjust the hardware clock.  That is, it expects the
// hardware clock to be monotonic and not compensated for frequency error.  The
// application should not adjust the hardware clock either.
//
// The module has an interface to calculate the real time and monotonic time
// with a raw monotonic time as the input.  The clock used to timestamp the
// network packets should be the same raw monotonic clock.  The monotonic time
// provided by the module does not jump even if the PTP server behaves wrong.
// It is like the raw monotonic time, except that it immune from the frequency
// error in the raw monotonic time.
//
// The module has an interface to get the current time.
//
// The function ptp_l2_receive should be called when the device receives PTP
// messages.

#include <stddef.h>
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif

// This format stores 48 bits of seconds and 30 bits of nanoseconds.  The
// numbers are padded with 0's on the left to become types that exist.  The
// application should not put into this format numbers that exceed the limits.
// The library relies on the assumptions.
struct time_point_t {
  uint64_t s;
  uint32_t ns;
#ifdef __cplusplus
  bool operator==(const time_point_t&) const = default;
#endif
};
// The difference between 2 time points.  The nanosecond part is non-negative.
// For example, if the second part is -1 and the nanosecond part is 999'999'999,
// the result is -1 ns.
struct time_duration_t {
  int64_t s;
  uint32_t ns;
#ifdef __cplusplus
  bool operator==(const time_duration_t&) const = default;
#endif
};

typedef enum ptp_port_delay_mechanism {
  PTP_PORT_DELAY_MECHANISM_UNDEFINED,
  PTP_PORT_DELAY_MECHANISM_E2E,
  PTP_PORT_DELAY_MECHANISM_P2P,
} ptp_port_delay_mechanism;
// Only the first 3 should appear in the configuration.  The others are used by
// the library.
typedef enum ptp_transport_type {
  // Both are allowed.  The exact one is selected when a message is received.
  PTP_PORT_NETWORK_AUTO_UNKNOWN = 0,
  // Only Ethernet is allowed according to the configuration.
  PTP_PORT_NETWORK_CONFIG_L2 = 1,
  // Only UDP is allowed according to the configuration.
  PTP_PORT_NETWORK_CONFIG_UDP = 2,
  // The current is Ethernet.  It can change if a better announce message is
  // received from UDP.
  PTP_PORT_NETWORK_AUTO_L2 = 3,
  // The current is UDP.  It can change if a better announce message is received
  // from Ethernet.
  PTP_PORT_NETWORK_AUTO_UDP = 4,
} ptp_port_network_layer;
struct ptp_clock_identity {
  unsigned char id[8];
};
struct ptp_config {
  struct ptp_clock_identity clock_identity;
  uint8_t domain_number;
  int8_t request_message_log_interval;
  enum ptp_port_delay_mechanism delay_mechanism;
  enum ptp_transport_type transport;
};

extern struct time_point_t timeMonotonicRaw(void);

// Get the different clocks' time corresponding to the raw monotonic time.
extern struct time_point_t ptpTimeMonotonicNow(void);
extern struct time_point_t ptpTimeMonotonic(struct time_point_t raw);
extern struct time_point_t ptpTimeTai(struct time_point_t raw);

extern void ptpInit(struct ptp_config config);

extern struct time_point_t timeAddMod(struct time_point_t start,
                                      struct time_duration_t duration);
extern struct time_duration_t timeSubtractMod(struct time_point_t a,
                                              struct time_point_t b);
/// Find the difference between 2 instants in ns.  The inputs are treated as
/// modulo 2**48 seconds.  Subtracting 0 seconds from 281 474 976 710 655
/// seconds gives 1 second.  The difference is written to the pointer.  The
/// pointer must not be null.  The result of the comparison is returned.
/// Negative means the difference is less than the lower limit.  0 means the
/// difference is inclusively between the lower limit and the upper limit.
/// Positive means the difference is more than the upper limit.
extern int timeSubtractModCheckedNsS32(struct time_point_t a,
                                       struct time_point_t b,
                                       int32_t result_limit_low_ns,
                                       int32_t result_limit_high_ns,
                                       int32_t* difference_ns);
extern int64_t timeSubtractModSaturatingNs(struct time_point_t a,
                                           struct time_point_t b);
extern struct time_duration_t timeDurationFromNs(int64_t ns);
extern struct time_duration_t timeDurationAdd(struct time_duration_t a,
                                              struct time_duration_t b);

#ifdef __cplusplus
}
#endif
