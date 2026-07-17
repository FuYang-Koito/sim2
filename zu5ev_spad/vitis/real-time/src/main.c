#include <assert.h>
#include <inttypes.h>
#include <limits.h>
#include <stdbool.h>

#include "abz_reader.h"
#include "dac_AD5689.h"
#include "intc.h"
#include "inter_processor.h"
#include "motion_compute.h"
#include "pwm_generator.h"
#include "xil_mpu.h"
#include "xparameters.h"
#include "xspips.h"

static XSpiPs output_handle;
static volatile pwm_generator_registers_t* const timer_handle =
    (volatile void*)XPAR_TIMER_MOTION_CONTROL_AXI_BASEADDR;
static volatile abz_reader_registers_t* const feedback_handle =
    (volatile abz_reader_registers_t*)XPAR_ENCODER_READER_BIG_AXI_BASEADDR;
static struct feedback_state_t {
  int32_t clocks_since_encoder_change;
} feedback_state;

static void periodic(void*);

static void timer_disable(void)
{
  timer_handle->config_bits = (struct pwm_generator_registers_config_bits_t){};
}

static void timer_init(void)
{
  timer_handle->period_nominal_1         = ITERATION_PERIOD_CLOCKS - 1u;
  timer_handle->sync_phase_add           = 0;
  timer_handle->sync_wall_clock_multiply = 0;
  timer_handle->period_tolerance_lower   = 0;
  timer_handle->period_tolerance_upper   = 0;
  // Channel 0 goes to the DAC loadn input.  The pulse needs to be at least 15
  // ns wide.  It is level sensitive.  That is, it needs to be deasserted before
  // the software writes the new number.  We use 20 ns.
  timer_handle->channel_config[0].bits =
      (struct pwm_generator_registers_channel_config_bits_t){.polarity = 1};
  timer_handle->channel_config[0].pulse_length_min = 0;
  timer_handle->channel_config[0].pulse_length_max = UINT32_MAX;
  timer_handle->channel_config[0].pulse_length =
      2u * XPAR_TIMER_MOTION_CONTROL_AXI_ACLK / 50000000u;
  timer_handle->config_bits =
      (struct pwm_generator_registers_config_bits_t){.enable_request = 1};
}

static void output_setup(void)
{
  XSpiPs_Config *Config = XSpiPs_LookupConfig(XPAR_PSU_SPI_0_DEVICE_ID);
  assert(Config);
  XStatus Status =
      XSpiPs_CfgInitialize(&output_handle, Config, XPAR_PSU_SPI_0_BASEADDR);
  assert(Status == XST_SUCCESS);
  /*
   * Perform a self-test to check hardware build
   */
  Status = XSpiPs_SelfTest(&output_handle);
  assert(Status == XST_SUCCESS);
  /*
   * Set the SPI device as a master with auto start and manual chip select mode
   * options
   */
  Status = XSpiPs_SetOptions(&output_handle, XSPIPS_MASTER_OPTION |
                                                 XSPIPS_CLK_PHASE_1_OPTION |
                                                 XSPIPS_FORCE_SSELECT_OPTION);
  assert(Status == XST_SUCCESS);
  /*
   * Set the SPI device pre-scalar to divide by 8.  This should result in a
   * clock of 25 MHz.  The slave supports at most 50 MHz.
   */
  Status = XSpiPs_SetClkPrescaler(&output_handle, XSPIPS_CLK_PRESCALE_8);
  assert(Status == XST_SUCCESS);
  /*
   * Set the flash chip select
   */
  Status = XSpiPs_SetSlaveSelect(&output_handle, 0);
  assert(Status == XST_SUCCESS);
  // This command makes the DAC load the 0 drive value without waiting for a
  // timer pulse.
  DAC_AD_WriteCmd(&output_handle, DAC_AD_CMD_WR_CHL_REG, DAC_AD_CHL_A, 0);
  DAC_AD_WriteCmd(&output_handle, DAC_AD_CMD_WR_CHL_REG, DAC_AD_CHL_B, 0x8000);
}

static void feedback_setup() {
  feedback_state = (struct feedback_state_t){};
  abz_reader_setup(feedback_handle, 0, 8, 0, 0);
}

