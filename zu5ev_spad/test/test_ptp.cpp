#include <gtest/gtest.h>

#include <algorithm>
#include <array>
#include <cassert>
#include <chrono>
#include <cstddef>
#include <cstdint>
#include <cstring>
#include <functional>
#include <memory>
#include <optional>
#include <print>
#include <random>
#include <ratio>
#include <span>
#include <variant>
#include <vector>

#include "../vitis/spad-app/src/ptp/message.h"
#include "firmware_time.h"
#include "network.h"
#include "number_utilities.h"
#include "processor.h"
#include "random.h"
#include "task_queue.h"

using namespace std;

struct task {
  // The counter increments every time the task is scheduled to run.  Jobs which
  // were scheduled before the most recent removal will not run.
  uint64_t freshness;
  void* ctx;
  void (*entry)(void*);
  bool scheduled;
};

// The state of a slave's socket.
struct udp_pcb {
  uint16_t port;
  uint8_t outgoing_ttl;
  void (*recv)(void* arg, struct udp_pcb* pcb, struct pbuf* p,
               const struct ip4_addr* addr, uint16_t port);
};

struct pbuf {
  time_point_t timestamp;
  span<const byte> data;
};

namespace {
template <class... Ts>
struct overload : Ts... {
  using Ts::operator()...;
};
// A packet sent by the device under test.
struct packet_from_slave_t {
  vector<uint8_t> data;
  uint32_t identity;
  struct l2_metadata {
    // In host byte order.
    uint16_t type;
    array<uint8_t, 6> destination;
  };
  struct udp_metadata {
    // In host byte order.
    uint32_t destination_address;
    // In host byte order.
    uint16_t source_port, destination_port;
    uint8_t ttl;
  };
  variant<l2_metadata, udp_metadata> metadata;
  void (*callback)(uint32_t, time_point_t);
};
ostream& operator<<(ostream& fh, const packet_from_slave_t& packet);

vector<packet_from_slave_t> packets_from_slave;
class run_test;
run_test* active_test;
uint32_t jump_report_count;

class run_test {
 public:
  using duration_t = chrono::duration<int64_t, ratio<1, 1'000'000'000>>;

 protected:
  struct future_job_t {
    duration_t at;
    function<void()> run;
    auto operator<=>(const future_job_t& b) const { return b.at <=> at; }
    bool operator==([[maybe_unused]] const future_job_t& b) const {
      return false;
    }
  };

