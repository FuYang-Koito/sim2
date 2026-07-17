#include <sleep.h>
#include <spad_format.h>
#include <xil_printf.h>

#include "imx4x9_ic2.h"
#include "sony_imx479.h"
#include "sony_imx479_reg.h"

/// @brief V binning factor register base offsets for all 4 context groups
const static u16 V_BINNING_FACTOR_REG_GROUP_OFFSETS[4] = {
    SONY_IMX479_V_BINNING_FACTOR_0_A_REG_OFFSET,
    SONY_IMX479_V_BINNING_FACTOR_0_B_REG_OFFSET,
    SONY_IMX479_V_BINNING_FACTOR_0_C_REG_OFFSET,
    SONY_IMX479_V_BINNING_FACTOR_0_D_REG_OFFSET,
};

/// @brief Set all vertical binning factors to 3 SPAD elements
static void imx479_set_v_binning_factors(void)
{
  for (int q = 0; q < 1; q++) {
    u16 reg_offset = V_BINNING_FACTOR_REG_GROUP_OFFSETS[q];

    for (u16 i = 0; i < SONY_IMX479_ACTIVE_REGION_COUNT; i++) {
      imx4x9_write_and_check_8(reg_offset + i, 0x0);
    }
  }
}

/// @brief Enable field outputs in ranging mode data 
static void imx479_set_g2_output_enables(void)
{
  imx4x9_write_and_check_8(SONY_IMX479_R_OUTPUT_HEAD_0_REG_OFFSET,
                           G2_OUTPUT_HEAD_0);

  imx4x9_write_and_check_8(SONY_IMX479_R_OUTPUT_HEAD_1_REG_OFFSET,
                           G2_OUTPUT_HEAD_1);

  imx4x9_write_and_check_8(SONY_IMX479_R_OUTPUT_HEAD_2_REG_OFFSET,
                           G2_OUTPUT_HEAD_2);

  imx4x9_write_and_check_8(SONY_IMX479_R_OUTPUT_HEAD_3_REG_OFFSET,
                           G2_OUTPUT_HEAD_3);

  imx4x9_write_and_check_8(SONY_IMX479_OUTPUT_RANGE_PEAK_AMPLITUDE_REG_OFFSET,
                           G2_OUTPUT_RANGE_PEAK_AMPLITUDE);

  imx4x9_write_and_check_8(SONY_IMX479_OUTPUT_RANGE_LEADINGEDGE_REG_OFFSET,
                           G2_OUTPUT_RANGE_LEADINGEDGE);

  imx4x9_write_and_check_8(SONY_IMX479_OUTPUT_RANGE_TRAILINGEDGE_REG_OFFSET,
                           G2_OUTPUT_RANGE_TRAILINGEDGE);

  imx4x9_write_and_check_8(SONY_IMX479_OUTPUT_RANGE_ECHO_START_REG_OFFSET,
                           G2_OUTPUT_RANGE_ECHO_START);

  imx4x9_write_and_check_8(SONY_IMX479_OUTPUT_RANGE_PEAK_START_REG_OFFSET,
                           G2_OUTPUT_RANGE_PEAK_START);

  imx4x9_write_and_check_8(SONY_IMX479_OUTPUT_RANGE_PEAK_END_REG_OFFSET,
                           G2_OUTPUT_RANGE_PEAK_END);

  imx4x9_write_and_check_8(SONY_IMX479_OUTPUT_RANGE_FWHM_START_REG_OFFSET,
                           G2_OUTPUT_RANGE_FWHM_START);

  imx4x9_write_and_check_8(SONY_IMX479_OUTPUT_RANGE_FWHM_FRAC_START_REG_OFFSET,
                           G2_OUTPUT_RANGE_FWHM_FRAC_START);

  imx4x9_write_and_check_8(SONY_IMX479_OUTPUT_RANGE_FWHM_END_REG_OFFSET,
                           G2_OUTPUT_RANGE_FWHM_END);

  imx4x9_write_and_check_8(SONY_IMX479_OUTPUT_RANGE_FWHM_FRAC_END_REG_OFFSET,
                           G2_OUTPUT_RANGE_FWHM_FRAC_END);

  imx4x9_write_and_check_8(SONY_IMX479_OUTPUT_RANGE_ECHO_END_REG_OFFSET,
                           G2_OUTPUT_RANGE_ECHO_END);

  imx4x9_write_and_check_8(SONY_IMX479_R_OUTPUT_RANGE_DET_TH_REG_OFFSET,
                           G2_OUTPUT_RANGE_DET_TH);

  imx4x9_write_and_check_8(SONY_IMX479_R_OUTPUT_RANGE_JDG_TH_REG_OFFSET,
                           G2_OUTPUT_RANGE_JDG_TH);

  imx4x9_write_and_check_8(SONY_IMX479_R_OUTPUT_RANGE_INTERFERENCE_REG_OFFSET,
                           G2_OUTPUT_RANGE_INTERFERENCE);

  imx4x9_write_and_check_8(SONY_IMX479_R_OUTPUT_RANGE_FLAG_REG_OFFSET,
                           G2_OUTPUT_RANGE_FLAG);
}

