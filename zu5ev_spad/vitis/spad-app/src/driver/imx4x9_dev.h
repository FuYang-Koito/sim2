
#pragma once

#include <stdbool.h>
#include "xil_types.h"
#include "xstatus.h"

#define SONY_IMX4x9_DEVSTS_INITIAL    (0x00)
#define SONY_IMX4x9_DEVSTS_STANDBY    (0x01)
#define SONY_IMX4x9_DEVSTS_INITIAL2   (0x02)
#define SONY_IMX4x9_DEVSTS_ACTIVE     (0x03)
#define SONY_IMX4x9_DEVSTS_TERMINATE  (0x04)
#define SONY_IMX4x9_DEVSTS_DIG_TEST   (0x05)
#define SONY_IMX4x9_DEVSTS_ANA_TEST   (0x06)

struct imx4x9_ops;

/// @brief IMX device struct
struct imx4x9_device {
  u32 state;
  struct imx4x9_ops *operations;
};

/// @brief IMX device functions
struct imx4x9_ops {
  void(*configure_presets)(struct imx4x9_device *);
  u8(*get_devsts)(struct imx4x9_device *);
  int(*set_standby_state)(struct imx4x9_device *);
  int(*set_active_state)(struct imx4x9_device *);
  void(*digital_test)(struct imx4x9_device *);
  void(*analog_test)(struct imx4x9_device *);
  void(*set_ref_trigger_count)(struct imx4x9_device *, u8);
  void(*set_distmask)(struct imx4x9_device *, u16);
  void(*set_test_mode)(struct imx4x9_device *, u8);
  void(*config_resync)(struct imx4x9_device *);
  void(*config_contexts)(struct imx4x9_device *, bool);
};

/// @brief Probed IMX device instance
extern struct imx4x9_device *imx4x9_spad_dev;

/// @brief Probe connected IMX device and return a pointer to it if possible
/// @return pointer to a detected IMX device
struct imx4x9_device *imx4x9_deivce_probe(void);

/// @brief Start a power on sequence for given IMX deivce
/// @param dev pointer to a IMX SPAD device
int imx4x9_powerup_sequence(struct imx4x9_device *dev);

/// @brief Run preset config for selected IMX device
static inline void imx4x9_operation_mode_config()
{
  imx4x9_spad_dev->operations->configure_presets(imx4x9_spad_dev);
}

/// @brief Run config resync for selected IMX device
static inline void imx4x9_config_resync() {
  imx4x9_spad_dev->operations->config_resync(imx4x9_spad_dev);
}

/// @brief Set selected IMX device state to active
static inline void imx4x9_set_active_state() {
  imx4x9_spad_dev->operations->set_active_state(imx4x9_spad_dev);
}

/// @brief Set selected IMX device state to standy
static inline void imx4x9_set_standby_state() {
  imx4x9_spad_dev->operations->set_standby_state(imx4x9_spad_dev);
}

/// @brief Set number of REF_TRG to emit
static inline void imx4x9_set_ref_trigger_count(u8 num) {
  // imx4x9_spad_dev->operations->set_ref_trigger_count(imx4x9_spad_dev, num);
}

/// @brief Set SPAD bin hard distance mask
/// @param msk 
static inline void imx4x9_set_distmask(u16 msk) {
  if (msk < 1)
    msk = 1;

  if (msk > 1023)
    msk = 1023;

  imx4x9_spad_dev->operations->set_distmask(imx4x9_spad_dev, msk);
}

static inline bool imx4x9_config_contexts(bool mdir) {
  void(*ccf)(struct imx4x9_device *, bool) = imx4x9_spad_dev->operations->config_contexts;

  if (ccf != NULL) {
    ccf(imx4x9_spad_dev, mdir);
    return true;
  }

  return false;
}