/*
 * dac_AD5689.c
 *
 *  Created on: Sep 16, 2020
 *      Author: cepton
 */

#include "dac_AD5689.h"

#include <assert.h>

void DAC_AD_WriteCmd(XSpiPs *SpiPtr, u8 Cmd, u8 Chnl, u16 Data)
{
  u8 SpiCmd[3];
  u32 CmdCode = ((Cmd & DAC_AD_CMD_MASK) << 4) | (Chnl & DAC_AD_CHL_MASK);
  u32 DacCmd  = (CmdCode << 16) | Data;

  SpiCmd[0] = (DacCmd >> 16) & 0xFF;
  SpiCmd[1] = (DacCmd >> 8) & 0xFF;
  SpiCmd[2] = DacCmd & 0xFF;

  s32 result = XSpiPs_PolledTransfer(SpiPtr, SpiCmd, NULL, 3);
  assert(result == XST_SUCCESS);
}
