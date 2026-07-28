// Standalone closed-loop simulation runner for sweeping the constant-speed
// profile loop gains.
//
// It reuses the REAL firmware controller (loop.c / motion_compute.c / plan.c,
// linked in) and the plant model taken verbatim from
// test/test_motion_compute.cpp.  The only difference from the gtest is that the
// two proportional gains (the 0.1 and 0.315 multipliers on plan.c:35-36) are
// injected at runtime through motion_compute_set_loop_gain_override(), so the
// UI can change them and re-run without recompiling.
//
// Input  (argv): <profile> <kp_mult> <speed_mult> <clock_offset_ns>
// Output (stdout): one JSON object with metrics and a down-sampled trajectory.

#include <algorithm>
#include <cmath>
#include <cstddef>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <vector>

extern "C" {
#include "motion_compute.h"
#include "motion_compute/motion_compute_internal.h"
}
#include "number_utilities.h"

using std::size_t;

// ---------------------------------------------------------------------------
// Dimensioned-quantity helper and plant model.  Copied from
// test/test_motion_compute.cpp so the physics here is identical to the gtest.
// ---------------------------------------------------------------------------
template <int POWER_s, int POWER_A, int POWER_kg, int POWER_m>
struct dimensioned {
  double count;
  template <int A, int B, int C, int D>
  [[nodiscard]] constexpr dimensioned<POWER_s - A, POWER_A - B, POWER_kg - C,
                                      POWER_m - D>
  operator/(dimensioned<A, B, C, D> o) const {
    return {count / o.count};
  }
  [[nodiscard]] constexpr bool signbit() const { return std::signbit(count); }
  [[nodiscard]] constexpr double expect_number() const
    requires(POWER_s == 0 && POWER_A == 0 && POWER_kg == 0 && POWER_m == 0)
  {
    return count;
  }
  [[nodiscard]] constexpr dimensioned operator+(dimensioned o) const {
    return {count + o.count};
  }
  [[nodiscard]] dimensioned maximum(dimensioned o) const {
    return {fmaximum(count, o.count)};
  }
  [[nodiscard]] constexpr dimensioned operator-(dimensioned o) const {
    return {count - o.count};
  }
  [[nodiscard]] constexpr dimensioned<-POWER_s, -POWER_A, -POWER_kg, -POWER_m>
  inverse() const {
    return {1.0 / count};
  }
  [[nodiscard]] constexpr dimensioned operator*(double d) const {
    return {count * d};
  }
  template <int A, int B, int C, int D>
  [[nodiscard]] constexpr dimensioned copysign(dimensioned<A, B, C, D> y) const {
    return {std::copysign(count, y.count)};
  }
  [[nodiscard]] constexpr dimensioned operator/(double d) const {
    return {count / d};
  }
  template <int A, int B, int C, int D>
  [[nodiscard]] constexpr dimensioned<POWER_s + A, POWER_A + B, POWER_kg + C,
                                      POWER_m + D>
  operator*(dimensioned<A, B, C, D> o) const {
    return {count * o.count};
  }
  [[nodiscard]] constexpr dimensioned abs() const { return {fabs(count)}; }
  template <int POWER>
  [[nodiscard]] constexpr dimensioned<POWER * POWER_s, POWER * POWER_A,
                                      POWER * POWER_kg, POWER * POWER_m>
  pow() const {
    if constexpr (POWER < 0) {
      return {1.0 / pow<-POWER>().count};
    } else if constexpr (POWER == 0) {
      return {1.0};
    } else if constexpr (POWER % 2 != 0) {
      return pow<POWER - 1>() * *this;
    } else {
      auto part = pow<POWER / 2>();
      return part * part;
    }
  }
};
using angle_t = dimensioned<0, 0, 0, 0>;
using power_t = dimensioned<-3, 0, 1, 2>;
using angular_speed_t = dimensioned<-1, 0, 0, 0>;
using voltage_t = dimensioned<-3, -1, 1, 2>;
using torque_t = dimensioned<-2, 0, 1, 2>;

// The interval at which the controller iterates, in seconds (20 us).
static constexpr double CONTROLLER_STEP_S = 20'000.0e-9;

static constexpr angle_t angle_from_degrees(double x) {
  return angle_t{M_PI / 180.0 * x};
}
static constexpr double degrees_from_angle(angle_t a) {
  return a.count * 180.0 / M_PI;
}

struct plant_state_t {
  angle_t position{0.16};
  angular_speed_t speed{};
  dimensioned<0, 1, 0, 0> current{};
  bool z_found = false;
};

