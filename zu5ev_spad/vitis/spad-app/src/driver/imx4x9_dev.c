
#include <sleep.h>

#include "gpio.h"
#include "imx4x9_dev.h"
#include "sony_imx459.h"
#include "sony_imx479.h"
#include "imx4x9_ic2.h"

#if 0
# define CHECK_DEV_STATE_STANDBY(d) \
    Xil_AssertVoid((d)->state == SONY_IMX4x9_DEVSTS_STANDBY)

# define CHECK_DEV_STATE_INITIAL(d) \
    Xil_AssertVoid((d)->state == SONY_IMX4x9_DEVSTS_INITIAL)

#else

# define CHECK_DEV_STATE_STANDBY(d)
# define CHECK_DEV_STATE_INITIAL(d)

#endif

// Forward declarations
static struct imx4x9_device imx459_dev;
static struct imx4x9_device imx479_dev;


static inline u8 imx4x9_get_devsts(struct imx4x9_device *dev) {
  u8 devsts = dev->operations->get_devsts(dev);
  dev->state = devsts;
  return devsts;
}

static inline void imx4x9_digital_test(struct imx4x9_device *dev) {
  dev->operations->digital_test(dev);
}

static inline void imx4x9_analog_test(struct imx4x9_device *dev) {
  dev->operations->analog_test(dev);
}

struct imx4x9_device *imx4x9_deivce_probe(void)
{
  // FIXME(Tracy): switch to IMX479 for Ultra B2
  return &imx479_dev;
}

static int imx4x9_wait_standby_state(struct imx4x9_device *dev, int timeout)
{
  u8 state = imx4x9_get_devsts(dev);
  int n = 0;

  while (state != SONY_IMX4x9_DEVSTS_STANDBY && n < timeout) {
    usleep(50);
    state = imx4x9_get_devsts(dev);
    n++;
  }

  return n < timeout ? 0 : -1;
}

//static void imx4x9_wait_active_state(struct imx4x9_device *dev)
//{
//  u8 state = imx4x9_get_devsts(dev);
//  int counter = 0;
//
//  while (state != SONY_IMX4x9_DEVSTS_ACTIVE && counter++ < 10000) {
//    usleep(50);
//    state = imx4x9_get_devsts(dev);
//  }
//}

int imx4x9_powerup_sequence(struct imx4x9_device *dev)
{
  CHECK_DEV_STATE_INITIAL(dev);

  /**
   * 1. VDDA, VDDIO, VDDD, and Vex can be turned on in any order
   * 2. The INCK input can be started either before or after the power is turned
   * on
   * 3. CMODE (communication IF slection signal) must be configured before
   * powering up
   * 4. After the VDDA, VDDIO, VDDD, and Vex power supply are turned on, keep
   * the XCLR low level for 10us or more, and then set the XCLR to high
   * 5. Initialization processing (Initial1) starts after releasing the XCLR pin
   * 6. After the processing of Initial1 is completed, the status changes to
   * Waiting for communication from Host (Standby). In standby mode, the
   * COMREADY pin is in high level. Turn on the VOP after setting the XCLR and
   * wait at least 1us
   * 7. After the Standby transition, the Host sets the Drive mode by
   * communication. When the COMREADY pin is at high output (Ready),
   * communication is possible. Communication is prohibited while the signal
   * output is low (Busy).
   * 8. Turn on the VOP power supply before setting the STANDBY register to 0
   * 9. When the drive mode is set and the VOP power supply is turned on, and
   * the STANDBY register is set to 0, initialization processing (Initial2)
   * corresponding to the drive mode is started. In Initial2, the COMREADY pins
   * output is low. In Initial2, communication from Host is prohibited.
   * 10. When the processing of Initial2 is completed and the device status
   * becomes Active, the sensor starts outputting data.
   */

   // POWER OFF
  set_cis_xclr(false);
  set_optic_power(false);
  set_cis_vop(false);
  set_cis_vex(false);
  usleep(1000);

  // SYSTEM RESET
  set_optic_power(true);
  set_cis_vex(true);
  set_cis_poren(true);

  usleep(50);

  set_cis_xclr(true);

  // Initial1
  usleep(50);

  // Wait for COMREADY to be high
  if (check_com_ready(5000) != 0)
    return -1;

  // Wait for IMX to in standby mode
  if (imx4x9_wait_standby_state(dev, 100) != 0)
    return -2;

  // BIST
  // Digital test
  imx4x9_digital_test(dev);
  usleep(100 * 1000);

  if (imx4x9_wait_standby_state(dev, 100) != 0)
    return -3;

  // Analog Test
  imx4x9_analog_test(dev);
  usleep(20 * 1000);

  if (imx4x9_wait_standby_state(dev, 100) != 0)
    return -4;

  // Enable VOP power
  set_cis_vop(true);
  usleep(50);

  return 0;
}

/*********************************************************
 *  IMX459 operation functions
 *********************************************************/

 /// @brief Configure preset registers for IMX459 deivce
 /// @param dev pointer to IMX device
void imx459_do_configure_presets(struct imx4x9_device *dev)
{
  CHECK_DEV_STATE_STANDBY(dev);
  imx459_operation_mode_config();
}

u8 imx459_do_get_devsts(struct imx4x9_device *dev)
{
  // Xil_AssertNonvoid(dev->state == SONY_IMX4x9_DEVSTS_STANDBY);
  return imx459_get_devsts();
}

int imx459_do_set_standby_state(struct imx4x9_device *dev)
{
  // Xil_AssertNonvoid(dev->state == SONY_IMX4x9_DEVSTS_STANDBY);
  int rc = imx459_set_standby_state();

  if (rc == 0)
    dev->state = SONY_IMX4x9_DEVSTS_STANDBY;

  return rc;
}

