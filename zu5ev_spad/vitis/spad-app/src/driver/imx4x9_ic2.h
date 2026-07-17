
#pragma once

#include <sleep.h>
#include <stdint.h>
#include "xil_types.h"
#include "xiicps.h"
#include "gpio.h"

#define SONY_IMX4x9_IIC_ADDRESS (0x1A)

/// @brief Busy waiting for COMREADY port signal to become high
static inline void wait_for_com_ready(void) {
  while (!get_cis_com_ready())
    usleep(50);
}

/// @brief Busy waiting for COMREADY port signal to become high
static inline int check_com_ready(int timeout) {
  int n = 0;

  while (!get_cis_com_ready() && n++ < timeout)
    usleep(50);

  return n < timeout ? 0 : -1;
}

/// @brief Read variable bytes of data into given buffer from IMX4x9 I2C bus
/// @param inst pointer to i2c driver instance
/// @param reg register address
/// @param buf pointer to buffer data to write to
/// @param n number of bytes to read
/// @return XST_SUCCESS | XST_FAILURE
XStatus XiicRead(XIicPs *inst, u16 reg, u8 *buf, u32 n);

XStatus XiicWrite(XIicPs *inst, u16 reg, const u8 *data, u32 n);

XStatus XiicWriteOne(XIicPs *inst, u16 reg, u8 data);

uint8_t imx4x9_reg_read8(uint16_t addr);

uint16_t imx4x9_reg_read16(uint16_t addr);

uint32_t imx4x9_reg_read32(uint16_t addr);

int imx4x9_reg_try_read8(uint16_t addr, uint8_t *data);

int imx4x9_reg_try_read16(uint16_t addr, uint16_t *data);

int imx4x9_reg_try_read32(uint16_t addr, uint32_t *data);

void imx4x9_reg_write8(uint16_t addr, uint8_t data);

void imx4x9_reg_write16(uint16_t addr, uint16_t data);

void imx4x9_reg_write32(uint16_t addr, uint32_t data);

void imx4x9_write_and_check_8(uint16_t addr, uint8_t data);

void imx4x9_write_and_check_16(uint16_t addr, uint16_t data);

void imx4x9_write_and_check_32(uint16_t addr, uint32_t data);

void imx4x9_write_and_check_24(uint16_t addr, uint32_t data);

int imx4x9_reg_try_write_bytes(uint16_t addr, const uint8_t *data, u32 count);