struct log_entry_t {
  plant_state_t state;
  angular_speed_t speed_command_internal;
  angle_t position_command_internal;
  voltage_t drive_voltage;
  int16_t output;
};

struct plant_t {
  struct constants {
    static constexpr dimensioned<-2, 0, 1, 2> BUMPER_TORQUE_FACTOR{2.0e-4};
    static constexpr dimensioned<1, 0, 0, 0> SIMULATION_DT{4.0e-6};
    static constexpr unsigned CONTROLLER_STEP_COUNT = 5;
    static constexpr dimensioned<1, 0, 0, 0> CONTROLLER_DT =
        SIMULATION_DT * CONTROLLER_STEP_COUNT;
    static constexpr dimensioned<-3, -2, 1, 2> R{6.3};
    static constexpr dimensioned<-2, -2, 1, 2> L{3.15e-3};
    static constexpr dimensioned<2, 1, -1, -2> KV{31.5};
    static constexpr dimensioned<0, 0, 0, 0> ENCODER_SCALE{M_1_PI * 180.0 *
                                                           2048.0};
  };
  const angle_t bumper_asymptote;
  const dimensioned<0, 0, 1, 2> moment_of_inertia;

  [[nodiscard]] static int32_t positionEncoderCounts(angle_t rad) {
    double scaled = (constants::ENCODER_SCALE * rad).expect_number();
    return static_cast<int32_t>(lrint(scaled));
  }

  [[nodiscard]] plant_state_t iterate(plant_state_t old_state,
                                      voltage_t drive_voltage) const {
    for (unsigned i = 0; i < constants::CONTROLLER_STEP_COUNT; i++) {
      plant_state_t new_state{};
      new_state.current =
          old_state.current +
          (constants::SIMULATION_DT / constants::L *
           (drive_voltage - (constants::KV.inverse() * old_state.speed) -
            (constants::R * old_state.current)));
      torque_t torque_current = constants::KV.inverse() * 0.5 *
                                (old_state.current + new_state.current);
      torque_t torque_bumper =
          constants::BUMPER_TORQUE_FACTOR *
          ((old_state.position - bumper_asymptote).pow<-3>() +
           (old_state.position + bumper_asymptote).pow<-3>());
      new_state.speed =
          old_state.speed + (constants::SIMULATION_DT / moment_of_inertia *
                             (torque_current + torque_bumper));
      new_state.position =
          old_state.position + (constants::SIMULATION_DT * 0.5 *
                                (old_state.speed + new_state.speed));
      new_state.z_found =
          old_state.position.signbit() != new_state.position.signbit() ||
          old_state.z_found;
      old_state = new_state;
    }
    return old_state;
  }