static void imx479_config_ambient_mode(void)
{
  imx4x9_write_and_check_24(SONY_IMX479_R_LUT_AMBI_X_0_REG_OFFSET, 1);
  imx4x9_write_and_check_24(SONY_IMX479_R_LUT_AMBI_X_1_REG_OFFSET, 2);
  imx4x9_write_and_check_24(SONY_IMX479_R_LUT_AMBI_X_2_REG_OFFSET, 2);
  imx4x9_write_and_check_24(SONY_IMX479_R_LUT_AMBI_X_3_REG_OFFSET, 3);
  imx4x9_write_and_check_24(SONY_IMX479_R_LUT_AMBI_X_4_REG_OFFSET, 5);
  imx4x9_write_and_check_24(SONY_IMX479_R_LUT_AMBI_X_5_REG_OFFSET, 6);
  imx4x9_write_and_check_24(SONY_IMX479_R_LUT_AMBI_X_6_REG_OFFSET, 8);
  imx4x9_write_and_check_24(SONY_IMX479_R_LUT_AMBI_X_7_REG_OFFSET, 11);
  imx4x9_write_and_check_24(SONY_IMX479_R_LUT_AMBI_X_8_REG_OFFSET, 15);
  imx4x9_write_and_check_24(SONY_IMX479_R_LUT_AMBI_X_9_REG_OFFSET, 21);
  imx4x9_write_and_check_24(SONY_IMX479_R_LUT_AMBI_X_10_REG_OFFSET, 28);
  imx4x9_write_and_check_24(SONY_IMX479_R_LUT_AMBI_X_11_REG_OFFSET, 38);
  imx4x9_write_and_check_24(SONY_IMX479_R_LUT_AMBI_X_12_REG_OFFSET, 52);
  imx4x9_write_and_check_24(SONY_IMX479_R_LUT_AMBI_X_13_REG_OFFSET, 70);
  imx4x9_write_and_check_24(SONY_IMX479_R_LUT_AMBI_X_14_REG_OFFSET, 95);
  imx4x9_write_and_check_24(SONY_IMX479_R_LUT_AMBI_X_15_REG_OFFSET, 128);
  imx4x9_write_and_check_24(SONY_IMX479_R_LUT_AMBI_X_16_REG_OFFSET, 173);
  imx4x9_write_and_check_24(SONY_IMX479_R_LUT_AMBI_X_17_REG_OFFSET, 235);
  imx4x9_write_and_check_24(SONY_IMX479_R_LUT_AMBI_X_18_REG_OFFSET, 318);
  imx4x9_write_and_check_24(SONY_IMX479_R_LUT_AMBI_X_19_REG_OFFSET, 431);
  imx4x9_write_and_check_24(SONY_IMX479_R_LUT_AMBI_X_20_REG_OFFSET, 583);
  imx4x9_write_and_check_24(SONY_IMX479_R_LUT_AMBI_X_21_REG_OFFSET, 790);
  imx4x9_write_and_check_24(SONY_IMX479_R_LUT_AMBI_X_22_REG_OFFSET, 1069);
  imx4x9_write_and_check_24(SONY_IMX479_R_LUT_AMBI_X_23_REG_OFFSET, 1448);
  imx4x9_write_and_check_24(SONY_IMX479_R_LUT_AMBI_X_24_REG_OFFSET, 1961);
  imx4x9_write_and_check_24(SONY_IMX479_R_LUT_AMBI_X_25_REG_OFFSET, 2656);
  imx4x9_write_and_check_24(SONY_IMX479_R_LUT_AMBI_X_26_REG_OFFSET, 3597);
  imx4x9_write_and_check_24(SONY_IMX479_R_LUT_AMBI_X_27_REG_OFFSET, 4871);
  imx4x9_write_and_check_24(SONY_IMX479_R_LUT_AMBI_X_28_REG_OFFSET, 6597);
  imx4x9_write_and_check_24(SONY_IMX479_R_LUT_AMBI_X_29_REG_OFFSET, 8933);
  imx4x9_write_and_check_24(SONY_IMX479_R_LUT_AMBI_X_30_REG_OFFSET, 12098);
  imx4x9_write_and_check_24(SONY_IMX479_R_LUT_AMBI_X_31_REG_OFFSET, 16384);

  imx4x9_write_and_check_16(SONY_IMX479_R_LUT_AMBI_Y_0_REG_OFFSET, 0);
  imx4x9_write_and_check_16(SONY_IMX479_R_LUT_AMBI_Y_1_REG_OFFSET, 0);
  imx4x9_write_and_check_16(SONY_IMX479_R_LUT_AMBI_Y_2_REG_OFFSET, 1);
  imx4x9_write_and_check_16(SONY_IMX479_R_LUT_AMBI_Y_3_REG_OFFSET, 1);
  imx4x9_write_and_check_16(SONY_IMX479_R_LUT_AMBI_Y_4_REG_OFFSET, 1);
  imx4x9_write_and_check_16(SONY_IMX479_R_LUT_AMBI_Y_5_REG_OFFSET, 2);
  imx4x9_write_and_check_16(SONY_IMX479_R_LUT_AMBI_Y_6_REG_OFFSET, 2);
  imx4x9_write_and_check_16(SONY_IMX479_R_LUT_AMBI_Y_7_REG_OFFSET, 3);
  imx4x9_write_and_check_16(SONY_IMX479_R_LUT_AMBI_Y_8_REG_OFFSET, 4);
  imx4x9_write_and_check_16(SONY_IMX479_R_LUT_AMBI_Y_9_REG_OFFSET, 5);
  imx4x9_write_and_check_16(SONY_IMX479_R_LUT_AMBI_Y_10_REG_OFFSET, 6);
  imx4x9_write_and_check_16(SONY_IMX479_R_LUT_AMBI_Y_11_REG_OFFSET, 7);
  imx4x9_write_and_check_16(SONY_IMX479_R_LUT_AMBI_Y_12_REG_OFFSET, 9);
  imx4x9_write_and_check_16(SONY_IMX479_R_LUT_AMBI_Y_13_REG_OFFSET, 10);
  imx4x9_write_and_check_16(SONY_IMX479_R_LUT_AMBI_Y_14_REG_OFFSET, 12);
  imx4x9_write_and_check_16(SONY_IMX479_R_LUT_AMBI_Y_15_REG_OFFSET, 15);
  imx4x9_write_and_check_16(SONY_IMX479_R_LUT_AMBI_Y_16_REG_OFFSET, 18);
  imx4x9_write_and_check_16(SONY_IMX479_R_LUT_AMBI_Y_17_REG_OFFSET, 22);
  imx4x9_write_and_check_16(SONY_IMX479_R_LUT_AMBI_Y_18_REG_OFFSET, 26);
  imx4x9_write_and_check_16(SONY_IMX479_R_LUT_AMBI_Y_19_REG_OFFSET, 31);
  imx4x9_write_and_check_16(SONY_IMX479_R_LUT_AMBI_Y_20_REG_OFFSET, 37);
  imx4x9_write_and_check_16(SONY_IMX479_R_LUT_AMBI_Y_21_REG_OFFSET, 44);
  imx4x9_write_and_check_16(SONY_IMX479_R_LUT_AMBI_Y_22_REG_OFFSET, 53);
  imx4x9_write_and_check_16(SONY_IMX479_R_LUT_AMBI_Y_23_REG_OFFSET, 63);
  imx4x9_write_and_check_16(SONY_IMX479_R_LUT_AMBI_Y_24_REG_OFFSET, 75);
  imx4x9_write_and_check_16(SONY_IMX479_R_LUT_AMBI_Y_25_REG_OFFSET, 90);
  imx4x9_write_and_check_16(SONY_IMX479_R_LUT_AMBI_Y_26_REG_OFFSET, 107);
  imx4x9_write_and_check_16(SONY_IMX479_R_LUT_AMBI_Y_27_REG_OFFSET, 127);
  imx4x9_write_and_check_16(SONY_IMX479_R_LUT_AMBI_Y_28_REG_OFFSET, 151);
  imx4x9_write_and_check_16(SONY_IMX479_R_LUT_AMBI_Y_29_REG_OFFSET, 180);
  imx4x9_write_and_check_16(SONY_IMX479_R_LUT_AMBI_Y_30_REG_OFFSET, 214);
  imx4x9_write_and_check_16(SONY_IMX479_R_LUT_AMBI_Y_31_REG_OFFSET, 255);

  imx4x9_write_and_check_8(SONY_IMX479_R_AMBI_PIX_NUM_REG_OFFSET,	0x1);
  imx4x9_write_and_check_8(SONY_IMX479_R_AMBI_SMPLRATE_REG_OFFSET,	0x0);
  imx4x9_write_and_check_16(SONY_IMX479_R_AMBI_MAXCOUNT_REG_OFFSET, 0x7FF);
  imx4x9_write_and_check_8(SONY_IMX479_R_AMBI_COMPRESS_EN_REG_OFFSET,	0x1);
}

