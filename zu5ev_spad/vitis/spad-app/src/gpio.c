#include <gpio.h>

#define MIO_PIN8_COIL_MUTE      8   // output
#define MIO_PIN10_COIL_STANDBYN 10  // output

#define MIO_PIN21_LASER_32V     21 // output
#define MIO_PIN22_CIS_VOP       22 // output
#define MIO_PIN23_OPTIC_5V      23 // output
#define MIO_PIN25_ENCODER_CAL   25 // output

#define MIO_PIN52_CIS_POREN     52 // output
#define MIO_PIN53_CIS_XCLR      53 // output
#define MIO_PIN54_CIS_TENABLE   54 // output
#define MIO_PIN55_CIS_XERROR    55 // input
#define MIO_PIN56_CIS_COMREADY  56 // input
#define MIO_PIN57_CIS_READY     57 // input
#define MIO_PIN58_CIS_VEX       58 // output

#define PININ(p)       { .pin = (p), .dir = 0, .initval = 0 }
#define PINOUT(p, iv)  { .pin = (p), .dir = 1, .initval = (iv) }

enum GpioDirection {
  In = 0,
  Out = 1
};

typedef struct {
  u32  pin;
  u32  dir;
  u32  initval;
} GpioPinInit;

static const GpioPinInit GpioPinsInits[] = {
    PINOUT(MIO_PIN8_COIL_MUTE, 0),
    PINOUT(MIO_PIN10_COIL_STANDBYN, 1),
    PINOUT(MIO_PIN21_LASER_32V, 0),
    PINOUT(MIO_PIN22_CIS_VOP, 0),
    PINOUT(MIO_PIN23_OPTIC_5V, 0),
    PINOUT(MIO_PIN25_ENCODER_CAL, 1),
    PINOUT(MIO_PIN52_CIS_POREN, 0),
    PINOUT(MIO_PIN53_CIS_XCLR, 0),
    PINOUT(MIO_PIN54_CIS_TENABLE, 0),
    PININ(MIO_PIN55_CIS_XERROR),
    PININ(MIO_PIN56_CIS_COMREADY),
    PININ(MIO_PIN57_CIS_READY),
    PINOUT(MIO_PIN58_CIS_VEX, 0),
    PINOUT(GPIO_EMIO_CSI_TRIGGER_ID, 0),
    PINOUT(GPIO_EMIO_PS_SYSTEM_CONFIG_DONE_ID, 0),
    PINOUT(GPIO_EMIO_SPAD_SUBSYS_VOLT_EN_ID, 0),
    PINOUT(GPIO_EMIO_ERROR_STATUS_ID, 0),
};

static const u32 GpioPinsCount = sizeof(GpioPinsInits) / sizeof(GpioPinsInits[0]);

extern XGpioPs gpio_ps;

void gpio_pins_init(XGpioPs *inst) {
  const GpioPinInit *p;

  for (int i = 0; i < GpioPinsCount; i++) {
    p = &GpioPinsInits[i];

    // set the pin direction
    XGpioPs_SetDirectionPin(inst, p->pin, p->dir);

    if (p->dir == Out) {
      // write the initial pin level
      XGpioPs_WritePin(inst, p->pin, p->initval);
      // set pin output enable
      XGpioPs_SetOutputEnablePin(inst, p->pin, 1);
    }
  }
}

void gpio_set(int id, int level)
{
  XGpioPs_WritePin(&gpio_ps, id, level);
}

int gpio_get(int id)
{
  return XGpioPs_ReadPin(&gpio_ps, id);
}

void set_laser_power(bool e) {
  XGpioPs_WritePin(&gpio_ps, MIO_PIN21_LASER_32V, e ? 1 : 0);
}

void set_cis_vop(bool e) {
  XGpioPs_WritePin(&gpio_ps, MIO_PIN22_CIS_VOP, e ? 1 : 0);
}

void set_optic_power(bool e) {
  XGpioPs_WritePin(&gpio_ps, MIO_PIN23_OPTIC_5V, e ? 1 : 0);
}

void set_encoder_calib(bool e) {
  XGpioPs_WritePin(&gpio_ps, MIO_PIN25_ENCODER_CAL, e ? 1 : 0);
}

void set_cis_poren(bool e) {
  XGpioPs_WritePin(&gpio_ps, MIO_PIN52_CIS_POREN, e ? 1 : 0);
}

void set_cis_xclr(bool e) {
  XGpioPs_WritePin(&gpio_ps, MIO_PIN53_CIS_XCLR, e ? 1 : 0);
}

void set_cis_tenable(bool e) {
  XGpioPs_WritePin(&gpio_ps, MIO_PIN54_CIS_TENABLE, e ? 1 : 0);
}

void set_cis_vex(bool e) {
  XGpioPs_WritePin(&gpio_ps, MIO_PIN58_CIS_VEX, e ? 1 : 0);
}

bool get_cis_xerror() {
  return XGpioPs_ReadPin(&gpio_ps, MIO_PIN55_CIS_XERROR) != 0;
}

bool get_cis_com_ready() {
  return XGpioPs_ReadPin(&gpio_ps, MIO_PIN56_CIS_COMREADY) != 0;
}

bool get_cis_ready() {
  return XGpioPs_ReadPin(&gpio_ps, MIO_PIN57_CIS_READY) != 0;
}
