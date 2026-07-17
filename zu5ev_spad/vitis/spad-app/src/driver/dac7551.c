/*
 * dac7551.c
 *
 *  Created on: Sep 11, 2020
 *      Author: cepton
 */

#include "dac7551.h"
#include <string.h>
#include <stdio.h>
#include <assert.h>

#define DAC7551_PERFORM_READBACK_VERIFICATION (1)

static XStatus writeCmd_SingleShot(XSpiPs *SpiPtr, u8 Cmd, u16 Data);
static XStatus writeCmd_ReadAfterWrite(XSpiPs* SpiPtr, u8 Cmd, u16 Data);

XStatus DAC_WriteCmd(XSpiPs* SpiPtr, u8 Cmd, u16 Data) {
#if DAC7551_PERFORM_READBACK_VERIFICATION
  return writeCmd_ReadAfterWrite(SpiPtr, Cmd, Data);
#else
  return writeCmd_SingleShot(SpiPtr, Cmd, Data);
#endif
}

XStatus writeCmd_SingleShot(XSpiPs *SpiPtr, u8 Cmd, u16 Data) {
  u8 SpiCmd[4];
  u16 DacCmd = ((Cmd & DAC_CMD_MASK) << 12) | (Data & DAC_DATA_MASK);

  SpiCmd[0] = (DacCmd >> 8) & 0xFF;
  SpiCmd[1] = (DacCmd & 0xFF);

  return XSpiPs_PolledTransfer(SpiPtr, SpiCmd, NULL, 2);
}

XStatus writeCmd_ReadAfterWrite(XSpiPs* SpiPtr, u8 Cmd, u16 Data) {
  // Compares readback result after 16-cycle latency:
  // if match, then ok.
  // if not match, then retry if attempts remaining, else return failure.

  // WARNING: the same command is issued for write twice in a row:
  // we only check if the first command is OK, assume the second is OK too.

  int const maxAttemptCount = 3;
  u16 DacCmd = ((Cmd & DAC_CMD_MASK) << 12) | (Data & DAC_DATA_MASK);

  for (int attemptCount = 0; attemptCount < maxAttemptCount; attemptCount++) {
    u8 SpiCmd[4];
    u8 RdBack[4];

    // Issue the same command twice:
    // - first time to instruct SPI slave
    // - second time to wait while reading back first instruction
    for (int base = 0; base < 2; base++) {
      SpiCmd[2*base + 0] = (DacCmd >> 8) & 0xFF;
      SpiCmd[2*base + 1] = (DacCmd >> 0) & 0xFF;
    }

    XStatus res = XSpiPs_PolledTransfer(SpiPtr, SpiCmd, RdBack, 4);
    if (res != XST_SUCCESS) {
      break;
    } else if (0 != memcmp(SpiCmd, RdBack+2, 2)) {
      // an error occurred in transmission: retry.
#ifndef NDEBUG
      printf("ERROR: dac7551: mismatch observed between read and written data: \r\n");
      printf("- DacCmd = LSB| %x %x       |MSB \r\n", ((DacCmd >> 0) & 0xFF), ((DacCmd >> 8) & 0xFF));
      printf("- SpiCmd = LSB| %x %x %x %x |MSB \r\n", SpiCmd[0], SpiCmd[1], SpiCmd[2], SpiCmd[3]);
      printf("- RdBack = LSB| %x %x %x %x |MSB \r\n", RdBack[0], RdBack[1], RdBack[2], RdBack[3]);
#endif
      continue;
    } else {
      // transaction was totally successful.
      // printf("SPIDI: success! \r\n");
      // printf("- DacCmd = LSB| %x %x       |MSB \r\n", ((DacCmd >> 0) & 0xFF), ((DacCmd >> 8) & 0xFF));
      // printf("- SpiCmd = LSB| %x %x %x %x |MSB \r\n", SpiCmd[0], SpiCmd[1], SpiCmd[2], SpiCmd[3]);
      // printf("- RdBack = LSB| %x %x %x %x |MSB \r\n", RdBack[0], RdBack[1], RdBack[2], RdBack[3]);
      return res;
    }
  }

  return XST_SEND_ERROR;
}