static void setup() {
  // Disable the timer when we set up the interrupt.  It may still be active if
  // the program started over.
  timer_disable();

  output_setup();
  feedback_setup();
  motion_compute_init();
  XStatus status = Intc_Init(INTC_DEVICE_ID);
  assert(status == XST_SUCCESS);
  status =
      Intc_Connect(XPAR_FABRIC_TIMER_MOTION_CONTROL_INTERRUPT_PERIODIC_INTR,
                   periodic, 0x40, INTC_TRIGGER_PPI_LEVEL, NULL);
  assert(status == XST_SUCCESS);

  // Wait until parameters are loaded.
  while (!inter_processor.parameters_set);

  // The timer is started at last.  It starts the interrupt routine.
  timer_init();
}

static struct motion_feedback read_feedback(uint32_t wall_clock_offset) {
  // The fields are filled afterwards in separate statements.  So the order in
  // which the volatile variables are accessed is fixed.
  struct motion_feedback result = {};
  result.z_found = (feedback_handle->status & ABZ_READER_STATUS_GOT_Z) != 0U;
  result.wall_clock_ns =
      wall_clock_offset + (timer_handle->captured_wall_clock.ns_4 >> 2);
  int32_t encoder_correction = inter_processor.encoder_correction_big;
  // The `count_within_rev` register does not include the offset.
  result.position = feedback_handle->count_within_rev + encoder_correction;
  feedback_handle->axis_output_offset = encoder_correction;
  int32_t position_increase = feedback_handle->ticks_since_capture;
  int32_t clocks = feedback_handle->clocks_without_ticks;
  if (clocks < 0) {
    clocks = -clocks;
  }
  result.speed = clocks > 0 && clocks <= (int32_t)ITERATION_PERIOD_CLOCKS &&
                         feedback_state.clocks_since_encoder_change > 0 &&
                         feedback_state.clocks_since_encoder_change <=
                             (int32_t)ITERATION_PERIOD_CLOCKS
                     ? (float)position_increase *
                           (float)ITERATION_PERIOD_CLOCKS /
                           (float)(feedback_state.clocks_since_encoder_change -
                                   clocks + ITERATION_PERIOD_CLOCKS)
                     : (float)position_increase;
  feedback_state.clocks_since_encoder_change = clocks;
  return result;
}

static void periodic(void*) {
  // The program starts over if the interrupt routine is not fast enough.  It
  // makes it easier for the developer to find it when the interrupt service
  // routine is too slow.
  if (timer_handle->status_bits.interrupt_overrun) {
    setup();
    return;
  }

  uint32_t wall_clock_offset = inter_processor.wall_clock_offset;

  // Set laser detector bias.
  DAC_AD_WriteCmd(&output_handle, DAC_AD_CMD_WR_IN_REG, DAC_AD_CHL_A,
                  inter_processor.bias_dac);

  // Read the feedback.

  // Compute the output.
  uint8_t profile = inter_processor.profile;
  auto feedback = read_feedback(wall_clock_offset);
  auto result = motion_compute_iterate(profile, feedback);
  if (result.error)
    // Start over.
    setup();
  else {
    DAC_AD_WriteCmd(&output_handle, DAC_AD_CMD_WR_IN_REG, DAC_AD_CHL_B,
                    0x8000 + result.output);
    // Acknowledge the interrupt.
    timer_handle->actions = 1;
  }
}

int main(void)
{
  // Set up the memory for communication.  Shareable.  Non-cacheable.  Not
  // executable.  Read and write.
  //
  // The attribute can be found here.
  //
  //   section B6.1.35 in the architecture reference manual
  //
  //   https://github.com/FreeRTOS/FreeRTOS/blob/main/FreeRTOS/Demo/
  //   CORTEX_R5_UltraScale_MPSoC/RTOSDemo_R5_bsp/psu_cortexr5_0/libsrc/
  //   standalone_v6_6/src/xreg_cortexr5.h
  Xil_SetMPURegion((uintptr_t)&inter_processor, sizeof(inter_processor),
                   0x130c);
  inter_processor.parameters_set = false;

  setup();

  Xil_ExceptionEnable();

  while (1);
}