  static time_point_t addTimePointDuration(time_point_t start,
                                           duration_t duration) {
    auto duration_parts = utilS64DivMod(duration.count(), 1'000'000'000);
    return timeAddMod(
        start, {.s = duration_parts.quot, .ns = (uint32_t)duration_parts.mod});
  }

 public:
  // The random number generator.  This field is at the top.  This way other
  // fields can be initialized using this one.
  mt19937_64 rng;

  // Indexed by the port number in the native byte order.  The extra level of
  // indirection is there because the API requires the task handle to have a
  // fixed address.
  unordered_map<uint16_t, unique_ptr<udp_pcb>> slave_sockets;
  struct master_config {
    // The function is called when a message is received, regardless of whether
    // the master is set up to respond to it.
    function<void(const packet_from_slave_t&)>
        receive_ethernet = [](const auto&) {},
        receive_udp = [](const auto&) {},
        receive_delay_req = [](const auto&) {},
        receive_pdelay_req = [](const auto&) {},
        receive_pdelay_resp = [](const auto&) {},
        receive_pdelay_resp_follow_up = [](const auto&) {};
    bool use_udp = false, send_announce = true, use_11_4_2_c_7_a = false,
         respond_to_delay_req = true, respond_to_pdelay_req = false,
         use_1_step = false;
    ptp_clock_identity clock_identity = {0xf6, 0x56, 0x8b, 0x56,
                                         0x64, 0xc8, 0x6f, 0x0c},
                       grand_master_identity = {0x77, 0x94, 0x92, 0x44,
                                                0x4e, 0x50, 0xb2, 0x1c};
    uint16_t port_identity = 0x66e3,
             grand_master_offset_scaled_log_variance = 65535, steps_removed = 0;
    uint8_t grand_master_priority_1 = 248, domain_number = 0,
            grand_master_clock_class = 248, grand_master_clock_accuracy = 0xfe,
            grand_master_priority_2 = 248, time_source = 0xa0;
    duration_t link_delay = chrono::microseconds(1),
               start_delay = duration_t::zero(), offset = duration_t::zero(),
               // The max delay from receiving a link delay request to sending
               // the response.
        max_response_delay = chrono::milliseconds(10);
    // Create a master that the slave should switch away from once this one
    // shows up.
    [[nodiscard]] master_config worse() const {
      master_config copy = *this;
      copy.clock_identity.id[0]--;
      copy.grand_master_priority_1++;
      return copy;
    }
  };
  // The extra level of indirection is there because the API requires the task
  // handle to have a fixed address.
  vector<unique_ptr<task>> slave_tasks;
  double allowed_error_s = 1.0e-3;

 private:
  // Things that process a packet from the slave.  The function should return
  // true when the packet is not ignored.
  vector<function<bool(const packet_from_slave_t&)>> listening;
  // The time past since the start of the test.  In the same rate as the master
  // clock.
  duration_t since_start_master{0};
  // The duration at which messages are sent.
  static constexpr duration_t announce_duration_master =
                                  chrono::round<duration_t>(chrono::seconds(2)),
                              max_processing_delay = chrono::round<duration_t>(
                                  chrono::duration<double>(10.0e-3)),
                              sync_duration_master =
                                  chrono::round<duration_t>(chrono::seconds(1)),
                              pdelay_req_duration_master =
                                  chrono::round<duration_t>(chrono::seconds(1));
  // The number of packets sent by the slave so far.  Used to tell whether or
  // not the slave has sent a new packet.
  size_t slave_sent_packet_count = 0;
  // The error of the slave's clock.  For example, 1.0e-9 means that the slave's
  // raw monotonic clock is 1 ppb faster than the real time.
  const double slave_raw_error_rate;
  // Things that should run at a certain time.
  vector<future_job_t> future_jobs;
  // The time at the start.
  const time_point_t start_master;
  time_point_t start_slave;

 protected:
  void scheduleDelayResponse(const master_config& config, ptp_header header) {
    // Wait for the message to reach the master.
    addSingleFutureJob(config.link_delay, [=, this] {
      // Wait for the master to get to processing the request.
      addSingleFutureJobRandom(config.max_response_delay,
                               [=, this, time_received = masterTime(config)] {
                                 sendDelayResponse(config, header,
                                                   time_received);
                               });
    });
  }

  virtual void sendMessageImmediately(const master_config& config,
                                      span<const byte> data, bool is_event) {
    struct time_point_t time_raw = timeMonotonicRaw();
    if (config.use_udp) {
      auto sock = slave_sockets.find(is_event ? 319U : 320U);
      if (sock != slave_sockets.end() && sock->second->recv != nullptr) {
        pbuf buf{.timestamp = time_raw, .data = data};
        sock->second->recv(nullptr, &*sock->second, &buf, nullptr, 0);
      }
    } else {
      ASSERT_LE(data.size(), UINT16_MAX);
      ptp_l2_receive(data.data(), data.size(), time_raw);
    }
  }

  virtual void processDelayPacketFromSlave(const master_config& config,
                                           ptp_header header) {
    scheduleDelayResponse(config, header);
  }

  virtual time_point_t expectedSlaveTime() {
    return addTimePointDuration(start_master, since_start_master);
  }

  virtual time_point_t mangleMessageTimestamp(
      time_point_t original, [[maybe_unused]] uint8_t message_type) {
    return original;
  }

  // Schedule a thing to run after some delay.  The delay is measured with the
  // master clock.
  void addSingleFutureJob(duration_t delay_master,
                          const function<void()>& job) {
    future_jobs.emplace_back(since_start_master + delay_master, job);
    ranges::push_heap(future_jobs);
  }

  // Schedule a thing to run periodically.  The interval is measured with the
  // master clock.
  void addPeriodicFutureJob(duration_t interval_master,
                            function<void()>&& job) {
    addSingleFutureJobRandom(interval_master, [=, this] {
      callAndRescheduleJob(interval_master, job);
    });
  }

 private:
  time_point_t masterTime(const master_config& config) {
    return addTimePointDuration(start_master,
                                since_start_master + config.offset);
  }

  void sendPdelayReq(const master_config& config, uint16_t sequence_id) {
    ptp_pdelay_req_message message = {
        .header = messageHeader(config, sizeof(message),
                                PTP_MESSAGE_TYPE_PDELAY_REQ, sequence_id),
        .origin_timestamp = encodedTime(masterTime(config)),
        .reserved{}};
    sendMessage(config, &message, sizeof(message), true);
    addSingleFutureJob(pdelay_req_duration_master,
                       [=, this] { sendPdelayReq(config, sequence_id + 1U); });
  }

  void sendSyncFollowUp(const master_config& config, uint16_t sequence_id,
                        ptp_message_timestamp timestamp) {
    ptp_sync_message message{
        .header = messageHeader(config, sizeof(message),
                                PTP_MESSAGE_TYPE_FOLLOW_UP, sequence_id),
        .origin_timestamp = timestamp};
    sendMessage(config, &message, sizeof(message), false);
  }

  // Returns true when the packet is accepted by the server.
  [[nodiscard]] bool processPacketFromSlave(const master_config& config,
                                            const packet_from_slave_t& packet) {
    (holds_alternative<packet_from_slave_t::udp_metadata>(packet.metadata)
         ? config.receive_udp
         : config.receive_ethernet)(packet);
    optional<ptp_header> header = validateMessageFromSlave(config, packet);
    if (!header.has_value()) {
      return false;
    }
    switch (header->major_sdo_id_message_type) {
      case PTP_MESSAGE_TYPE_DELAY_REQ:
        config.receive_delay_req(packet);
        if (config.respond_to_delay_req) {
          processDelayPacketFromSlave(config, *header);
        }
        break;
      case PTP_MESSAGE_TYPE_PDELAY_REQ:
        config.receive_pdelay_req(packet);
        if (config.respond_to_pdelay_req) {
          processDelayPacketFromSlave(config, *header);
        }
        break;
      case PTP_MESSAGE_TYPE_PDELAY_RESP:
        config.receive_pdelay_resp(packet);
        break;
      case PTP_MESSAGE_TYPE_PDELAY_RESP_FOLLOW_UP:
        config.receive_pdelay_resp_follow_up(packet);
        break;
      default:
        return false;
    }
    return true;
  }

  void sendAnnounce(const master_config& config, uint16_t sequence_id) {
    ptp_announce_message message = {
        .header =
            messageHeader(config, sizeof(message), PTP_MESSAGE_TYPE_ANNOUNCE,
                          sequence_id, 0, PTP_TIMESCALE),
        .origin_timestamp{},
        .current_utc_offset = 0,
        .reserved = 0,
        .grandmaster{
            .grandmaster_priority1 = config.grand_master_priority_1,
            .grandmaster_clock_quality{
                .clock_class = config.grand_master_clock_class,
                .clock_accuracy = config.grand_master_clock_accuracy,
                .offset_scaled_log_variance = 0},
            .grandmaster_priority2 = config.grand_master_priority_2,
            .grandmaster_identity = config.grand_master_identity,
        },
        .step_removed = 0,
        .time_source = config.time_source};
    utilStore8Beu16(37, &message.current_utc_offset);
    utilStore8Beu16(config.grand_master_offset_scaled_log_variance,
                    &message.grandmaster.grandmaster_clock_quality
                         .offset_scaled_log_variance);
    utilStore8Beu16(config.steps_removed, &message.step_removed);
    sendMessage(config, &message, sizeof(message), false);
    addSingleFutureJob(announce_duration_master,
                       [=, this] { sendAnnounce(config, sequence_id + 1U); });
  }

  void sendDelayResponse(const master_config& config, ptp_header header,
                         time_point_t time_received) {
    bool pdelay =
        header.major_sdo_id_message_type == PTP_MESSAGE_TYPE_PDELAY_REQ;
    ptp_delay_resp_message first_message{
        .header = messageHeader(
            config, sizeof(first_message),
            pdelay ? PTP_MESSAGE_TYPE_PDELAY_RESP : PTP_MESSAGE_TYPE_DELAY_RESP,
            utilLoad8Beu16(&header.sequence_id),
            pdelay && !config.use_1_step ? TWO_STEP : 0U),
        .receive_timestamp =
            !pdelay || (!config.use_1_step && !config.use_11_4_2_c_7_a)
                ? encodedTime(mangleMessageTimestamp(
                      time_received, PTP_MESSAGE_TYPE_DELAY_RESP))
                : ptp_message_timestamp{},
        .requesting_port_identity = header.source_port_identity};
    auto time_responded = masterTime(config);
    int64_t correction =
        utilLoad8Bes64(&header.correction_field) +
        (0x10000 * timeSubtractModSaturatingNs(time_responded, time_received));
    if (!pdelay) {
      first_message.header.correction_field = header.correction_field;
    } else if (config.use_1_step) {
      utilStore8Beu64(correction, &first_message.header.correction_field);
    } else {
      ptp_pdelay_resp_follow_up_message follow_up_message{
          .header = messageHeader(config, sizeof(follow_up_message),
                                  PTP_MESSAGE_TYPE_PDELAY_RESP_FOLLOW_UP,
                                  utilLoad8Beu16(&header.sequence_id)),
          .precise_receive_timestamp =
              config.use_11_4_2_c_7_a
                  ? ptp_message_timestamp{}
                  : encodedTime(mangleMessageTimestamp(
                        time_responded,
                        PTP_MESSAGE_TYPE_PDELAY_RESP_FOLLOW_UP)),
          .requesting_port_identity = header.source_port_identity};
      if (config.use_11_4_2_c_7_a) {
        utilStore8Beu64(correction, &follow_up_message.header.correction_field);
      }
      addSingleFutureJobRandom(config.max_response_delay, [=, this] {
        sendMessage(config, &follow_up_message, sizeof(follow_up_message),
                    false);
      });
    }
    sendMessage(config, &first_message, sizeof(first_message), pdelay);
  }

  [[nodiscard]] static ptp_message_timestamp encodedTime(time_point_t time) {
    ptp_message_timestamp result{};
    utilStore8Beu32(time.ns, &result.nanoseconds);
    utilStore8Beu16((uint16_t)(time.s >> 32), &result.second_higher16b);
    utilStore8Beu32((uint32_t)time.s, &result.second_lower32b);
    return result;
  }

  void sendMessage(const master_config& config, const void* message, size_t len,
                   bool is_event) {
    ASSERT_GE(len, sizeof(ptp_header));
    ASSERT_LE(len, UINT16_MAX);
    vector<byte> copy(static_cast<const byte*>(message),
                      static_cast<const byte*>(message) + len);
    utilStore8Beu16(
        (uint16_t)len,
        &reinterpret_cast<ptp_header*>(copy.data())->message_length);
    if (config.start_delay <= since_start_master) {
      addSingleFutureJob(config.link_delay, [=, this] {
        sendMessageImmediately(config, copy, is_event);
      });
    }
  }

  [[nodiscard]] static ptp_header messageHeader(
      const master_config& config, size_t message_length, uint8_t message_type,
      uint16_t sequence_id = 0, uint8_t flags_0 = 0, uint8_t flags_1 = 0) {
    assert(message_length < UINT16_MAX);
    ptp_header result{
        .major_sdo_id_message_type = message_type,
        .version = PTP_MAJOR_VERSION,
        .message_length = 0,
        .domain_number = config.domain_number,
        .minor_sdo_id = 0,
        .flag_field{flags_0, flags_1},
        .correction_field = 0,
        .message_type_specific = 0,
        .source_port_identity{.clock_identity = config.clock_identity},
        .sequence_id = 0,
        .control = 0,
        .log_message_interval = 0};
    utilStore8Beu16(config.port_identity,
                    &result.source_port_identity.port_number);
    utilStore8Beu16((uint16_t)message_length, &result.message_length);
    utilStore8Beu16(sequence_id, &result.sequence_id);
    return result;
  }

  void sendSync(const master_config& config, uint16_t sequence_id) {
    ptp_sync_message message = {
        .header = messageHeader(config, sizeof(message), PTP_MESSAGE_TYPE_SYNC,
                                sequence_id, TWO_STEP),
        .origin_timestamp{},
    };
    auto timestamp = encodedTime(
        mangleMessageTimestamp(masterTime(config), PTP_MESSAGE_TYPE_SYNC));
    if (config.use_1_step) {
      message.header.flag_field[0] = 0U;
      message.origin_timestamp = timestamp;
    }
    sendMessage(config, &message, sizeof(message), true);
    if (!config.use_1_step) {
      addSingleFutureJobRandom(
          chrono::round<duration_t>(chrono::milliseconds(1)),
          [=, this] { sendSyncFollowUp(config, sequence_id, timestamp); });
    }
    addSingleFutureJob(sync_duration_master,
                       [=, this] { sendSync(config, sequence_id + 1U); });
  }

  [[nodiscard]] time_point_t randomStartTime() {
    time_point_t result{};
    result.s = uniform_int_distribution<uint64_t>(0, 0x1'0000'0000'0000)(rng);
    result.ns = uniform_int_distribution<uint32_t>(0, 1'000'000'000)(rng);
    return result;
  }

  void callAndRescheduleJob(duration_t interval_master,
                            const function<void()>& job) {
    job();
    addSingleFutureJob(interval_master, [=, this] {
      callAndRescheduleJob(interval_master, job);
    });
  }

  [[nodiscard]] static optional<ptp_header> validateMessageFromSlave(
      const master_config& config, const packet_from_slave_t& packet) {
    if (packet.data.size() < sizeof(ptp_header)) {
      return {};
    }
    const auto* header =
        reinterpret_cast<const ptp_header*>(packet.data.data());
    if (!(header->version == PTP_MAJOR_VERSION &&
          packet.data.size() == utilLoad8Beu16(&header->message_length) &&
          (((header->major_sdo_id_message_type == PTP_MESSAGE_TYPE_PDELAY_REQ ||
             header->major_sdo_id_message_type ==
                 PTP_MESSAGE_TYPE_PDELAY_RESP ||
             header->major_sdo_id_message_type ==
                 PTP_MESSAGE_TYPE_PDELAY_RESP_FOLLOW_UP) &&
            packet.data.size() == 54U) ||
           (header->major_sdo_id_message_type == PTP_MESSAGE_TYPE_DELAY_REQ &&
            packet.data.size() == 44U)) &&
          visit(
              overload{[=](const packet_from_slave_t::udp_metadata& metadata) {
                         return config.use_udp &&
                                metadata.destination_port == 319 &&
                                metadata.destination_address ==
                                    (header->major_sdo_id_message_type ==
                                             PTP_MESSAGE_TYPE_PDELAY_REQ
                                         ? 0xe000006bU
                                         : 0xe0000181U);
                       },
                       [=](const packet_from_slave_t::l2_metadata& metadata) {
                         return !config.use_udp && metadata.type == 0x88f7U;
                       }},
              packet.metadata))) {
      return {};
    }
    return *header;
  }

  // Schedule a thing to run after a random delay.
  void addSingleFutureJobRandom(duration_t delay_max_master,
                                const function<void()>& job) {
    addSingleFutureJob(duration_t(uniform_int_distribution<int64_t>(
                           0, delay_max_master.count())(rng)),
                       job);
  }

 public:
  /// Used when the slave binds to a port.  The port number is in the native
  /// byte order.
  udp_pcb* createSlaveSocket(uint16_t port,
                             void (*recv)(void*, struct udp_pcb*,
                                          struct pbuf* p,
                                          const struct ip4_addr*, uint16_t)) {
    auto [socket, first_bind] =
        slave_sockets.try_emplace(port, make_unique<udp_pcb>(port, 64U, recv));
    EXPECT_TRUE(first_bind) << "the port should be bound to once " << port;
    return &*socket->second;
  }

  /// Change the slave's raw monotonic clock by this amount.  The slave's events
  /// will not run in the duration.
  void advanceSlaveS(double advance_s) {
    start_slave = addTimePointDuration(
        start_slave,
        chrono::round<duration_t>(chrono::duration<double>(advance_s)));
  }

  // There is a pointer in a global variable.  The data cannot be moved.
  run_test(run_test&&) = delete;

  void checkSlave() {
    time_point_t reported = ptpTimeTai(timeMonotonicRaw());
    time_point_t target = expectedSlaveTime();
    double difference_s =
        (1.0e-9 * static_cast<double>(static_cast<int32_t>(reported.ns) -
                                      static_cast<int32_t>(target.ns))) +
        (0x1.0p-16 * static_cast<double>(
                         static_cast<int64_t>((reported.s - target.s) << 16)));
    EXPECT_LT(fabs(difference_s), allowed_error_s);
  }

  duration_t getSinceStartMaster() { return since_start_master; }

  // Add a job to be run after some duration measured by the slave's raw
  // monotonic clock.
  void addSlaveJob(function<void()>&& job, chrono::duration<double> after) {
    addSingleFutureJob(
        chrono::round<duration_t>(after / (1.0 + slave_raw_error_rate)), job);
  }

  ~run_test() { active_test = nullptr; }

  run_test(ptp_config config = {}, double slave_raw_error_rate = 0.0)
      : rng([] {
          auto seed = random_device{}();
          println(cerr, "PTP test using seed: {}", seed);
          return seed;
        }()),
        slave_raw_error_rate(slave_raw_error_rate),
        start_master(randomStartTime()),
        start_slave(randomStartTime()) {
    assert(active_test == nullptr);
    active_test = this;
    jump_report_count = 0;
    packets_from_slave = {};
    randomSetup(static_cast<uint32_t>(rng()));
    ptpInit(config);
  }

  void run(duration_t duration_master = chrono::hours(1)) {
    duration_t end = since_start_master + duration_master;
    while (!future_jobs.empty() && future_jobs.front().at < end) {
      ranges::pop_heap(future_jobs);
      future_job_t next_job = future_jobs.back();
      future_jobs.pop_back();
      assert(next_job.at >= since_start_master);
      since_start_master = next_job.at;
      next_job.run();
      // Process packets sent by the slave.
      for (; packets_from_slave.size() > slave_sent_packet_count;
           slave_sent_packet_count++) {
        addSingleFutureJobRandom(
            max_processing_delay,
            [packet = packets_from_slave[slave_sent_packet_count], this] {
              bool accepted = false;
              for (const auto& process : listening) {
                accepted = process(packet) || accepted;
              }
              EXPECT_TRUE(accepted) << packet;
              if (auto callback = packet.callback; callback != nullptr) {
                addSingleFutureJobRandom(
                    max_processing_delay, [=, time_sent = timeMonotonicRaw()] {
                      callback(packet.identity, {time_sent});
                    });
              }
            });
      }
    }
    since_start_master = end;
    checkSlave();
  }

  [[nodiscard]] time_point_t slaveRawClock() const {
    return addTimePointDuration(
        start_slave,
        since_start_master + chrono::round<duration_t>(since_start_master *
                                                       slave_raw_error_rate));
  }

  // When `used_expected` is true, the slave is expected to synchronize to this
  // master clock.
  void addMasterClock(master_config config, bool used_expected = true) {
    if (used_expected) {
      config.offset = duration_t(0);
    } else {
      // The other parts of the program expects that the slave have no offset.
      // The slave is not expected to synchronize to this new master clock. This
      // new master clock has an offset added.  If the slave synchronizes to it,
      // other parts of the program will find a problem.  The offset only needs
      // to be more than the error that is allowed.
      config.offset = duration_t(
          uniform_int_distribution{-1'000'000'000, 1'000'000'000}(rng));
    }
    listening.emplace_back(
        [=, this](const packet_from_slave_t& packet) -> bool {
          return processPacketFromSlave(config, packet);
        });
    addSingleFutureJobRandom(sync_duration_master, [=, this] {
      sendSync(config, static_cast<uint16_t>(rng()));
    });
    addSingleFutureJobRandom(pdelay_req_duration_master, [=, this] {
      sendPdelayReq(config, static_cast<uint16_t>(rng()));
    });
    if (config.send_announce) {
      addSingleFutureJobRandom(announce_duration_master, [=, this] {
        sendAnnounce(config, static_cast<uint16_t>(rng()));
      });
    }
  }
};

class stop_packets_from_master : public run_test {
  void sendMessageImmediately(const master_config& config,
                              std::span<const byte> data,
                              bool is_event) override {
    if (!stopped) {
      run_test::sendMessageImmediately(config, data, is_event);
    }
  }

 public:
  bool stopped = false;
};

class send_bad_delay_response : public run_test {
  void processDelayPacketFromSlave(const master_config& config,
                                   ptp_header header) override {
    if (rng() % 2U != 0U) {
      // compose an invalid response message with invalid sequence id
      header.sequence_id = (rng() % 2U != 0U) ? header.sequence_id + 1U
                                              : header.sequence_id - 1U;
      header.correction_field += 1'000'000'000;
    }
    scheduleDelayResponse(config, header);
  }
};

void savePacketFromSlave(
    const void* data, size_t len,
    variant<packet_from_slave_t::l2_metadata, packet_from_slave_t::udp_metadata>
        metadata,
    void (*callback)(uint32_t, time_point_t), uint32_t identity) {
  packets_from_slave.emplace_back(
      vector(static_cast<const uint8_t*>(data),
             static_cast<const uint8_t*>(data) + len),
      identity, metadata, callback);
}

const ptp_header* lastPacketFromSlave() {
  assert(!packets_from_slave.empty());
  const auto& sent = packets_from_slave.back();
  assert(sent.data.size() >= sizeof(ptp_header));
  return reinterpret_cast<const ptp_header*>(sent.data.data());
}

ostream& operator<<(ostream& fh, const packet_from_slave_t& packet) {
  visit(overload{[&](const packet_from_slave_t::udp_metadata& metadata) {
                   print(fh,
                         "udp destination {:d}.{:d}.{:d}.{:d} source port {} "
                         "destination port {} ttl {}",
                         metadata.destination_address >> 24,
                         0xffU & (metadata.destination_address >> 16),
                         0xffU & (metadata.destination_address >> 8),
                         0xffU & metadata.destination_address,
                         metadata.source_port, metadata.destination_port,
                         metadata.ttl);
                 },
                 [&](const packet_from_slave_t::l2_metadata& metadata) {
                   print(fh,
                         "ethernet type {:04x} destination "
                         "{:02x}:{:02x}:{:02x}:{:02x}:{:02x}:{:02x}",
                         metadata.type, metadata.destination[0],
                         metadata.destination[1], metadata.destination[2],
                         metadata.destination[3], metadata.destination[4],
                         metadata.destination[5]);
                 }},
        packet.metadata);
  print(fh, " size {} data", packet.data.size());
  for (uint8_t ch : packet.data) {
    print(fh, " {:02x}", ch);
  }
  return fh;
}

TEST(PtpClockDrift, PerfectSlave) {
  run_test test;
  test.addMasterClock({});
  test.run();
}

TEST(PtpClockDrift, SlaveTimestampDrift) {
  run_test test;
  test.addMasterClock({});
  test.run();
  test.advanceSlaveS(10.0);
  test.run(std::chrono::seconds(15));
}

TEST(PtpClockDrift, FasterSlave) {
  run_test test({}, 1.0e-4);
  test.addMasterClock({});
  test.run();
}

TEST(PtpClockDrift, SlowerSlave) {
  run_test test({}, -1.0e-4);
  test.addMasterClock({});
  test.run();
}

TEST(PtpConfig, ClockId) {
  const ptp_clock_identity clock_id_cfg{2, 0, 2, 3, 2, 0, 2, 3};
  run_test test({.clock_identity = clock_id_cfg});
  test.addMasterClock({});
  test.run();
  EXPECT_EQ(memcmp(&lastPacketFromSlave()->source_port_identity.clock_identity,
                   &clock_id_cfg, 8),
            0);
}

TEST(PtpConfig, DomainNumber) {
  const uint8_t domain_number_cfg = 24;
  const uint8_t domain_number_cfg_invalid = 135;
  // config the domain number as a normal value
  {
    run_test test({.domain_number = domain_number_cfg});
    test.addMasterClock({.domain_number = domain_number_cfg});
    test.run();
  }
  // wait for the new sent out pdelay_req message
  uint8_t domain_number_sent_out = lastPacketFromSlave()->domain_number;

  EXPECT_EQ(domain_number_sent_out, domain_number_cfg);

  // invalid domain number
  {
    run_test test({.domain_number = domain_number_cfg_invalid});
    test.addMasterClock({});
    test.addMasterClock({.domain_number = domain_number_cfg});
    test.run();
  }
  domain_number_sent_out = lastPacketFromSlave()->domain_number;
  EXPECT_EQ(domain_number_sent_out, 0U);
}

TEST(PtpConfig, RequestMessageLogInterval) {
  auto check_packet_frequency =
      [](ptp_port_delay_mechanism delay_mechanism, int8_t config_log_interval,
         chrono::duration<double> expected_interval_min,
         chrono::duration<double> expected_interval_max) {
        uint32_t request_count = 0;
        optional<run_test::duration_t> previous_request_at;
        run_test::duration_t min_interval(INT64_MAX);
        run_test::duration_t max_interval(INT64_MIN);
        run_test test({.request_message_log_interval = config_log_interval,
                       .delay_mechanism = delay_mechanism});
        auto new_request = [&](const packet_from_slave_t&) {
          request_count++;
          auto new_time = test.getSinceStartMaster();
          if (previous_request_at) {
            min_interval = min(new_time - *previous_request_at, min_interval);
            max_interval = max(new_time - *previous_request_at, max_interval);
          }
          previous_request_at = new_time;
        };
        test.addMasterClock(
            {.receive_ethernet = new_request, .respond_to_pdelay_req = true});
        test.run(std::chrono::round<run_test::duration_t>(
            1000.0 * 0.5 * (expected_interval_min + expected_interval_max)));
        EXPECT_LE(max_interval, 1.25 * expected_interval_max);
        EXPECT_GE(max_interval, 0.8 * expected_interval_max);
        EXPECT_LE(min_interval,
                  expected_interval_min + 0.16 * expected_interval_max);
        EXPECT_GE(min_interval,
                  expected_interval_min - 0.16 * expected_interval_max);
        EXPECT_LE(request_count, 1250U);
        EXPECT_GE(request_count, 800U);
      };

  // log_interval = 0
  check_packet_frequency(PTP_PORT_DELAY_MECHANISM_E2E, 0, 0.0ms, 2.0s);
  check_packet_frequency(PTP_PORT_DELAY_MECHANISM_P2P, 0, 100.0ms, 2.0s);

  // log_interval = -3
  check_packet_frequency(PTP_PORT_DELAY_MECHANISM_E2E, -3, 0.0ms, 250.0ms);
  check_packet_frequency(PTP_PORT_DELAY_MECHANISM_P2P, -3, 100.0ms, 250.0ms);

  // log_interval = 3
  check_packet_frequency(PTP_PORT_DELAY_MECHANISM_E2E, 3, 0.0ms, 16.0s);
  check_packet_frequency(PTP_PORT_DELAY_MECHANISM_P2P, 3, 100.0ms, 16.0s);
}

TEST(PtpConfig, DelayMechanism) {
  uint32_t delay_req_count;
  uint32_t pdelay_req_count;
  auto run = [&](ptp_port_delay_mechanism config) {
    delay_req_count = pdelay_req_count = 0;
    run_test test({.delay_mechanism = config});
    test.addMasterClock(
        {.receive_delay_req = [&](const auto&) { delay_req_count++; },
         .receive_pdelay_req = [&](const auto&) { pdelay_req_count++; },
         .respond_to_pdelay_req = true});
    test.run();
  };

  run(PTP_PORT_DELAY_MECHANISM_UNDEFINED);
  EXPECT_GT(delay_req_count, 0U);
  EXPECT_GT(pdelay_req_count, 0U);

  /**
   * configure the delay mechanism to p2p mode
   */
  run(PTP_PORT_DELAY_MECHANISM_P2P);
  EXPECT_EQ(delay_req_count, 0U);
  EXPECT_GT(pdelay_req_count, 0U);

  /**
   * configure the delay mechanism to e2e mode
   */
  run(PTP_PORT_DELAY_MECHANISM_E2E);
  EXPECT_GT(delay_req_count, 0U);
  EXPECT_EQ(pdelay_req_count, 0U);
}

TEST(PtpConfig, NetworkLayer) {
  uint32_t ethernet_count = 0;
  uint32_t udp_count = 0;
  /**
   * configure the network layer to Ethernet layer
   */
  run_test test({.transport = PTP_PORT_NETWORK_CONFIG_L2});
  test.addMasterClock(
      {.receive_ethernet = [&](const auto&) { ethernet_count++; },
       .receive_udp = [&](const auto&) { udp_count++; }});
  test.run();
  EXPECT_GT(ethernet_count, 0U);
  EXPECT_EQ(udp_count, 0U);
}

TEST(PtpConfig, NetworkLayerAuto) {
  // Simulate 2 masters from different transport layers.  The better master only
  // starts sending packets after some time.
  auto test_switching_master = [](
                                   // The first master to show up uses UDP.
                                   bool first_uses_udp,
                                   // The slave is expected to synchronize to
                                   // the first master to show up.
                                   bool first_used,
                                   ptp_transport_type transport) {
    run_test test({.transport = transport});
    test.addMasterClock(
        run_test::master_config{.use_udp = first_uses_udp}.worse(), first_used);
    test.addMasterClock({.use_udp = !first_uses_udp, .start_delay = 1min},
                        !first_used);
    test.run();
  };

  // The default configuration should work with both transports.  When a better
  // master shows up from the other source, the slave should switch.
  test_switching_master(false, false, PTP_PORT_NETWORK_AUTO_UNKNOWN);
  test_switching_master(true, false, PTP_PORT_NETWORK_AUTO_UNKNOWN);

  // When configured to use a specific transport, the slave should not switch to
  // the wrong transport even if a better master shows up from the other one.
  test_switching_master(false, true, PTP_PORT_NETWORK_CONFIG_L2);
  test_switching_master(true, true, PTP_PORT_NETWORK_CONFIG_UDP);
}

TEST(PtpConfig, RespondToPdelayReq) {
  uint32_t response_count = 0;
  run_test test;
  test.addMasterClock(
      {.receive_pdelay_resp = [&](const auto&) { response_count++; }});
  test.run();
  // The slave should not respond to pdelay_req messages.
  EXPECT_EQ(response_count, 0U);
}

TEST(PtpDelayMechanism, E2eOneStep) {
  run_test test;
  test.addMasterClock({.use_1_step = true});
  test.run();
}

TEST(PtpDelayMechanism, E2eTwoStep) {
  run_test test;
  test.addMasterClock({});
  test.run();
}

TEST(PtpDelayMechanism, P2pOneStep) {
  run_test test;
  test.addMasterClock({
      .respond_to_delay_req = false,
      .respond_to_pdelay_req = true,
      .use_1_step = true,
  });
  test.run();
}

TEST(PtpDelayMechanism, P2pTwoStepOptionA) {
  run_test test;
  test.addMasterClock({.use_11_4_2_c_7_a = true,
                       .respond_to_delay_req = false,
                       .respond_to_pdelay_req = true});
  test.run();
}

TEST(PtpDelayMechanism, P2pTwoStepOptionB) {
  {
    run_test test;
    test.addMasterClock(
        {.respond_to_delay_req = false, .respond_to_pdelay_req = true});
    test.run();
  }
  {
    run_test test({}, 1.0e-3);
    test.addMasterClock(
        {.respond_to_delay_req = false, .respond_to_pdelay_req = true});
    test.run();
  }
}

TEST(PtpDelayMechanism, Automatic) {
  // By default, the slave should switch the delay mechanism automatically.
  {
    run_test test;
    // The second master to be connected uses a different delay mechanism from
    // the first.
    test.addMasterClock({.respond_to_delay_req = false,
                         .respond_to_pdelay_req = true,
                         .start_delay = 1min});
    // The first master to be connected is worse.  The slave should switch away
    // from it once the other master is connected.  The 2 masters have different
    // link delays.  So the slave's time being correct likely means that it uses
    // the correct link delay.
    test.addMasterClock(run_test::master_config{.link_delay = 10ms}.worse(),
                        false);
    test.run();
  }
  {
    run_test test;
    test.addMasterClock({.link_delay = 10ms, .start_delay = 1min});
    test.addMasterClock(
        run_test::master_config{
            .respond_to_delay_req = false,
            .respond_to_pdelay_req = true,
        }
            .worse(),
        false);
    test.run();
  }
}

TEST(PtpFailSafe, ClockStateOneStep) {
  /**
   * Generate PTP messages for testing
   */
  stop_packets_from_master test;
  test.addMasterClock({.use_1_step = true});
  test.run();

  // set the system_time to 10min later, check the time
  test.stopped = true;
  test.run(10min);
}

TEST(PtpFailSafe, ClockStateTwoStep) {
  /**
   * Generate PTP messages for testing
   */
  stop_packets_from_master test;
  test.addMasterClock({});
  test.run();

  test.stopped = true;
  test.run(10min);
}

TEST(PtpSecurity, ParentPortIdentity) {
  {
    run_test test;
    test.addMasterClock({.clock_identity{3, 2, 1, 3, 2, 1, 3, 2}});
    test.addMasterClock(
        {.send_announce = false, .clock_identity{6, 5, 4, 6, 5, 4, 6, 5}},
        false);
    test.run();
  }
  {
    // With no announce message, the time should not be synchronized.
    class : public run_test {
      time_point_t expectedSlaveTime() override { return slaveRawClock(); }
    } test;
    test.addMasterClock({.send_announce = false});
    test.run();
  }
}

TEST(PtpSecurity, SequenceNumberP2p) {
  send_bad_delay_response test;
  test.addMasterClock(
      {.respond_to_delay_req = false, .respond_to_pdelay_req = true});
  test.run();
}

TEST(PtpSecurity, SequenceNumberE2e) {
  send_bad_delay_response test;
  test.addMasterClock({.respond_to_pdelay_req = false});
  test.run();
}

TEST(PtpSync, ApiUsage) {
  /**
   * Test PTP API for sync & follow-up messages
   */
  run_test test;
  test.addMasterClock({});
  test.run();
  EXPECT_EQ(0, jump_report_count);
}

TEST(PtpSync, Jump) {
  // Add jitter to the time given by the master.
  class test_with_jitter : public run_test {
    optional<time_duration_t> real_minus_monotonic;
    optional<time_point_t> previous_slave_time_monotonic,
        previous_slave_time_tai;
    const int64_t max_jitter_ns;
    time_point_t mangleMessageTimestamp(
        time_point_t original, [[maybe_unused]] uint8_t message_type) override {
      return addTimePointDuration(original,
                                  duration_t(uniform_int_distribution<int64_t>(
                                      -max_jitter_ns, max_jitter_ns)(rng)));
    }
    static void checkContinuity(optional<time_point_t>& previous_slave_time,
                                time_point_t new_slave_time) {
      if (previous_slave_time) {
        int64_t difference_ns =
            timeSubtractModSaturatingNs(new_slave_time, *previous_slave_time);
        // The master clock is jittery.  So we allow some error.
        // The implementation limits the max frequency error to ±2
        // parts per thousand.  In 100 μs, that is at most 400 ns.
        EXPECT_GE(difference_ns, 99'600);
        EXPECT_LE(difference_ns, 100'400);
      }
      previous_slave_time = new_slave_time;
    }

   public:
    test_with_jitter(double slave_raw_error_rate, double max_jitter_s,
                     bool test_tai)
        : run_test({}, slave_raw_error_rate),
          max_jitter_ns(lrint(1.0e9 * max_jitter_s)) {
      addPeriodicFutureJob(100us, [this] {
        checkContinuity(previous_slave_time_monotonic, ptpTimeMonotonicNow());
      });
      if (test_tai) {
        addSingleFutureJob(15s, [this] {
          addPeriodicFutureJob(100us, [this] {
            auto monotonic_raw = timeMonotonicRaw();
            auto monotonic_corrected = ptpTimeMonotonic(monotonic_raw);
            auto tai = ptpTimeTai(monotonic_raw);
            // Once synchronized, the offset between the real time and the
            // monotonic time should stay the same.
            auto real_offset = timeSubtractMod(tai, monotonic_corrected);
            if (real_minus_monotonic) {
              EXPECT_EQ(*real_minus_monotonic, real_offset);
            }
            real_minus_monotonic = real_offset;
            checkContinuity(previous_slave_time_tai, tai);
          });
        });
      }
      allowed_error_s = test_tai ? 1.0e-2 : INFINITY;
      addMasterClock({});
    }
    void run() {
      // This test has frequent events.  It runs slowly.  So it is not run for
      // as long as the other tests.
      run_test::run(1min);
    }
  };

  // When the master's time jumps around, the slave's monotonic time should be
  // continuous.
  test_with_jitter(-1.0e-3, 1.0, false).run();
  test_with_jitter(0, 1.0, false).run();
  test_with_jitter(1.0e-3, 1.0, false).run();

  // When the master's jitter is not large enough to make the slave detect
  // jumps, the slave's TAI output should be continuous.  The error allowed
  // below is 1 μs.  It is easy to see if the implementation has a problem as
  // long as the master's jitter is much more.  We chose ±4 ms.
  test_with_jitter(-1.0e-3, 4.0e-3, true).run();
  test_with_jitter(0.0, 4.0e-3, true).run();
  test_with_jitter(1.0e-3, 4.0e-3, true).run();
}

TEST(PtpSync, ApiUsageUdp) {
  /**
   * Test PTP API for sync & follow-up messages
   */
  {
    run_test test;
    test.addMasterClock({.use_udp = true});
    test.run();
  }

  // The default configuration should work with both sources.  When a better
  // master shows up from the other source, the slave should switch.
  auto test_switching_master = [](bool better_uses_udp) {
    run_test test;
    test.addMasterClock({.use_udp = better_uses_udp, .start_delay = 1min});
    test.addMasterClock(
        run_test::master_config{.use_udp = !better_uses_udp}.worse(), false);
    test.run();
  };
  test_switching_master(false);
  test_switching_master(true);
}

TEST(PtpSync, ShortMessage) {
  // Some messages sent by the server are truncated.  The program should still
  // synchronize using the messages that aren't truncated.
  class : public run_test {
    void sendMessageImmediately(const master_config& config,
                                span<const byte> data, bool is_event) override {
      size_t size = rng() % 2U != 0U
                        ? uniform_int_distribution<size_t>(0, data.size())(rng)
                        : data.size();
      // A smaller piece of memory is allocated.  The address sanitizer can
      // detect if the program reads memory that is not allocated.
      const vector<byte> copy(data.data(), data.data() + size);
      run_test::sendMessageImmediately(config, copy, is_event);
    }
  } test;
  test.addMasterClock({});
  test.run();
}

TEST(PtpSync, BmcSelection) {
  auto test = [](const run_test::master_config& better,
                 const run_test::master_config& worse) {
    run_test test;
    test.addMasterClock(better);
    test.addMasterClock(worse, false);
    test.run();
  };
  const run_test::master_config base{};
  auto different_identity = base;
  different_identity.clock_identity.id[1]++;

  auto changed = different_identity;
  changed.grand_master_priority_1--;
  test(changed, base);

  changed = different_identity;
  changed.grand_master_clock_accuracy--;
  test(changed, base);

  changed = different_identity;
  changed.grand_master_priority_1--;
  changed.grand_master_clock_accuracy++;
  test(changed, base);

  changed = different_identity;
  changed.grand_master_priority_1++;
  changed.grand_master_clock_accuracy--;
  test(base, changed);

  changed = different_identity;
  changed.steps_removed++;
  test(base, changed);
}
}  // namespace

uint64_t processorCycleCounter() {
  assert(active_test != nullptr);
  uint32_t low = active_test->rng();
  uint32_t high = active_test->rng();
  return low | (uint64_t)high << 32;
}

int udp_transmit_data_full(udp_pcb* sock, const void* data, size_t size,
                           uint32_t addr_host, uint16_t port_host,
                           void (*send_done)(uint32_t, time_point_t),
                           uint32_t identity) {
  assert(sock != nullptr);
  savePacketFromSlave(
      data, size,
      packet_from_slave_t::udp_metadata{.destination_address = addr_host,
                                        .source_port = sock->port,
                                        .destination_port = port_host,
                                        .ttl = sock->outgoing_ttl},
      send_done, identity);
  return 0;
}

int netif_transmit_data_full(uint8_t const destination[6], uint16_t type,
                             const void* data, size_t size,
                             void (*callback)(uint32_t, time_point_t),
                             uint32_t identity) {
  packet_from_slave_t::l2_metadata metadata{.type = type, .destination{}};
  memcpy(metadata.destination.data(), destination, metadata.destination.size());
  savePacketFromSlave(data, size, metadata, callback, identity);
  return 0;
}

uint8_t* udp_mcast_ttl(udp_pcb* sock) {
  assert(sock != nullptr);
  return &sock->outgoing_ttl;
}

udp_pcb* udp_socket(uint16_t local_port,
                    void (*recv)(void*, udp_pcb*, pbuf*, const ip4_addr*,
                                 uint16_t)) {
  assert(active_test != nullptr);
  return active_test->createSlaveSocket(local_port, recv);
}

uint8_t pbuf_free([[maybe_unused]] pbuf* buf) { return 0; }

incoming_packet_info incoming_pbuf_extract(const pbuf* buf) {
  return incoming_packet_info{
      .timestamp = buf->timestamp,
      .data = buf->data.data(),
      .size = buf->data.size(),
  };
}

task* task_queue_register_non_periodic(void (*entry)(void*), void* ctx) {
  assert(active_test);
  return &*active_test->slave_tasks.emplace_back(
      make_unique<task>(0, ctx, entry, false));
}
void task_queue_schedule_non_periodic(task* handle, unsigned millisec) {
  assert(active_test);
  assert(handle);
  handle->freshness++;
  handle->scheduled = true;
  active_test->addSlaveJob(
      [handle, freshness = handle->freshness] {
        if (handle->freshness == freshness) {
          handle->scheduled = false;
          handle->entry(handle->ctx);
        }
      },
      chrono::milliseconds(millisec));
}

bool task_queue_is_scheduled(const task* handle) {
  assert(handle);
  return handle->scheduled;
}

time_point_t timeMonotonicRaw(void) {
  assert(active_test);
  return active_test->slaveRawClock();
}