int imx459_do_set_active_state(struct imx4x9_device *dev)
{
  // Xil_AssertNonvoid(dev->state == SONY_IMX4x9_DEVSTS_STANDBY);
  int rc = imx459_set_active_state();

  if (rc == 0)
    dev->state = SONY_IMX4x9_DEVSTS_ACTIVE;

  return rc;
}

void imx459_do_digital_test(struct imx4x9_device *dev)
{
  CHECK_DEV_STATE_STANDBY(dev);
  imx459_digital_test();
}

void imx459_do_analog_test(struct imx4x9_device *dev)
{
  CHECK_DEV_STATE_STANDBY(dev);
  imx459_analog_test();
}

void imx459_do_set_test_mode(struct imx4x9_device *dev, u8 mode)
{
  CHECK_DEV_STATE_STANDBY(dev);
  imx459_set_mipi_test_mode(mode);
}

void imx459_do_config_resync(struct imx4x9_device *dev)
{
  CHECK_DEV_STATE_STANDBY(dev);
  imx459_config_resync();
}

void imx459_do_set_ref_trigger_count(struct imx4x9_device *dev, u8 num)
{
  CHECK_DEV_STATE_STANDBY(dev);
  imx459_set_ref_trigger_count(num);
}
// --------------------------------------------------------


/*********************************************************
 *  IMX479 operation functions
 *********************************************************/

 /// @brief Configure preset registers for IMX459 deivce
 /// @param dev pointer to IMX device
void imx479_do_configure_presets(struct imx4x9_device *dev)
{
  CHECK_DEV_STATE_STANDBY(dev);
  imx479_operation_mode_config();
}

u8 imx479_do_get_devsts(struct imx4x9_device *dev)
{
  // Xil_AssertNonvoid(dev->state == SONY_IMX4x9_DEVSTS_STANDBY);
  return imx479_get_devsts();
}

int imx479_do_set_standby_state(struct imx4x9_device *dev)
{
  // Xil_AssertNonvoid(dev->state == SONY_IMX4x9_DEVSTS_STANDBY);
  int rc = imx479_set_standby_state();

  if (rc == 0)
    dev->state = SONY_IMX4x9_DEVSTS_STANDBY;

  return rc;
}

int imx479_do_set_active_state(struct imx4x9_device *dev)
{
  // Xil_AssertNonvoid(dev->state == SONY_IMX4x9_DEVSTS_STANDBY);

  int rc = imx479_set_active_state();

  if (rc == 0)
    dev->state = SONY_IMX4x9_DEVSTS_ACTIVE;

  return rc;
}

void imx479_do_digital_test(struct imx4x9_device *dev)
{
  CHECK_DEV_STATE_STANDBY(dev);
  imx479_digital_test();
}

void imx479_do_analog_test(struct imx4x9_device *dev)
{
  CHECK_DEV_STATE_STANDBY(dev);
  imx479_analog_test();
}

void imx479_do_set_test_mode(struct imx4x9_device *dev, u8 mode)
{
  CHECK_DEV_STATE_STANDBY(dev);
  imx479_set_mipi_test_mode(mode);
}

void imx479_do_config_resync(struct imx4x9_device *dev)
{
  CHECK_DEV_STATE_STANDBY(dev);
  imx479_config_resync();
}

void imx479_do_set_ref_trigger_count(struct imx4x9_device *dev, u8 num)
{
  CHECK_DEV_STATE_STANDBY(dev);
  imx479_set_ref_trigger_count(num);
}

void imx479_do_set_hard_distmask(struct imx4x9_device *dev, u16 msk)
{
  CHECK_DEV_STATE_STANDBY(dev);
  imx479_set_hard_distmask(msk);
}

void imx479_do_config_contexts(struct imx4x9_device *dev, bool mdir)
{
  CHECK_DEV_STATE_STANDBY(dev);
  imx479_config_contexts(mdir);
}
// --------------------------------------------------------


/// @brief IMX459 supported operation functions table
static struct imx4x9_ops imx459_operations = {
  .configure_presets = imx459_do_configure_presets,
  .get_devsts = imx459_do_get_devsts,
  .set_standby_state = imx459_do_set_standby_state,
  .set_active_state = imx459_do_set_active_state,
  .digital_test = imx459_do_digital_test,
  .analog_test = imx459_do_analog_test,
  .set_test_mode = imx459_do_set_test_mode,
  .set_ref_trigger_count = imx459_do_set_ref_trigger_count,
  .config_resync = imx459_do_config_resync,
  .config_contexts = NULL,
  .set_distmask = NULL,
};

/// @brief IMX459 device struct
static struct imx4x9_device imx459_dev = {
  .state = SONY_IMX4x9_DEVSTS_INITIAL,
  .operations = &imx459_operations
};

/// @brief IMX479 supported operation functions table
static struct imx4x9_ops imx479_operations = {
  .configure_presets = imx479_do_configure_presets,
  .get_devsts = imx479_do_get_devsts,
  .set_standby_state = imx479_do_set_standby_state,
  .set_active_state = imx479_do_set_active_state,
  .digital_test = imx479_do_digital_test,
  .analog_test = imx479_do_analog_test,
  .set_test_mode = imx479_do_set_test_mode,
  .set_ref_trigger_count = imx479_do_set_ref_trigger_count,
  .config_resync = imx479_do_config_resync,
  .config_contexts = imx479_do_config_contexts,
  .set_distmask = imx479_do_set_hard_distmask
};

/// @brief IMX479 device struct
static struct imx4x9_device imx479_dev = {
  .state = SONY_IMX4x9_DEVSTS_INITIAL,
  .operations = &imx479_operations
};
