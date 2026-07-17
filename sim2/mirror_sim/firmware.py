"""Constants shared with the firmware.

Every value mirrors zu5ev_spad/vitis/real-time/src/motion_compute
(motion_compute.h and motion_compute_internal.h).  The expressions keep the
same shape as the C code so that the double / float32 rounding matches the
firmware bit for bit.
"""

import numpy as np

f32 = np.float32

# motion_compute.h -----------------------------------------------------------
# XPAR_TIMER_MOTION_CONTROL_AXI_ACLK in the hardware design.
TIMER_CLOCK_HZ = 250000000
ITERATION_PERIOD_CLOCKS = TIMER_CLOCK_HZ // 50000
ITERATION_PERIOD_S = float(ITERATION_PERIOD_CLOCKS) / float(TIMER_CLOCK_HZ)

# plan.c: the unit of time used by the plans is 2⁻³² s.
TIME_UNIT_S = 2.0 ** -32

# motion_compute_internal.h --------------------------------------------------
# The encoder resolution in counts per degree.
ENCODER_RESOLUTION_COUNT_DEG = 2048.0
# The voltage applied to the coil for every DAC count.  The reference is
# 2.5 V.  The amplifier has a gain of 26 dB.
DRIVE_INCREMENT_V = 2.5 * 2.0 ** -16 * 20.0
# The max output in counts.  The C cast to int16_t truncates.
OUTPUT_LIMIT = int(10.0 / DRIVE_INCREMENT_V)

# The gains for the changing speed profile and the start.
GAIN_LARGE_POSITION_KP_V_DEG = 25.0
GAIN_LARGE_SPEED_V_S_DEG = 63.0e-3

# 2-pole low-pass butterworth with a cutoff at 1 kHz, 50 kHz sampling.
# scipy.signal.butter(2, 1.0e3, output='sos', fs=50.0e3)
OUTPUT_FILTER_B0 = 3.62168151492864169e-03
OUTPUT_FILTER_B1 = 7.24336302985728337e-03
OUTPUT_FILTER_B2 = 3.62168151492864169e-03
OUTPUT_FILTER_A1 = -1.82269492519630805e+00
OUTPUT_FILTER_A2 = 8.37181651256022619e-01

# motion_compute.c -----------------------------------------------------------
# Half the period of the fixed-amplitude drive before Z is found, in cycles.
BEFORE_Z_HALF_PERIOD_CYCLES = int(125.0e-3 / ITERATION_PERIOD_S)
# Its amplitude in DAC counts.
BEFORE_Z_AMPLITUDE_COUNTS = int(630.0e-3 / DRIVE_INCREMENT_V)


class LoopConfig:
    """loop_config_t: feedback gains and output filter, stored as float32 like
    the C struct fields.  The constructor is the LOOP_CONFIG macro."""

    __slots__ = ("gain_position_p", "gain_speed_p", "b1", "b2", "a1", "a2")

    def __init__(self, gain_position_kp_v_deg, gain_speed_v_s_deg):
        self.gain_position_p = f32(
            OUTPUT_FILTER_B0 / ENCODER_RESOLUTION_COUNT_DEG / DRIVE_INCREMENT_V
            * gain_position_kp_v_deg)
        self.gain_speed_p = f32(
            OUTPUT_FILTER_B0 / ITERATION_PERIOD_S
            / ENCODER_RESOLUTION_COUNT_DEG / DRIVE_INCREMENT_V
            * gain_speed_v_s_deg)
        self.b1 = f32(OUTPUT_FILTER_B1 / OUTPUT_FILTER_B0)
        self.b2 = f32(OUTPUT_FILTER_B2 / OUTPUT_FILTER_B0)
        self.a1 = f32(OUTPUT_FILTER_A1)
        self.a2 = f32(OUTPUT_FILTER_A2)

    @classmethod
    def zero(cls):
        # `static const loop_config_t loop_config = {};' used before Z.
        cfg = cls.__new__(cls)
        cfg.gain_position_p = f32(0.0)
        cfg.gain_speed_p = f32(0.0)
        cfg.b1 = f32(0.0)
        cfg.b2 = f32(0.0)
        cfg.a1 = f32(0.0)
        cfg.a2 = f32(0.0)
        return cfg
