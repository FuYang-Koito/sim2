#include "mst_driver.h"

#include <inttypes.h>
#include <sleep.h>
#include <spad_trg_ctl.h>
#include <stdint.h>
#include <system_config.h>

#include "firmware_time.h"
#include "gpio.h"
#include "inter_processor.h"
#include "xtime_l.h"

void mst_driver_param_sync(void)
{
  inter_processor.encoder_correction_big = sys_conf.mst_enc_cnt_init;
  inter_processor.profile = sys_conf.drive_big_mirror;
}

static XTime get_time(void)
{
  XTime result;
  XTime_GetTime(&result);

  return result;
}

void mst_driver_poll(void)
{
  const auto raw = timeMonotonicRaw();
  const auto wall = ptpTimeTai(raw);
  inter_processor.wall_clock_offset = timeSubtractMod(wall, raw).ns;

  inter_processor.parameters_set = true;

  static bool calibration_started;
  static XTime end_of_calibration;
  if (sys_conf.encoder_calibration_request) {
    calibration_started                  = true;
    sys_conf.encoder_calibration_request = 0;
    // The calibration line is held low for 1 s.
    end_of_calibration = get_time() + COUNTS_PER_SECOND * 1;
  } else if (calibration_started && get_time() >= end_of_calibration)
    calibration_started = false;
  // The signal is active-low.
  set_encoder_calib(!calibration_started);
}
