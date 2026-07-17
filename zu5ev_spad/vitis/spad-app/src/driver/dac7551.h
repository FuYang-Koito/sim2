/*
 * dac7551.h
 *
 *  Created on: Sep 11, 2020
 *      Author: cepton
 */

#ifndef SRC_DAC7551_H_
#define SRC_DAC7551_H_

#include <xspips.h>

/**
* DAC command format:
*    D15 | D14 | D13 | D12 | D11~D10 | description
*    ----------------------------------------------------
*    X   | X   |  0  |  0  |   data  |  Normal mode
*    X   | X   |  0  |  1  |   X     |  Powerdown 1k Ohm
*    X   | X   |  1  |  0  |   X     |  Powerdown 100k Ohm
*    X   | X   |  1  |  1  |   X     |  Powerdown Hi-Z
*
*    VOUT = 2 * VREFL + (VREFH * VREFL) * D(data) / 4096
* */

#define DAC_CMD_AMP 0x0
#define DAC_CMD_PWR_DOWN_1K 0x1
#define DAC_CMD_PWR_DOWN_100K 0x2
#define DAC_CMD_PWR_DOWN_HI_Z 0x3
#define DAC_CMD_MASK 0x3

#define DAC_DATA_MASK 0x0FFF  // 12 bits

/**
 * This function write Amp value to DAC dac7551 via SPI
 *
 * @param SpiPtr is the SPI driver instance
 * @param Cmd is the command bits for SPI command
 * @param Data is the command data
 *
 * @return
 * 	- XST_SUCCESS
 * 	- XST_FAILURE
 * */
XStatus DAC_WriteCmd(XSpiPs *SpiPtr, u8 Cmd, u16 Data);

#endif /* SRC_DAC7551_H_ */