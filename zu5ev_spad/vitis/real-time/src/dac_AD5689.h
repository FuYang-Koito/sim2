/*
 * dac_AD5689.h
 *
 *  Created on: Sep 16, 2020
 *      Author: cepton
 */

#ifndef SRC_DAC_AD5689_H_
#define SRC_DAC_AD5689_H_

#include "xspips.h"

#define DAC_AD_CMD_MASK 0x0F
#define DAC_AD_CHL_MASK 0x0F

#define DAC_AD_DATA_MASK 0xFFFF

// commands
#define DAC_AD_CHL_A 0x1
#define DAC_AD_CHL_B 0x8

#define DAC_AD_CHL_AB (DAC_AD_CHL_A | DAC_AD_CHL_B)

#define DAC_AD_CMD_NOOP 0x0
#define DAC_AD_CMD_WR_IN_REG \
  0x1  // Write to Input Register n (dependent on LDAC)
#define DAC_AD_CMD_WR_DAC_REG \
  0x2  // Update DAC Register n with contents of Input Register n
#define DAC_AD_CMD_WR_CHL_REG    0x3  // Write to and update DAC Channel n
#define DAC_AD_CMD_PWR_ON_OFF    0x4  // Power down/power up DAC
#define DAC_AD_CMD_HW_LDAC_MASK  0x5
#define DAC_AD_CMD_SOFT_RESET    0x6
#define DAC_AD_CMD_INT_REF_SETUP 0x7
#define DAC_AD_CMD_DCEN_SETUP    0x8
#define DAC_AD_CMD_READBACK_EN   0x9

void DAC_AD_WriteCmd(XSpiPs *SpiPtr, u8 Cmd, u8 Chnl, u16 Data);

#endif /* SRC_DAC_AD5689_H_ */
