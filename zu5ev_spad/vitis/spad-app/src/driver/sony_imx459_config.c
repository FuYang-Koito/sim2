#include <sleep.h>
#include <spad_format.h>
#include <xil_printf.h>

#include "sony_imx459.h"
#include "sony_imx459_reg.h"
#include "imx4x9_ic2.h"

static void imx459_cepton_config(void)
{
  xil_printf("Start Cepton specific IMX459 register configuration\r\n");
  imx4x9_write_and_check_8(SONY_IMX459_B_AMBI_I1_REG_OFFSET,
                           SONY_IMX459_B_AMBI_I1_192PIXELS);

  imx4x9_write_and_check_8(SONY_IMX459_B_AMBI_SMPLRATE_REG_OFFSET,
                           SONY_IMX459_B_AMBI_SMPLRATE_1CLK);
  imx4x9_write_and_check_16(SONY_IMX459_B_AMBI_MAX_COUNT_REG_OFFSET, 0x1FF);
  imx4x9_write_and_check_8(SONY_IMX459_B_AMBI_RSHIFT_REG_OFFSET, 0x2);

  // config to array mode
  imx4x9_write_and_check_8(SONY_IMX459_V_ACT_WIDTH_EL_REG_OFFSET, 1);
  imx4x9_write_and_check_8(SONY_IMX459_V_ACT_STEP_EL_REG_OFFSET, 1);

  imx4x9_write_and_check_8(SONY_IMX459_B_AMBI_RSHIFT_REG_OFFSET, 1);

  imx4x9_write_and_check_16(SONY_IMX459_TRG_O0_WIDTH_REG_OFFSET, 3);
  imx4x9_write_and_check_16(SONY_IMX459_TRG_O1_WIDTH_REG_OFFSET, 3);

  imx4x9_write_and_check_8(SONY_IMX459_V_ACT_START_EL_REG_OFFSET, 0);
  imx4x9_write_and_check_8(SONY_IMX459_V_ACT_END_EL_REG_OFFSET, 62);

  imx4x9_write_and_check_16(SONY_IMX459_B_BIAS_REG_OFFSET, 0);
  imx4x9_write_and_check_8(SONY_IMX459_B_SUB_MEAN_REG_OFFSET,
                           SONY_IMX459_B_SUB_MEAN_ON);

  // when TRG_FB is not connected, below registers needs to be set to 0,
  // according to Sony FAE
  {
    imx4x9_write_and_check_8(0x08C0, 0);
    imx4x9_write_and_check_8(0x08C1, 0);
  }

  imx4x9_write_and_check_8(SONY_IMX459_G_OUTPUT_NUM_ECHO_REG_OFFSET,
                           SONY_IMX459_RANGING_MODE_ECHO_PER_PIXEL);
  imx4x9_write_and_check_8(SONY_IMX459_G_OUTPUT_HEAD_0_REG_OFFSET,
                           G_OUTPUT_HEAD_0);
  imx4x9_write_and_check_8(SONY_IMX459_G_OUTPUT_HEAD_1_REG_OFFSET,
                           G_OUTPUT_HEAD_1);
  imx4x9_write_and_check_8(SONY_IMX459_G_OUTPUT_HEAD_2_REG_OFFSET,
                           G_OUTPUT_HEAD_2);
  imx4x9_write_and_check_8(SONY_IMX459_G_OUTPUT_HEAD_3_REG_OFFSET,
                           G_OUTPUT_HEAD_3);
  imx4x9_write_and_check_8(SONY_IMX459_G_OUTPUT_HEAD_4_REG_OFFSET,
                           G_OUTPUT_HEAD_4);
  imx4x9_write_and_check_8(SONY_IMX459_G_OUTPUT_RANGE_PEAK_REG_OFFSET,
                           G_OUTPUT_RANGE_PEAK);
  imx4x9_write_and_check_8(SONY_IMX459_G_OUTPUT_RANGE_HALF_REG_OFFSET,
                           G_OUTPUT_RANGE_HALF);
  imx4x9_write_and_check_8(SONY_IMX459_G_OUTPUT_RANGE_ECHO_REG_OFFSET,
                           G_OUTPUT_RANGE_ECHO);
  imx4x9_write_and_check_8(SONY_IMX459_G_OUTPUT_RANGE_OTHER_REG_OFFSET,
                           G_OUTPUT_RANGE_OTHER);
  imx4x9_write_and_check_8(SONY_IMX459_G_OUTPUT_RANGE_FLAG_REG_OFFSET,
                           G_OUTPUT_RANGE_FLAG);

  imx4x9_write_and_check_8(SONY_IMX459_G_OUTPUT_HIST_TIMEINFO_REG_OFFSET,
                           G_OUTPUT_HIST_TIMEINFO);

  imx4x9_write_and_check_8(SONY_IMX459_DATA_IN_SIZE_MODE_REG_OFFSET,
                           SONY_IMX459_DATA_IN_SIZE_MODE_VAR_LENGTH);
  imx4x9_write_and_check_8(SONY_IMX459_EBD_X_OUT_SIZE_MANUAL_EN_REG_OFFSET,
                           SONY_IMX459_EBD_X_OUT_SIZE_MANUAL_EN_OFF);

  // MIPI clock divided by 2
  imx4x9_write_and_check_8(0x0005, 1);
}