static void imx479_cepton_config(void)
{
  // Ambient ligh aquisition config
  imx4x9_write_and_check_8(SONY_IMX479_R_AMBI_PIX_NUM_REG_OFFSET, 0);
  imx4x9_write_and_check_8(SONY_IMX479_R_AMBI_SMPLRATE_REG_OFFSET, 0);
  imx4x9_write_and_check_16(SONY_IMX479_R_AMBI_MAXCOUNT_REG_OFFSET, 0x7FF);

  imx4x9_write_and_check_16(SONY_IMX479_TRG_O0_WIDTH_REG_OFFSET, 12 * 2);
  imx4x9_write_and_check_16(SONY_IMX479_TRG_O1_WIDTH_REG_OFFSET, 12 * 2);

  imx4x9_write_and_check_8(SONY_IMX479_R_OUTPUT_NUM_ECHO_A_REG_OFFSET,
                           ECHO_PER_PIXEL);

  imx4x9_write_and_check_8(SONY_IMX479_R_OUTPUT_NUM_ECHO_B_REG_OFFSET,
                           ECHO_PER_PIXEL);

  /// @note Raw data line output is disabled by default
  // imx4x9_write_and_check_8(SONY_IMX479_RAW_OUT_EN_REG_OFFSET, 0);

  imx4x9_write_and_check_8(SONY_IMX479_R_OUTPUT_HIST_TIMEINFO_REG_OFFSET,
                           G2_OUTPUT_HIST_TIMEINFO);

  imx4x9_write_and_check_8(SONY_IMX479_R_OUTPUT_HIST_INTERFERENCE_REG_OFFSET,
                           G2_OUTPUT_HIST_INTERFERENCE_REG_OFFSET);

  imx4x9_write_and_check_8(SONY_IMX479_R_OUTPUT_HIST_ACCUMULATION_REG_OFFSET,
                           G2_OUTPUT_HIST_ACCUMULATION_REG_OFFSET);

  /// @note Set TRG_O adjusted delay to 208ns
  imx4x9_reg_write16(SONY_IMX479_TRG_O0_OFFSET_REG_OFFSET, 416);

  imx479_set_v_binning_factors();

  imx479_set_g2_output_enables();

  // MIPI clock divided by 2
  imx4x9_write_and_check_8(SONY_IMX479_SRCDIV_REG_OFFSET, 0x01);
}