  [[nodiscard]] static motion_feedback sensors(const plant_state_t& state,
                                               unsigned iteration_count,
                                               long clock_offset_ns) {
    return {
        .speed = (float)(constants::ENCODER_SCALE * constants::CONTROLLER_DT *
                         state.speed)
                     .expect_number(),
        .position = state.z_found ? positionEncoderCounts(state.position) : 0,
        .z_found = state.z_found,
        .wall_clock_ns = (uint32_t)(((long)(20'000 * iteration_count) +
                                     clock_offset_ns) %
                                    1'000'000'000),
    };
  }

  // Run 4 s of closed-loop simulation.  clock_offset_ns is added to the wall
  // clock read by the controller.  error_out is set if the controller faulted.
  [[nodiscard]] std::vector<log_entry_t> run_simulation(uint8_t profile,
                                                        long clock_offset_ns,
                                                        bool* error_out) const {
    plant_state_t state{};
    std::vector<log_entry_t> log_data;
    voltage_t drive_voltage{};
    *error_out = false;
    motion_compute_init();
    motion_drive control{};
    const unsigned iterations = (unsigned)(4.0 / CONTROLLER_STEP_S);
    log_data.reserve(iterations);
    for (unsigned i = 0; i < iterations; i++) {
      log_data.push_back(
          {.state = state,
           .speed_command_internal = plant_t::constants::ENCODER_SCALE.inverse() /
                                     plant_t::constants::CONTROLLER_DT *
                                     control.target_speed,
           .position_command_internal =
               plant_t::constants::ENCODER_SCALE.inverse() *
               control.target_position,
           .drive_voltage = drive_voltage,
           .output = control.output});
      control = motion_compute_iterate(profile, sensors(state, i, clock_offset_ns));
      if (control.error) {
        *error_out = true;
        break;
      }
      state = iterate(state, drive_voltage);
      drive_voltage = voltage_t{2.5} * 0x1.0p-16 * 20.0 * control.output;
    }
    return log_data;
  }
};

// The two hardware variants, matching the gtest.
static constexpr plant_t hardware_120_degrees{
    .bumper_asymptote = angle_from_degrees(37.0),
    .moment_of_inertia{5.0e-5},
};
static constexpr plant_t hardware_100_degrees{
    .bumper_asymptote = angle_from_degrees(32.0),
    .moment_of_inertia{3.15e-5},
};

// ---------------------------------------------------------------------------
// Read back the parameters actually compiled into a plan, by inverting the
// LOOP_CONFIG() formula from motion_compute_internal.h.  These are what the
// (recompiled) firmware really used, so the UI can confirm the run.
// ---------------------------------------------------------------------------
static const double TIME_UNIT_S = 0x1.0p-32;  // plan endpoint/duration unit

struct effective_params {
  double kp_v_deg, speed_v_s_deg, kp_mult, speed_mult;
  double frame_ms, half_bounce_ms, bounce_start_deg;
};
static effective_params read_effective(const plan_entirety_t* p) {
  effective_params e;
  e.kp_v_deg = (double)p->loop_config.gain_position_p * ENCODER_RESOLUTION_COUNT_DEG *
               DRIVE_INCREMENT_V / OUTPUT_FILTER_B0;
  e.speed_v_s_deg = (double)p->loop_config.gain_speed_p * ITERATION_PERIOD_S *
                    ENCODER_RESOLUTION_COUNT_DEG * DRIVE_INCREMENT_V / OUTPUT_FILTER_B0;
  e.kp_mult = e.kp_v_deg / GAIN_LARGE_POSITION_KP_V_DEG;
  e.speed_mult = e.speed_v_s_deg / GAIN_LARGE_SPEED_V_S_DEG;
  e.frame_ms = (double)p->total_duration * TIME_UNIT_S * 1e3;
  e.half_bounce_ms = (double)p->endpoints[1].time * TIME_UNIT_S * 1e3;
  e.bounce_start_deg = (double)p->start_position / ENCODER_RESOLUTION_COUNT_DEG;
  return e;
}

// Map a constant-speed profile index to its hardware variant.
static const plant_t* hardware_for_profile(uint8_t profile) {
  switch (profile) {
    case 1:
    case 3:
      return &hardware_100_degrees;
    case 4:
    case 5:
      return &hardware_120_degrees;
    default:
      return nullptr;  // not a constant-speed profile
  }
}

// ---------------------------------------------------------------------------
// Metrics + JSON output.
// ---------------------------------------------------------------------------
static void emit(uint8_t profile, long clock_offset_ns) {
  const plant_t* hw = hardware_for_profile(profile);
  if (!hw) {
    std::printf(
        "{\"error\":\"profile %u is not a constant-speed profile; this tool "
        "covers profiles 1, 3, 4, 5\"}\n",
        profile);
    return;
  }

  // The gains and trajectory parameters are baked into the (recompiled) plan;
  // read back what the firmware actually used.
  effective_params g = read_effective(motion_compute_plan_entirety(profile));

  bool ctrl_error = false;
  std::vector<log_entry_t> log = hw->run_simulation(profile, clock_offset_ns,
                                                    &ctrl_error);

  // Whole-run peak deflection (like the gtest bumper-safety check).
  angle_t peak_pos_all{};
  for (const auto& e : log) peak_pos_all = peak_pos_all.maximum(e.state.position.abs());

  // Analyze the last 2 s (first 2 s allowed for homing), like the gtest.
  const size_t skip = (size_t)(2.0 / CONTROLLER_STEP_S);
  const size_t n = log.size();
  const size_t start = n > skip ? skip : n;

  angular_speed_t max_speed{};
  power_t sum_power{};
  double peak_power = 0.0;
  double sum_track_sq = 0.0;
  double max_track_abs = 0.0;
  size_t saturated = 0;
  size_t count = 0;
  std::vector<size_t> crossings;
  const int16_t out_limit = (int16_t)(10.0 / DRIVE_INCREMENT_V);

  for (size_t i = start; i < n; i++) {
    const auto& e = log[i];
    max_speed = max_speed.maximum(e.state.speed.abs());
    double p = (e.drive_voltage * e.state.current).count;
    sum_power = sum_power + power_t{p};
    peak_power = std::max(peak_power, std::fabs(p));
    double track = (e.state.position - e.position_command_internal).count;
    sum_track_sq += track * track;
    max_track_abs = std::max(max_track_abs, std::fabs(track));
    if (e.output == out_limit || e.output == (int16_t)-out_limit) saturated++;
    if (i + 1 < n && log[i].state.position.signbit() !=
                         log[i + 1].state.position.signbit())
      crossings.push_back(i);
    count++;
  }
  double avg_power = count ? sum_power.count / (double)count : 0.0;
  double track_rms = count ? std::sqrt(sum_track_sq / (double)count) : 0.0;

  // Frame timing from zero crossings (a half frame is crossing to crossing).
  double frame_mean_ms = 0.0, frame_jitter_ms = 0.0;
  if (crossings.size() >= 2) {
    std::vector<double> half_ms;
    for (size_t i = 0; i + 1 < crossings.size(); i++)
      half_ms.push_back((crossings[i + 1] - crossings[i]) * CONTROLLER_STEP_S *
                        1e3);
    double m = 0.0;
    for (double x : half_ms) m += x;
    m /= half_ms.size();
    double v = 0.0;
    for (double x : half_ms) v += (x - m) * (x - m);
    // A "frame" is one zero-crossing to the next (there are 2 frames per
    // back-and-forth period), matching the gtest's frame_duration convention.
    frame_mean_ms = m;
    frame_jitter_ms = std::sqrt(v / half_ms.size());
  }

  // Down-sample the whole 4 s to ~2000 points for the charts.
  const size_t target_points = 2000;
  const size_t stride = std::max<size_t>(1, n / target_points);

  std::string traj;
  traj.reserve(200 * (n / stride + 1));
  char buf[256];
  bool first = true;
  for (size_t i = 0; i < n; i += stride) {
    const auto& e = log[i];
    double t = i * CONTROLLER_STEP_S;
    double err_deg =
        degrees_from_angle(e.state.position - e.position_command_internal);
    std::snprintf(buf, sizeof buf,
                  "%s[%.5f,%.4f,%.4f,%.5f,%.4f,%.4f,%.5f]", first ? "" : ",", t,
                  degrees_from_angle(e.state.position), e.state.speed.count,
                  e.state.current.count, e.drive_voltage.count,
                  degrees_from_angle(e.position_command_internal), err_deg);
    traj += buf;
    first = false;
  }

  std::printf(
      "{\"ok\":true,"
      "\"profile\":%u,\"kp_mult\":%.6g,\"speed_mult\":%.6g,"
      "\"clock_offset_ns\":%ld,"
      "\"gain_kp_v_deg\":%.6g,\"gain_speed_v_s_deg\":%.6g,"
      "\"eff_frame_ms\":%.6g,\"eff_half_bounce_ms\":%.6g,"
      "\"eff_bounce_start_deg\":%.6g,"
      "\"controller_error\":%s,"
      "\"metrics\":{"
      "\"max_speed_rad_s\":%.6g,"
      "\"avg_power_w\":%.6g,"
      "\"peak_power_w\":%.6g,"
      "\"max_deflection_deg\":%.6g,"
      "\"bumper_asymptote_deg\":%.6g,"
      "\"bumper_margin_deg\":%.6g,"
      "\"track_rms_deg\":%.6g,"
      "\"track_max_deg\":%.6g,"
      "\"frame_mean_ms\":%.6g,"
      "\"frame_jitter_ms\":%.6g,"
      "\"crossings\":%zu,"
      "\"saturated_frac\":%.6g"
      "},"
      "\"traj_cols\":[\"t_s\",\"pos_deg\",\"speed_rad_s\",\"current_a\","
      "\"voltage_v\",\"target_deg\",\"err_deg\"],"
      "\"traj\":[%s]}\n",
      profile, g.kp_mult, g.speed_mult, clock_offset_ns, g.kp_v_deg,
      g.speed_v_s_deg, g.frame_ms, g.half_bounce_ms, g.bounce_start_deg,
      ctrl_error ? "true" : "false", max_speed.count, avg_power, peak_power,
      degrees_from_angle(peak_pos_all), degrees_from_angle(hw->bumper_asymptote),
      degrees_from_angle(hw->bumper_asymptote - peak_pos_all), track_rms,
      max_track_abs * 180.0 / M_PI, frame_mean_ms, frame_jitter_ms,
      crossings.size(), count ? (double)saturated / (double)count : 0.0,
      traj.c_str());
}

int main(int argc, char** argv) {
  // The gains and trajectory parameters come from the (recompiled) plan, not
  // the command line.  Only the profile and clock offset are passed in.
  uint8_t profile = argc > 1 ? (uint8_t)std::atoi(argv[1]) : 3;
  long clock_offset_ns = argc > 2 ? std::atol(argv[2]) : 0;
  emit(profile, clock_offset_ns);
  return 0;
}