void imx459_operation_mode_config(void)
{
  xil_printf("Start SONY specific IMX459 register configuration\r\n");
  // line mode with 192 pixels, 300m range. 16 shots, MIPI-CSI 4 lanes,
  // 2Gbps/lane
  imx4x9_write_and_check_8(0x7E00, 0xEE);
  imx4x9_write_and_check_16(0x7E02, 0x5A5A);
  imx4x9_write_and_check_8(0x7E04, 0x01);
  usleep(1 * 1000);
  imx4x9_write_and_check_32(0x5F10, 0xD03DEBFA);
  imx4x9_write_and_check_32(0x5F14, 0xBABED442);
  imx4x9_write_and_check_32(0x5F18, 0x9B96B732);
  imx4x9_write_and_check_32(0x5F1C, 0xB9A9747C);
  imx4x9_write_and_check_32(0x5F20, 0xAAD0D8DE);
  imx4x9_write_and_check_32(0x5F24, 0x76363CAA);
  imx4x9_write_and_check_32(0x5F28, 0xEA15D5F7);
  imx4x9_write_and_check_32(0x5F2C, 0x442D0DFF);
  imx4x9_write_and_check_32(0x5F30, 0xFF57A57F);
  imx4x9_write_and_check_32(0x5F34, 0x0000157F);
  imx4x9_write_and_check_32(0x5F38, 0x00000000);
  imx4x9_write_and_check_32(0x5F3C, 0x00000400);
  imx4x9_write_and_check_32(0x5F40, 0xB3E037F8);
  imx4x9_write_and_check_32(0x5F44, 0x67008840);
  imx4x9_write_and_check_32(0x5F48, 0x8B6B54E8);
  imx4x9_write_and_check_32(0x5F4C, 0xD7D201A5);
  imx4x9_write_and_check_32(0x5F50, 0xF7F3E9E5);
  imx4x9_write_and_check_32(0x5F54, 0x0003FFFB);
  imx4x9_write_and_check_32(0x5F58, 0x00000000);
  imx4x9_write_and_check_32(0x5F60, 0x80E65BAA);
  usleep(5 * 1000);
  imx4x9_write_and_check_8(0x5120, 0x05);
  usleep(200 * 1000);
  imx4x9_write_and_check_8(0x7E00, 0xEE);
  imx4x9_write_and_check_16(0x7E02, 0x5A5A);
  imx4x9_write_and_check_8(0x7E04, 0x01);
  usleep(1 * 1000);
  imx4x9_write_and_check_8(0x00CE, 0x03);
  imx4x9_write_and_check_8(0x00CF, 0x03);
  imx4x9_write_and_check_8(0x5072, 0x03);
  imx4x9_write_and_check_8(0x5073, 0x03);
  imx4x9_write_and_check_8(0x0030, 0x07);
  imx4x9_write_and_check_8(0x0033, 0x0B);
  imx4x9_write_and_check_8(0x0034, 0x0B);
  imx4x9_write_and_check_16(0x006C, 0x0000);
  imx4x9_write_and_check_16(0x006E, 0x003B);
  imx4x9_write_and_check_16(0x0070, 0x0000);
  imx4x9_write_and_check_16(0x0072, 0x003B);
  imx4x9_write_and_check_16(0x0044, 0xEC00);
  imx4x9_write_and_check_16(0x0046, 0x3E80);
  imx4x9_write_and_check_16(0x0048, 0x0500);
  imx4x9_write_and_check_16(0x004C, 0x088F);
  imx4x9_write_and_check_16(0x004E, 0x0ACC);
  imx4x9_write_and_check_16(0x0050, 0x088F);
  imx4x9_write_and_check_16(0x0052, 0x0ACC);
  imx4x9_write_and_check_16(0x0054, 0x0799);
  imx4x9_write_and_check_16(0x0056, 0x0A00);
  imx4x9_write_and_check_16(0x0058, 0x0799);
  imx4x9_write_and_check_16(0x005A, 0x0A00);
  imx4x9_write_and_check_16(0x005C, 0x0D1E);
  imx4x9_write_and_check_16(0x005E, 0x0FAE);
  imx4x9_write_and_check_16(0x0060, 0x0D1E);
  imx4x9_write_and_check_16(0x0062, 0x0FAE);
  imx4x9_write_and_check_16(0x0064, 0x3C00);
  imx4x9_write_and_check_16(0x0066, 0x6400);
  imx4x9_write_and_check_16(0x0068, 0x3C00);
  imx4x9_write_and_check_16(0x006A, 0x6400);
  imx4x9_write_and_check_16(0x0074, 0x1847);
  imx4x9_write_and_check_16(0x0076, 0x1DB8);
  imx4x9_write_and_check_16(0x0078, 0x1847);
  imx4x9_write_and_check_16(0x007A, 0x1DB8);
  imx4x9_write_and_check_16(0x007C, 0x1847);
  imx4x9_write_and_check_16(0x007E, 0x1DB8);
  imx4x9_write_and_check_16(0x0080, 0x1847);
  imx4x9_write_and_check_16(0x0082, 0x1DB8);
  imx4x9_write_and_check_16(0x0084, 0x185C);
  imx4x9_write_and_check_16(0x0086, 0x1C70);
  imx4x9_write_and_check_16(0x0088, 0x185C);
  imx4x9_write_and_check_16(0x008A, 0x1C70);
  imx4x9_write_and_check_8(0x01E0, 0x00);
  imx4x9_write_and_check_8(0x01E1, 0x00);
  imx4x9_write_and_check_8(0x01E2, 0x01);
  imx4x9_write_and_check_8(0x01F8, 0x0A);
  imx4x9_write_and_check_8(0x7E00, 0x10);
  imx4x9_write_and_check_8(0x7E04, 0x01);
  usleep(1 * 1000);
  imx4x9_write_and_check_16(0x7E02, 0x0000);
  imx4x9_write_and_check_8(0x1F90, 0xB2);
  imx4x9_write_and_check_8(0x1F91, 0x00);
  imx4x9_write_and_check_8(0x1F92, 0xAA);
  imx4x9_write_and_check_8(0x1F93, 0x09);
  imx4x9_write_and_check_8(0x1F94, 0xB2);
  imx4x9_write_and_check_8(0x1F95, 0x00);
  imx4x9_write_and_check_8(0x1F96, 0xAA);
  imx4x9_write_and_check_8(0x1F97, 0x09);
  imx4x9_write_and_check_8(0x1F98, 0x39);
  imx4x9_write_and_check_8(0x1F99, 0xC7);
  imx4x9_write_and_check_8(0x1F9A, 0x39);
  imx4x9_write_and_check_8(0x1F9B, 0xC7);
  imx4x9_write_and_check_8(0x1F9C, 0xAC);
  imx4x9_write_and_check_8(0x1F9D, 0x8F);
  imx4x9_write_and_check_8(0x1F9E, 0xAC);
  imx4x9_write_and_check_8(0x1F9F, 0x8F);
  imx4x9_write_and_check_8(0x1FA0, 0xE1);
  imx4x9_write_and_check_8(0x1FA1, 0x9C);
  imx4x9_write_and_check_8(0x1FA2, 0xE1);
  imx4x9_write_and_check_8(0x1FA3, 0x9C);
  imx4x9_write_and_check_8(0x1FA4, 0xE1);
  imx4x9_write_and_check_8(0x1FA5, 0x9C);
  imx4x9_write_and_check_8(0x1FA6, 0xE1);
  imx4x9_write_and_check_8(0x1FA7, 0x9C);
  imx4x9_write_and_check_8(0x1FA8, 0x00);
  imx4x9_write_and_check_8(0x1FA9, 0x80);
  imx4x9_write_and_check_8(0x1FAA, 0x00);
  imx4x9_write_and_check_8(0x1FAB, 0x80);
  imx4x9_write_and_check_8(0x1FF0, 0x25);
  imx4x9_write_and_check_8(0x1FF1, 0x01);
  imx4x9_write_and_check_8(0x1FF2, 0x76);
  imx4x9_write_and_check_8(0x1FF3, 0x22);
  imx4x9_write_and_check_8(0x1FE0, 0x70);
  imx4x9_write_and_check_8(0x1FE1, 0x00);
  imx4x9_write_and_check_8(0x1FE2, 0x26);
  imx4x9_write_and_check_8(0x1FE3, 0x21);
  imx4x9_write_and_check_8(0x1FD0, 0x40);
  imx4x9_write_and_check_8(0x1FD1, 0x10);
  imx4x9_write_and_check_8(0x1FD2, 0x46);
  imx4x9_write_and_check_8(0x1FD3, 0x18);
  imx4x9_write_and_check_8(0x1F21, 0xAF);
  imx4x9_write_and_check_32(0x182C, 0x00000000);
  imx4x9_write_and_check_32(0x1830, 0x00000001);
  usleep(1 * 1000);
  imx4x9_write_and_check_8(0x1815, 0x01);
  usleep(1 * 1000);
  imx4x9_write_and_check_8(0x7E00, 0xEE);
  imx4x9_write_and_check_16(0x7E02, 0x5A5A);
  imx4x9_write_and_check_8(0x7E04, 0x01);
  usleep(1 * 1000);
  imx4x9_write_and_check_8(0x0472, 0x01);
  imx4x9_write_and_check_8(0x0473, 0x01);
  imx4x9_write_and_check_8(0x7E00, 0x10);
  imx4x9_write_and_check_8(0x7E04, 0x01);
  usleep(1 * 1000);
  imx4x9_write_and_check_16(0x7E02, 0x0000);
  imx4x9_write_and_check_8(0x7E00, 0xEE);
  imx4x9_write_and_check_16(0x7E02, 0x5A5A);
  imx4x9_write_and_check_8(0x7E04, 0x01);
  usleep(5 * 1000);
  imx4x9_write_and_check_16(0x76DF, 0x0FFF);
  usleep(5 * 1000);
  imx4x9_write_and_check_8(0x783D, 0xFA);
  usleep(5 * 1000);
  imx4x9_write_and_check_8(0x783C, 0x0F);
  imx4x9_write_and_check_32(0x182C, 0xFFFFFFFF);
  imx4x9_write_and_check_32(0x1830, 0x00000001);
  imx4x9_write_and_check_8(0x1815, 0x01);
  imx4x9_write_and_check_8(0x7E00, 0x10);
  imx4x9_write_and_check_8(0x7E04, 0x01);
  usleep(1 * 1000);
  imx4x9_write_and_check_16(0x7E02, 0x0000);
  imx4x9_write_and_check_8(0x0005, 0x00);
  imx4x9_write_and_check_8(0x0006, 0x14);
  imx4x9_write_and_check_8(0x0007, 0x14);
  imx4x9_write_and_check_16(0x000C, 0x00C8);
  imx4x9_write_and_check_8(0x000E, 0x02);
  imx4x9_write_and_check_16(0x0010, 0x00F0);
  imx4x9_write_and_check_8(0x0012, 0x02);
  imx4x9_write_and_check_8(0x0014, 0x01);
  imx4x9_write_and_check_8(0x0015, 0x01);
  imx4x9_write_and_check_8(0x0016, 0x00);
  imx4x9_write_and_check_8(0x0018, 0x01);
  imx4x9_write_and_check_8(0x001A, 0x01);
  imx4x9_write_and_check_24(0x00B0, 0x000000);
  imx4x9_write_and_check_8(0x00B3, 0x00);
  imx4x9_write_and_check_8(0x00C8, 0x03);
  imx4x9_write_and_check_8(0x00C9, 0x03);
  imx4x9_write_and_check_8(0x00CA, 0x03);
  imx4x9_write_and_check_8(0x00CB, 0x03);
  imx4x9_write_and_check_32(0x00D4, 0x000007D0);
  imx4x9_write_and_check_8(0x00DC, 0x01);
  imx4x9_write_and_check_8(0x00DD, 0x01);
  imx4x9_write_and_check_8(0x010C, 0x00);
  imx4x9_write_and_check_8(0x010D, 0x00);
  imx4x9_write_and_check_8(0x010E, 0x00);
  imx4x9_write_and_check_16(0x0110, 0x000C);
  imx4x9_write_and_check_16(0x0112, 0x03FF);
  imx4x9_write_and_check_16(0x0114, 0x0000);
  imx4x9_write_and_check_16(0x0116, 0x01FF);
  imx4x9_write_and_check_16(0x011C, 0x0017);
  imx4x9_write_and_check_16(0x011E, 0x07FF);
  imx4x9_write_and_check_8(0x012A, 0x01);
  imx4x9_write_and_check_8(0x0140, 0x00);
  imx4x9_write_and_check_16(0x0144, 0x0018);
  imx4x9_write_and_check_16(0x0146, 0x07FF);
  imx4x9_write_and_check_16(0x0148, 0x0000);
  imx4x9_write_and_check_16(0x014A, 0x07E7);
  imx4x9_write_and_check_8(0x0150, 0x00);
  imx4x9_write_and_check_8(0x01E0, 0x00);
  imx4x9_write_and_check_8(0x01E1, 0x00);
  imx4x9_write_and_check_8(0x01E2, 0x01);
  imx4x9_write_and_check_8(0x01F8, 0x0A);
  imx4x9_write_and_check_8(0x01F9, 0x01);
  imx4x9_write_and_check_8(0x01FA, 0x01);
  imx4x9_write_and_check_8(0x01FC, 0x01);
  imx4x9_write_and_check_8(0x0300, 0x00);
  imx4x9_write_and_check_8(0x0301, 0x00);
  imx4x9_write_and_check_8(0x0303, 0);
  imx4x9_write_and_check_8(0x0304, 0x00);
  imx4x9_write_and_check_8(0x0305, 0x03);
  imx4x9_write_and_check_8(0x0306, 0x01);
  imx4x9_write_and_check_8(0x0307, 0x00);
  imx4x9_write_and_check_8(0x0309, 0x00);
  imx4x9_write_and_check_8(0x030A, 1);
  imx4x9_write_and_check_8(0x03F0, 0x00);
  imx4x9_write_and_check_8(0x03F4, 0x00);
  imx4x9_write_and_check_8(0x0408, 0x01);
  imx4x9_write_and_check_8(0x0409, 0x01);
  imx4x9_write_and_check_8(0x04AC, 0x03);
  imx4x9_write_and_check_8(0x04AD, 0x03);
  imx4x9_write_and_check_8(0x0800, 0x00);
  imx4x9_write_and_check_8(0x0818, 1);
  imx4x9_write_and_check_8(0x0850, 9);
  imx4x9_write_and_check_8(0x0852, 0x00);
  imx4x9_write_and_check_8(0x0853, 0x00);
  imx4x9_write_and_check_8(0x0854, 5);
  imx4x9_write_and_check_8(0x0856, 5);
  imx4x9_write_and_check_8(0x0857, 0x00);
  imx4x9_write_and_check_8(0x085A, 0x00);
  imx4x9_write_and_check_8(0x087C, 0x37);
  imx4x9_write_and_check_8(0x0884, 0x00);
  imx4x9_write_and_check_8(0x0888, 0x00);
  imx4x9_write_and_check_8(0x0889, 0x00);
  imx4x9_write_and_check_8(0x088C, 0x01);
  imx4x9_write_and_check_8(0x088D, 0x00);
  imx4x9_write_and_check_8(0x0890, 0x00);
  imx4x9_write_and_check_16(0x08A8, 0x00FA);
  imx4x9_write_and_check_16(0x08F8, 0x0010);
  imx4x9_write_and_check_16(0x08FA, 0x0038);
  imx4x9_write_and_check_8(0x08FC, 0x01);
  imx4x9_write_and_check_16(0x08FE, 0x00A8);
  imx4x9_write_and_check_8(0x0900, 0x01);
  imx4x9_write_and_check_16(0x0902, 0x0005);
  imx4x9_write_and_check_16(0x0904, 0x0010);
  imx4x9_write_and_check_16(0x0906, 0x0000);
  imx4x9_write_and_check_8(0x0908, 0x02);
  imx4x9_write_and_check_16(0x090C, 0x0320);
  imx4x9_write_and_check_16(0x0910, 0x0BB8);
  imx4x9_write_and_check_8(0x0912, 0x10);
  imx4x9_write_and_check_8(0x0913, 0x10);
  imx4x9_write_and_check_8(0x0A14, 0x07);
  imx4x9_write_and_check_8(0x0A18, 0x7F);
  imx4x9_write_and_check_8(0x0A1C, 0x07);
  imx4x9_write_and_check_8(0x0A20, 0x00);
  imx4x9_write_and_check_8(0x0A24, 0x00);
  imx4x9_write_and_check_8(0x0A28, 0x00);
  imx4x9_write_and_check_8(0x0A34, 0x0A);
  imx4x9_write_and_check_8(0x0A38, 0x01);
  imx4x9_write_and_check_8(0x0A3C, 0x01);
  imx4x9_write_and_check_8(0x0A40, 0x01);
  imx4x9_write_and_check_8(0x0A44, 0x01);
  imx4x9_write_and_check_8(0x0A48, 0x01);
  imx4x9_write_and_check_8(0x0A50, 0x01);
  imx4x9_write_and_check_8(0x0A51, 0x01);
  imx4x9_write_and_check_8(0x0A52, 0x01);
  imx4x9_write_and_check_8(0x0A53, 0x01);
  imx4x9_write_and_check_8(0x0A54, 0x01);
  imx4x9_write_and_check_8(0x0A58, 0x00);
  imx4x9_write_and_check_16(0x0A5A, 0x000A);
  imx4x9_write_and_check_8(0x0A5C, 0x01);
  imx4x9_write_and_check_8(0x0A60, 0x02);
  imx4x9_write_and_check_8(0x0B10, 0x00);
  imx4x9_write_and_check_8(0x0B11, 0x00);
  imx4x9_write_and_check_16(0x0B14, 0x00FF);
  imx4x9_write_and_check_8(0x0B19, 0x09);
  imx4x9_write_and_check_16(0x0B1A, 0x0106);
  imx4x9_write_and_check_8(0x0B20, 0x00);
  imx4x9_write_and_check_8(0x0B27, 0x00);
  imx4x9_write_and_check_8(0x0B3C, 45);
  imx4x9_write_and_check_8(0x0B3E, 0x00);
  imx4x9_write_and_check_16(0x0B40, 0x000A);
  imx4x9_write_and_check_8(0x0B42, 0x01);
  imx4x9_write_and_check_8(0x0B43, 0x08);
  imx4x9_write_and_check_8(0x0B44, 0x00);
  imx4x9_write_and_check_16(0x0B46, 750);
  imx4x9_write_and_check_8(0x0B48, 5);
  imx4x9_write_and_check_16(0x0B4A, 0x0000);
  imx4x9_write_and_check_16(0x0B4C, 16);
  imx4x9_write_and_check_16(0x0B4E, 0x0000);
  imx4x9_write_and_check_8(0x0B50, 0x00);
  imx4x9_write_and_check_8(0x0B51, 0x00);
  imx4x9_write_and_check_16(0x0B52, 32);
  imx4x9_write_and_check_8(0x2804, 0x01);
  imx4x9_write_and_check_8(0x2860, 0x01);
  imx4x9_write_and_check_8(0x2918, 0x07);
  imx4x9_write_and_check_32(0x291C, 0xFFFFFFFF);
  imx4x9_write_and_check_16(0x2920, 0x03FF);
  imx4x9_write_and_check_8(0x2A20, 0x00);
  imx4x9_write_and_check_8(0x2A2C, 0x00);
  imx4x9_write_and_check_8(0x2A30, 0x01);
  imx4x9_write_and_check_8(0x2A32, 0x00);
  imx4x9_write_and_check_32(0x2A3C, 0x001FFFFF);
  imx4x9_write_and_check_16(0x2A40, 0x0000);

  imx459_cepton_config();
  imx459_config_resync();
}
