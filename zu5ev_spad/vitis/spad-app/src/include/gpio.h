#pragma once

#include <stdbool.h>
#include <xgpiops.h>

#define GPIO_EMIO_CSI_TRIGGER_ID           78
#define GPIO_EMIO_PS_SYSTEM_CONFIG_DONE_ID 79
#define GPIO_EMIO_SPAD_SUBSYS_VOLT_EN_ID   80
#define GPIO_EMIO_ERROR_STATUS_ID          81

void gpio_set(int id, int level);
int gpio_get(int id);

/// @brief Initialize the GPIO pins used by system
/// @param inst pointer to the XGpioPs instance
/// @return None
void gpio_pins_init(XGpioPs *inst);

void set_laser_power(bool e);

void set_cis_vop(bool e);

void set_optic_power(bool e);

void set_encoder_calib(bool e);

void set_cis_poren(bool e);

void set_cis_xclr(bool e);

void set_cis_tenable(bool e);

void set_cis_vex(bool e);

bool get_cis_xerror();

bool get_cis_com_ready();

bool get_cis_ready();