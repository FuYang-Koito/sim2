#include <gtest/gtest.h>

#include <algorithm>
#include <chrono>
#include <cmath>
#include <cstddef>
#include <cstdint>
#include <format>
#include <fstream>
#include <numeric>
#include <ostream>
#include <print>
#include <span>
#include <vector>

#include "motion_compute.h"
#include "number_utilities.h"

using namespace std;
using namespace chrono_literals;

namespace {
// This type represents a quantity in a coherent derived unit.  This type is
// used instead of a plain number to reduce errors such as multiplying when
// division should be used.
template <int POWER_s, int POWER_A, int POWER_kg, int POWER_m>
struct dimensioned {
  double count;
  template <int OTHER_POWER_s, int OTHER_POWER_A, int OTHER_POWER_kg,
            int OTHER_POWER_m>
  [[nodiscard]] constexpr dimensioned<
      POWER_s - OTHER_POWER_s, POWER_A - OTHER_POWER_A,
      POWER_kg - OTHER_POWER_kg, POWER_m - OTHER_POWER_m>
  operator/(
      dimensioned<OTHER_POWER_s, OTHER_POWER_A, OTHER_POWER_kg, OTHER_POWER_m>
          other) const {
    return {count / other.count};
  }
  [[nodiscard]] constexpr bool signbit() const { return std::signbit(count); }
  [[nodiscard]] constexpr double expect_number() const
    requires(POWER_s == 0 && POWER_A == 0 && POWER_kg == 0 && POWER_m == 0)
  {
    return count;
  }
  [[nodiscard]] constexpr auto operator<=>(const dimensioned& other) const =
      default;
  [[nodiscard]] constexpr dimensioned operator+(dimensioned other) const {
    return {count + other.count};
  }
  [[nodiscard]] dimensioned maximum(dimensioned other) const {
    return {fmaximum(count, other.count)};
  }
  [[nodiscard]] constexpr dimensioned operator-(dimensioned other) const {
    return {count - other.count};
  }
  [[nodiscard]] constexpr dimensioned<-POWER_s, -POWER_A, -POWER_kg, -POWER_m>
  inverse() const {
    return {1.0 / count};
  }
  [[nodiscard]] constexpr dimensioned operator*(double dimensionless) const {
    return {count * dimensionless};
  }
  template <int OTHER_POWER_s, int OTHER_POWER_A, int OTHER_POWER_kg,
            int OTHER_POWER_m>
  [[nodiscard]] constexpr dimensioned copysign(
      dimensioned<OTHER_POWER_s, OTHER_POWER_A, OTHER_POWER_kg, OTHER_POWER_m>
          y) const {
    return {std::copysign(count, y.count)};
  }
  [[nodiscard]] constexpr dimensioned operator/(double dimensionless) const {
    return {count / dimensionless};
  }
  friend void PrintTo(const dimensioned& x, std::ostream* os) {
    print(*os, "{}", x.count);
  }
  template <int OTHER_POWER_s, int OTHER_POWER_A, int OTHER_POWER_kg,
            int OTHER_POWER_m>
  [[nodiscard]] constexpr dimensioned<
      POWER_s + OTHER_POWER_s, POWER_A + OTHER_POWER_A,
      POWER_kg + OTHER_POWER_kg, POWER_m + OTHER_POWER_m>
  operator*(
      dimensioned<OTHER_POWER_s, OTHER_POWER_A, OTHER_POWER_kg, OTHER_POWER_m>
          other) const {
    return {count * other.count};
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

// Requirement for a motion profile.
// The interval at which the controller iterates and the data are saved by the
// simulation.
constexpr chrono::nanoseconds CONTROLLER_STEP(20'000);

constexpr angle_t angle_from_degrees(double x) {
  return angle_t{M_PI / 180.0 * x};
}

struct plant_state_t {
  // The position in rad.  It starts off the center so that the index is not
  // found instantly.
  angle_t position{0.16};
  // The speed in rad / s.
  angular_speed_t speed{};
  // The current in A.
  dimensioned<0, 1, 0, 0> current{};
  bool z_found = false;
};

// The structure to be logged to the file.
struct log_entry_t {
  plant_state_t state;
  // The speed and position that the controller commands.
  angular_speed_t speed_command_internal;
  angle_t position_command_internal;
  // The position that the test expects.
  angle_t position_expected, position_error;
  voltage_t drive_voltage;
};

struct plant_t {
  struct constants {
    // The torque given by the magnet bumper is about inversely proportional to
    // the distance cubed.  For the bumpers to matter, the distance and angle
    // both have to be small.  We approximate the effect as the torque being
    // inversely proportional to the angle cubed.  The factor is in N ⋅ m ⋅
    // rad³.  The position of the magnet is in rad.
    static constexpr dimensioned<-2, 0, 1, 2> BUMPER_TORQUE_FACTOR{2.0e-4};
    // The simulation time step in s.  In the hardware, the PWM period is 4 μs.
    // Using a smaller time step does not simulate the hardware better.
    static constexpr dimensioned<1, 0, 0, 0> SIMULATION_DT{4.0e-6};
    // The controller iteration time step divided by the simulation time step.
    static constexpr unsigned CONTROLLER_STEP_COUNT = 5;
    static constexpr dimensioned<1, 0, 0, 0> CONTROLLER_DT =
        SIMULATION_DT * CONTROLLER_STEP_COUNT;
    // The resistance in Ω.  Including the resistance of the switches and the
    // wiring.
    static constexpr dimensioned<-3, -2, 1, 2> R{6.3};
    // The inductance in H.
    static constexpr dimensioned<-2, -2, 1, 2> L{3.15e-3};
    // The motor speed constant in rad / (s ⋅ V).
    static constexpr dimensioned<2, 1, -1, -2> KV{31.5};
    // The number of encoder counts in a radian.
    static constexpr dimensioned<0, 0, 0, 0> ENCODER_SCALE{M_1_PI * 180.0 *
                                                           2048.0};
  };
  // The constants that depend on the hardware version.
  const angle_t bumper_asymptote;
  // The moment of inertia in kg ⋅ m².
  const dimensioned<0, 0, 1, 2> moment_of_inertia;

  // The current position in encoder counts.
  [[nodiscard]] static int32_t positionEncoderCounts(angle_t rad) {
    double scaled = (constants::ENCODER_SCALE * rad).expect_number();
    assert(INT32_MIN <= scaled && scaled <= INT32_MAX);
    return static_cast<int32_t>(lrint(scaled));
  }

  // Take as input the drive to be applied in the new iteration.  Advance the
  // state by a controller iteration.
  [[nodiscard]] plant_state_t iterate(plant_state_t old_state,
                                      voltage_t drive_voltage) const {
    for (unsigned i = 0; i < constants::CONTROLLER_STEP_COUNT; i++) {
      plant_state_t new_state{};
      // Find the torque generated by the coil.
      new_state.current =
          old_state.current +
          (constants::SIMULATION_DT / constants::L *
           (drive_voltage - (constants::KV.inverse() * old_state.speed) -
            (constants::R * old_state.current)));
      torque_t torque_current = constants::KV.inverse() * 0.5 *
                                (old_state.current + new_state.current);
      // Find the torque generated by the bumper.
      torque_t torque_bumper =
          constants::BUMPER_TORQUE_FACTOR *
          ((old_state.position - bumper_asymptote).pow<-3>() +
           (old_state.position + bumper_asymptote).pow<-3>());
      // Find the new position.
      new_state.speed =
          old_state.speed + (constants::SIMULATION_DT / moment_of_inertia *
                             (torque_current + torque_bumper));
      new_state.position =
          old_state.position + (constants::SIMULATION_DT * 0.5 *
                                (old_state.speed + new_state.speed));
      // Update the state.
      new_state.z_found =
          old_state.position.signbit() != new_state.position.signbit() ||
          old_state.z_found;
      old_state = new_state;
    }
    return old_state;
  }

  [[nodiscard]] static motion_feedback sensors(
      const plant_state_t& state, unsigned iteration_count,
      chrono::nanoseconds clock_offset) {
    // Convert to sensor units.
    return {
        .speed = (float)(constants::ENCODER_SCALE * constants::CONTROLLER_DT *
                         state.speed)
                     .expect_number(),
        .position = state.z_found ? positionEncoderCounts(state.position) : 0,
        .z_found = state.z_found,
        .wall_clock_ns =
            (uint32_t)((CONTROLLER_STEP * iteration_count + clock_offset)
                           .count() %
                       1'000'000'000),
    };
  }

  // Run the simulation.  Return the position over time.  The interval between
  // entries is `CONTROLLER_STEP'.  `clock_offset` is added to the wall clock
  // read by the tested program.
  [[nodiscard]] vector<log_entry_t> run_simulation(
      uint8_t profile, chrono::nanoseconds clock_offset) const {
    plant_state_t state{};
    vector<log_entry_t> log_data;
    voltage_t drive_voltage{};
    motion_compute_init();
    motion_drive control{};
    for (unsigned i = 0; i < 4s / CONTROLLER_STEP; i++) {
      log_data.push_back({.state = state,
                          .speed_command_internal =
                              plant_t::constants::ENCODER_SCALE.inverse() /
                              plant_t::constants::CONTROLLER_DT *
                              control.target_speed,
                          .position_command_internal =
                              plant_t::constants::ENCODER_SCALE.inverse() *
                              control.target_position,
                          .position_expected{0.0},
                          .position_error{0.0},
                          .drive_voltage = drive_voltage});
      control =
          motion_compute_iterate(profile, sensors(state, i, clock_offset));
      EXPECT_FALSE(control.error);
      if (control.error) {
        break;
      }
      // The control output computed using the measurements taken at the start
      // of the iteration is applied at the start of the next iteration.
      state = iterate(state, drive_voltage);
      // Find the entire voltage.  The reference is 2.5 V.  The amplifier has a
      // gain of 26 dB.
      drive_voltage = voltage_t{2.5} * 0x1.0p-16 * 20.0 * control.output;
    }
    return log_data;
  }
};
constexpr plant_t hardware_120_degrees{
    .bumper_asymptote = angle_from_degrees(37.0),
    .moment_of_inertia{5.0e-5},
};
constexpr plant_t hardware_100_degrees{
    .bumper_asymptote = angle_from_degrees(32.0),
    .moment_of_inertia{3.15e-5},
};

struct profile_requirement {
  plant_t hardware;
  // The same index that is given to the controller.
  uint8_t index;
  // The speed in the 15° in the center.
  angular_speed_t center_speed;
  // The max average power dissipation.
  power_t max_disspiation;
  // The time added to the wall clock read by the program under test.
  chrono::nanoseconds clock_offset{};
  // The duration of a frame.  There are 2 frames in a period.
  chrono::nanoseconds frame_duration;
};

// Make sure that the position over time meets the requirements.
void testPositionLog(const profile_requirement& requirement,
                     span<log_entry_t> log_data) {
  // Test for the max speed.  The sensor tends to be configured such that the
  // lines are twice as dense in the center when the slow center mode is used.
  // So the max speed should not be much more than twice the center speed.
  EXPECT_LE(accumulate(log_data.cbegin(), log_data.cend(), angular_speed_t{},
                       [](angular_speed_t a, const log_entry_t b) {
                         return a.maximum(b.state.speed.abs());
                       }),
            requirement.center_speed * 2.5);
  // Test for the power.
  EXPECT_LE(accumulate(log_data.cbegin(), log_data.cend(), power_t{},
                       [](power_t accum, const log_entry_t& entry) -> power_t {
                         return accum +
                                (entry.drive_voltage * entry.state.current);
                       }) /
                log_data.size(),
            requirement.max_disspiation);
  vector<size_t> crossings;
  for (size_t i = 0; i + 1U < log_data.size(); i++) {
    if (log_data[i].state.position.signbit() !=
        log_data[i + 1U].state.position.signbit()) {
      crossings.push_back(i);
    }
  }
  // Test for the frame rate.
  EXPECT_GE(crossings.size(), 19U);
  for (size_t i = 0; i + 1U < crossings.size(); i++) {
    chrono::nanoseconds frame_duration =
        CONTROLLER_STEP * (crossings[i + 1U] - crossings[i]);
    EXPECT_LE(abs(frame_duration - requirement.frame_duration), 1ms);
  }
  // Test for synchronization.
  span<const log_entry_t> synchronized = log_data.subspan(
      chrono::nanoseconds(
          utilS64DivMod(-requirement.clock_offset.count(),
                        (requirement.frame_duration * 2).count())
              .mod) /
      CONTROLLER_STEP);
  for (size_t i = 0; i < synchronized.size();
       i += requirement.frame_duration * 2 / CONTROLLER_STEP) {
    EXPECT_LE(synchronized[i].state.position, angle_from_degrees(-23.0));
    if (size_t half_cycle = i + (requirement.frame_duration / CONTROLLER_STEP);
        half_cycle < synchronized.size()) {
      EXPECT_GE(synchronized[half_cycle].state.position,
                angle_from_degrees(23.0));
    }
  }
  // Test for the speed in the center.  A nominal interval it takes for the
  // position to change by 15° is derived from the expected speed.  In this
  // interval around a 0-crossing, the position is expected to be within a fixed
  // number away from what it should be.
  dimensioned<1, 0, 0, 0> half_center_time =
      angle_from_degrees(7.5) / requirement.center_speed;
  long half_center_entries = lrint(
      (half_center_time / plant_t::constants::CONTROLLER_DT).expect_number());
  for (size_t center : crossings) {
    angle_t error_max{};
    angular_speed_t expected_speed =
        requirement.center_speed.copysign(log_data[center + 1U].state.position);
    for (ptrdiff_t from_center = -min((ptrdiff_t)center, half_center_entries);
         from_center <= half_center_entries &&
         (ptrdiff_t)center + from_center < (ptrdiff_t)log_data.size();
         from_center++) {
      log_entry_t& entry = log_data[(ptrdiff_t)center + from_center];
      entry.position_expected = plant_t::constants::CONTROLLER_DT *
                                (double)from_center * expected_speed;
      entry.position_error = entry.state.position - entry.position_expected;
      error_max = error_max.maximum(entry.position_error.abs());
    }
    EXPECT_LT(error_max, angle_t{1.6e-2});
  }
}

class Test : public testing::TestWithParam<
                 tuple<profile_requirement, chrono::nanoseconds>> {};
TEST_P(Test, Test) {
  auto [requirement, clock_offset] = GetParam();
  requirement.clock_offset = clock_offset;
  // Run the simulation.
  auto log_data =
      requirement.hardware.run_simulation(requirement.index, clock_offset);
  // Things can hit at the start if something is wrong with the part of the
  // program for how the motion starts.  This test is run on the entire data
  // including the start.
  EXPECT_LE(accumulate(log_data.cbegin(), log_data.cend(), angle_t{},
                       [](angle_t accum, const log_entry_t& entry) -> angle_t {
                         return accum.maximum(entry.state.position.abs());
                       }),
            requirement.hardware.bumper_asymptote - angle_from_degrees(4.0));
  // Some time is allowed for homing.  The trajectory is only tested after that.
  // The simulation runs for 4 s total.  The remaining is 2 s.  It is a multiple
  // of the all the periods of the motion.  This makes it easy to compute the
  // average of things over a period and to see if the motion is synchronized to
  // the wall clock.
  size_t skip_start = 2s / CONTROLLER_STEP;
  ASSERT_GE(log_data.size(), skip_start);
  auto log_data_inspect = span(log_data).subspan(skip_start);
  testPositionLog(requirement, log_data_inspect);
  ofstream log_file(format("log-{}-{}", requirement.index, clock_offset));
  println(
      log_file,
      "# time / s\tposition / rad\tspeed / (rad / s)\tcurrent / A\t"
      "z found\tvoltage / V\texpected position / rad\tposition error /rad\t"
      "internal position command / rad\tinternal speed command / (rad / s)");
  for (size_t i = 0; i < log_data.size(); i++) {
    const auto& entry = log_data[i];
    const auto& state = entry.state;
    println(log_file, "{:%S}\t{}\t{}\t{}\t{:d}\t{}\t{}\t{}\t{}\t{}",
            CONTROLLER_STEP * i, state.position.count, state.speed.count,
            state.current.count, state.z_found, entry.drive_voltage.count,
            entry.position_expected.count, entry.position_error.count,
            entry.position_command_internal.count,
            entry.speed_command_internal.count);
  }
}

INSTANTIATE_TEST_SUITE_P(
    MotionCompute, Test,
    testing::Combine(
        testing::Values(profile_requirement{.hardware = hardware_100_degrees,
                                            .index = 3,
                                            .center_speed{10.0},
                                            .max_disspiation{1.0},
                                            .frame_duration = 100ms},
                        profile_requirement{.hardware = hardware_100_degrees,
                                            .index = 2,
                                            .center_speed{6.3},
                                            .max_disspiation{16.0},
                                            .frame_duration = 100ms},
                        profile_requirement{.hardware = hardware_100_degrees,
                                            .index = 1,
                                            .center_speed{20.0},
                                            .max_disspiation{630.0e-3},
                                            .frame_duration = 50ms},
                        profile_requirement{.hardware = hardware_120_degrees,
                                            .index = 4,
                                            .center_speed{25.0},
                                            .max_disspiation{630.0e-3},
                                            .frame_duration = 50ms}),
        testing::Range(chrono::nanoseconds(0), chrono::nanoseconds(100'000'000),
                       chrono::nanoseconds(10'000'000))));
}  // namespace