void imx479_operation_mode_config(void)
{
  xil_printf("Start SONY specific IMX479 register configuration\r\n");
  // line mode with 520 pixels, 300m range. 16 shots, MIPI-CSI 4 lanes,
  // 2Gbps/lane

  // Config after completing power on sequence
  imx4x9_write_and_check_8(SONY_IMX479_INCK_MODE_REG_OFFSET, 0x14);
  imx4x9_write_and_check_16(SONY_IMX479_PL_FC_VT_REG_OFFSET, 0x00C8);
  imx4x9_write_and_check_8(SONY_IMX479_PL_RC_VT_REG_OFFSET, 0x02);

  /// @note The PLL config is 2.5GHz and the output clock is calculated as:
  ///  OUTCK_FEQ = 20MHz(INCK_FEQ) * 500(PL_FC) / 2(PL_RC) / 2(SRCDIV) = 2500M
  imx4x9_write_and_check_16(SONY_IMX479_PL_FC_OP_REG_OFFSET, 500);
  imx4x9_write_and_check_8(SONY_IMX479_PL_RC_OP_REG_OFFSET, 0x02);

  imx4x9_write_and_check_8(SONY_IMX479_REF_TRG_NUM_A_REG_OFFSET, 0x03);
  imx4x9_write_and_check_8(SONY_IMX479_ETSMODE_REG_OFFSET, 0x01);
  imx4x9_write_and_check_8(SONY_IMX479_REF_MODE_REG_OFFSET, 0x01);
  imx4x9_write_and_check_16(SONY_IMX479_FS_AST_WIDTH_REG_OFFSET, 0x003f);
  imx4x9_write_and_check_16(SONY_IMX479_SS_AST_WIDTH_A_REG_OFFSET, 0x0010);
  imx4x9_write_and_check_8(SONY_IMX479_STATS_OUT_EN_REG_OFFSET, 0x00);

  imx4x9_write_and_check_8(SONY_IMX479_R_INTERFERENCE_DETECT_EN_A_REG_OFFSET,
                           0x01);

  imx4x9_write_and_check_8(SONY_IMX479_R_INTERFERENCE_DETECT_EN_B_REG_OFFSET,
                           0x01);

  imx4x9_write_and_check_8(SONY_IMX479_R_INTERFERENCE_DETECT_EN_C_REG_OFFSET,
                           0x01);

  imx4x9_write_and_check_8(SONY_IMX479_R_INTERFERENCE_DETECT_EN_D_REG_OFFSET,
                           0x01);

  imx4x9_write_and_check_8(SONY_IMX479_R_ECHO_ORDER_NEAR_NUM_A_REG_OFFSET,
                           0x00);

  imx4x9_write_and_check_8(SONY_IMX479_R_MIPI_RAW_MODE_REG_OFFSET, 0x01);
  imx4x9_write_and_check_8(0x0228, 0x01);
  imx4x9_write_and_check_8(0x7e00, 0xEE);
  imx4x9_write_and_check_16(0x7e02, 0x5A5A);
  imx4x9_write_and_check_8(0x7e04, 0x01);
  usleep(1 * 1000);

  imx4x9_write_and_check_8(0x7310, 0xFF);
  imx4x9_write_and_check_8(0x7311, 0x30);
  imx4x9_write_and_check_8(0x7312, 0x00);
  imx4x9_write_and_check_8(0x7313, 0x00);
  imx4x9_write_and_check_8(0x7314, 0x00);
  imx4x9_write_and_check_8(0x7315, 0x07);
  imx4x9_write_and_check_8(0x7316, 0x00);
  imx4x9_write_and_check_8(0x7317, 0x00);
  imx4x9_write_and_check_8(0x7318, 0x00);
  imx4x9_write_and_check_8(0x7319, 0x00);
  imx4x9_write_and_check_8(0x731a, 0x00);
  imx4x9_write_and_check_8(0x731b, 0x00);
  imx4x9_write_and_check_8(0x731c, 0x00);
  imx4x9_write_and_check_8(0x731d, 0x00);
  imx4x9_write_and_check_8(0x731e, 0x00);
  imx4x9_write_and_check_8(0x731f, 0x00);
  imx4x9_write_and_check_8(0x7510, 0xFF);
  imx4x9_write_and_check_8(0x7511, 0x30);
  imx4x9_write_and_check_8(0x7512, 0x00);
  imx4x9_write_and_check_8(0x7513, 0x00);
  imx4x9_write_and_check_8(0x7514, 0x00);
  imx4x9_write_and_check_8(0x7515, 0x07);
  imx4x9_write_and_check_8(0x7516, 0x00);
  imx4x9_write_and_check_8(0x7517, 0x00);
  imx4x9_write_and_check_8(0x7518, 0x00);
  imx4x9_write_and_check_8(0x7519, 0x00);
  imx4x9_write_and_check_8(0x751a, 0x00);
  imx4x9_write_and_check_8(0x751b, 0x00);
  imx4x9_write_and_check_8(0x751c, 0x00);
  imx4x9_write_and_check_8(0x751d, 0x00);
  imx4x9_write_and_check_8(0x751e, 0x00);
  imx4x9_write_and_check_8(0x751f, 0x00);
  imx4x9_write_and_check_8(0x7e00, 0x10);
  imx4x9_write_and_check_8(0x7e04, 0x01);
  usleep(1 * 1000);

  // set state to active
  imx4x9_write_and_check_16(0x7e02, 0x0000);

  imx479_cepton_config();
  imx479_config_ambient_mode();
  imx479_config_resync();
}
