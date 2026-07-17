#pragma once

// DEVSTS
#define SONY_IMX459_DEVSTS_REG_OFFSET (0x1A0C)
#define SONY_IMX459_DEVSTS_INITIAL    (0x00)
#define SONY_IMX459_DEVSTS_STANDBY    (0x01)
#define SONY_IMX459_DEVSTS_INITIAL2   (0x02)
#define SONY_IMX459_DEVSTS_ACTIVE     (0x03)
#define SONY_IMX459_DEVSTS_TERMINATE  (0x04)
#define SONY_IMX459_DEVSTS_DIG_TEST   (0x05)
#define SONY_IMX459_DEVSTS_ANA_TEST   (0x06)

// STANDBY
#define SONY_IMX459_STANDBY_REG_OFFSET                (0x2D20)
#define SONY_IMX459_STANDBY_REG_TRANS_TO_INITIAL2     (0x00)
#define SONY_IMX459_STANDBY_REG_TRANS_TO_STANDBY      (0x01)
#define SONY_IMX459_STANDBY_REG_TRANS_TO_TEMP_MEASURE (0x03)
#define SONY_IMX459_STANDBY_REG_TRANS_TO_DIG_TEST     (0x05)
#define SONY_IMX459_STANDBY_REG_TRANS_TO_ANA_TEST     (0x09)

// MS_SEL
/**
 * @brief Master/Slave switching
 *
 * 0: Slave
 * 1: Master
 */
#define SONY_IMX459_MS_SEL_REG_OFFSET (0x0016)
#define SONY_IMX459_MS_SEL_SLAVE      (0x00)
#define SONY_IMX459_MS_SEL_MASTER     (0x01)

// FS_AST_WIDTH
/**
 * @brief Available slots per frame
 *
 * @default: 0x0085
 *
 */
#define SONY_IMX459_FS_AST_WIDTH_REG_OFFSET (0x08FA)

// SS_AST_WIDTH
/**
 * @brief available TRG_I per slot
 *
 * @default: 0x004
 *
 */
#define SONY_IMX459_SS_AST_WIDTH_REG_OFFSET (0x0904)

// ****************************************************************************
// Interference countermeasure control
// ****************************************************************************

// RND_MODE
/**
 * @brief interference countermeasure control
 *
 * 0: OFF
 * 1: ON
 */
#define SONY_IMX459_RND_MODE_REG_OFFSET (0x030B)

// REF_RND_MODE
/**
 * @brief interference countermeasure control during reference light aquistion
 *
 * 0: OFF
 * 1: ON
 *
 */
#define SONY_IMX459_REF_RND_MODE_REG_OFFSET (0x0009)

// RND_STEP
/**
 * @brief STEP when calculating random delay time
 *
 * 0: 16ns
 * 1: 32ns
 * 2: 64ns
 */
#define SONY_IMX459_RND_STEP_REG_OFFSET (0x0960)

// RND_BITWIDTH
/**
 * @brief bit width of random delay time
 *
 * 0: 3 bit
 * 1: 4 bit
 * 2: 5 bit
 */
#define SONY_IMX459_RND_BITWIDTH_REG_OFFSET (0x0961)

// RND_PERIOD
/**
 * @brief random delay amount update period
 *
 * unit: number of light emission
 *
 */
#define SONY_IMX459_RND_PERIOD_REG_OFFSET (0x0964)

// RND_GEN_POLY
/**
 * @brief polynomial section of pseudo random number generator
 *
 * 0: 32 bit
 * 1: 64 bit
 */
#define SONY_IMX459_RND_GEN_POLY_REG_OFFSET (0x0966)

// ****************************************************************************
// emission delay control
// ****************************************************************************

// ****************************************************************************
// LD division control
// ****************************************************************************

// ****************************************************************************
// reference light acquisition
// ****************************************************************************

// REF_MODE
/**
 * @brief reference light operation
 *
 * 0: OFF
 * 1: ON
 *
 */
#define SONY_IMX459_REF_MODE_REG_OFFSET (0x030A)
#define SONY_IMX459_REF_MODE_OFF        (0x00)
#define SONY_IMX459_REF_MODE_ON         (0x01)

// REF_TRG_NUM
/**
 * @brief number of REF_TRG is emitted
 *
 * type: uint8_t
 * default: 0x00
 * min: 0
 * max: 255
 */
#define SONY_IMX459_REF_TRG_NUM_REG_OFFSET (0x0818)

// TRG_O0_OFFSET
/**
 * @brief delay of TRG_O0 for reflected light
 *
 * unit: 0.5ns
 * type: uint16_t
 * default: 0x01A0
 * min: 416
 * max: 65535
 *
 */
#define SONY_IMX459_TRG_O0_OFFSET_REG_OFFSET (0x0898)

// TRG_O0_WIDTH
/**
 * @brief width of TRG_O0 for reflected light
 *
 * unit: 4ns
 * type: uint16_t
 * default: 0x0019
 * min: 4
 * max: 250
 *
 */
#define SONY_IMX459_TRG_O0_WIDTH_REG_OFFSET (0x089A)

// TRG_O1_OFFSET
/**
 * @brief delay of TRG_O1 for reflected light
 *
 * unit: 0.5ns
 * type: uint16_t
 * default: 0x01A0
 * min: 416
 * max: 65535
 *
 */
#define SONY_IMX459_TRG_O1_OFFSET_REG_OFFSET (0x089C)

// TRG_O1_WIDTH
/**
 * @brief width of TRG_O1 for reflected light
 *
 * unit: 4ns
 * type: uint16_t
 * default: 0x0019
 * min: 4
 * max: 250
 *
 */
#define SONY_IMX459_TRG_O1_WIDTH_REG_OFFSET (0x089E)

// SPAD_REC_START
/**
 * @brief delay of reflected light acquisition
 *
 * unit: 4ns
 * type: uint16_t
 * default: 0x0034
 * min: 52
 * max: 65535
 *
 */
#define SONY_IMX459_SPAD_REC_START_REG_OFFSET (0x08A6)

// REF_SPAD_REC_START
/**
 * @brief delay of reference light acquisition
 *
 * unit: 4ns
 * type: uint16_t
 * default: 0x0034
 * min: 52
 * max: 65535
 */
#define SONY_IMX459_REF_SPAD_REC_START_REG_OFFSET (0x08B2)

// REF_TRG_O0_OFFSET
/**
 * @brief delay of TRG_O0 for reference light
 *
 * unit: 0.5ns
 * type: uint16_t
 * default: 0x01A0
 * min: 416
 * max: 65535
 *
 */
#define SONY_IMX459_REF_TRG_O0_OFFSET_REG_OFFSET (0x08E4)

// REF_TRG_O0_WIDTH
/**
 * @brief width of TRG_O0 for reference light
 *
 * unit: 4ns
 * type: uint16_t
 * default: 0x0019
 * min: 4
 * max: 250
 *
 */
#define SONY_IMX459_REF_TRG_O0_WIDTH_REG_OFFSET (0x08E6)

// REF_TRG_O1_OFFSET
/**
 * @brief delay of TRG_O1 for reference light
 *
 * unit: 0.5ns
 * type: uint16_t
 * default: 0x01A0
 * min: 416
 * max: 65535
 *
 */
#define SONY_IMX459_REF_TRG_O1_OFFSET_REG_OFFSET (0x08E8)

// REF_TRG_O1_WIDTH
/**
 * @brief width of TRG_O1 for reference light
 *
 * unit: 4ns
 * type: uint16_t
 * default: 0x0019
 * min: 4
 * max: 250
 *
 */
#define SONY_IMX459_REF_TRG_O1_WIDTH_REG_OFFSET (0x08EA)

// ****************************************************************************
// ambient light acquisition
// ****************************************************************************

// PTRG_MODE
/**
 * @brief light emission of PST_TRG
 *
 * 0: OFF
 * 1: once at the end of the 1st slot
 * 2: every slot
 *
 */
#define SONY_IMX459_PTRG_MODE_REG_OFFSET (0x0908)
#define SONY_IMX459_PTRG_MODE_OFF        (0x00)
#define SONY_IMX459_PTRG_MODE_ONCE       (0x01)
#define SONY_IMX459_PTRG_MODE_EVERY      (0x02)

// PST_SPAD_REC_START
/**
 * @brief delay of ambient light acquisition
 *
 * unit: 4ns
 * type: uint16_t
 * default: 0x0034
 * min: 52
 * max: 65535
 *
 */
#define SONY_IMX459_PST_SPAD_REC_START_REG_OFFSET (0x08AE)

// ****************************************************************************
// pixel control
// ****************************************************************************

// ARRAY_MODE
/**
 * @brief line mode switching
 *
 * 0: line mode
 * 1: array mode
 *
 */
#define SONY_IMX459_ARRAY_MODE_REG_OFFSET (0x0300)
#define SONY_IMX459_ARRAY_MODE_LINE_MODE  (0x00)
#define SONY_IMX459_ARRAY_MODE_ARRAY_MODE (0x01)

// ---- LINE MODE
// V_ACT_START_EL
/**
 * @brief start of active area. width from bottom of the SPAD to the bottom of
 * the active area
 *
 * unit: element
 * type: uint8_t
 */
#define SONY_IMX459_V_ACT_START_EL_REG_OFFSET (0x0850)

// V_ROI_OFFSET_EL
/**
 * @brief V origin of shift region #0
 *
 * unit: element
 * type: uint8_t
 *
 */
#define SONY_IMX459_V_ROI_OFFSET_EL_REG_OFFSET (0x0852)

// V_ROI_OFFSET_SP
/**
 * @brief V origin of shift region #0
 *
 * unit: SPAD
 * range: [0, 2]
 *
 */
#define SONY_IMX459_V_ROI_OFFSET_SP_REG_OFFSET (0x0853)

// V_ACT_WIDTH_EL
/**
 * @brief width of active area in V direction
 *
 * unit: element
 * type: uint8_t
 *
 */
#define SONY_IMX459_V_ACT_WIDTH_EL_REG_OFFSET (0x0854)

// V_ROI_WIDTH_EL
/**
 * @brief width of shift region #0, #1, #2, #3 in V direction (commont to all)
 *
 * unit: element
 * type: uint8_t
 *
 */
#define SONY_IMX459_V_ROI_WIDTH_EL_REG_OFFSET (0x0856)

// V_ROI_WIDTH_SP
/**
 * @brief width of shift region #0, #1, #2, #3 in V direction (commont to all)
 *
 * unit: SPAD
 * range: [0, 2]
 *
 */
#define SONY_IMX459_V_ROI_WIDTH_SP_REG_OFFSET (0x0857)

// H_ROI_OFFSET_EL
/**
 * @brief H origin of shift region #0
 *
 * unit: element
 * type: uint8_t
 *
 */
#define SONY_IMX459_H_ROI_OFFSET_EL_REG_OFFSET (0x085A)

// ---- LINE MODE
// V_ACT_START_EL
/**
 * @brief start position of active area
 * 
 * uint: element
 * type: uint8_t
 * 
 */
#define SONY_IMX459_V_ACT_START_EL_REG_OFFSET (0x0850)

// V_ACT_END_EL
/**
 * @brief end position of active area
 * 
 * uint: element
 * type: uint8_t
 * 
 */
#define SONY_IMX459_V_ACT_END_EL_REG_OFFSET (0x087C)

// V_ACT_STEP_EL
/**
 * @brief setp hight of the active area shift
 * 
 * uint: element
 * type: uint8_t
 * 
 */
#define SONY_IMX459_V_ACT_STEP_EL_REG_OFFSET (0x0306)

// V_ACT_STEP_SP
/**
 * @brief setp hight of the active area shift
 * 
 * uint: SPAD
 * type: uint8_t
 * 
 */
#define SONY_IMX459_V_ACT_STEP_SP_REG_OFFSET (0x0307)

// REVERSE_MODE
/**
 * @brief reverse array mode active area shfiting
 *
 * 0: NORMAL
 * 1: REVERSE
 *
 */
#define SONY_IMX459_REVERSE_MODE_REG_OFFSET (0x0301)
#define SONY_IMX459_REVERSE_MODE_NORMAL    (0x00)
#define SONY_IMX459_REVERSE_MODE_REVERSE   (0x01)


// ---- ROI Shift

// ---- AREA control during ambient light acquisition
// When ambient light is acquired, horizontal direction of the active and ROI
// area during ambient light acquisition is the same as in distance measurement,
// but the vertical direction of the ROI can be different.

// V_ROI_AMBI_OFFSET_EL
/**
 * @brief V origin of ambient light acquisition region
 *
 * unit: element
 * type: uint8_t
 * range: [0, 7]
 *
 */
#define SONY_IMX459_V_ROI_AMBI_OFFSET_EL_REG_OFFSET (0x0888)

// V_ROI_AMBI_OFFSET_SP
/**
 * @brief V origin of ambient light acquisition region
 *
 * unit: SPAD
 * range: [0, 2]
 *
 */
#define SONY_IMX459_V_ROI_AMBI_OFFSET_SP_REG_OFFSET (0x0889)

// V_ROI_AMBI_WIDTH_EL
/**
 * @brief width of ambient light acquisition region in V direction
 *
 * unit: element
 * type: uint8_t
 *
 */
#define SONY_IMX459_V_ROI_AMBI_WIDTH_EL_REG_OFFSET (0x088C)

// V_ROI_AMBI_WIDTH_SP
/**
 * @brief width of ambient light acquisition region in V direction
 *
 * unit: SPAD
 * range: [0, 2]
 *
 */
#define SONY_IMX459_V_ROI_AMBI_WIDTH_SP_REG_OFFSET (0x088D)

// H_ROI_AMBI_OFFSET_EL
/**
 * @brief H origin of ambient light acquisition region
 *
 * unit: element
 * type: uint8_t
 * must set the same value as H_ROI_OFFSET_EL
 *
 */
#define SONY_IMX459_H_ROI_AMBI_OFFSET_EL_REG_OFFSET (0x0890)

// ****************************************************************************
// pixel control
// ****************************************************************************

// OUT_DATA_MODE
/**
 * @brief data output mode
 *
 * 0: ranging mode
 * 1: echo mode
 * 2,3: histogram mode
 *
 */
#define SONY_IMX459_OUT_DATA_MODE_REG_OFFSET     (0x0304)
#define SONY_IMX459_OUT_DATA_MODE_RANGING_MODE   (0x00)
#define SONY_IMX459_OUT_DATA_MODE_ECHO_MODE      (0x01)
#define SONY_IMX459_OUT_DATA_MODE_HISTOGRAM_MODE (0x02)

// DUCK_DIV2EN
/**
 * @brief specify down sampling mode
 *
 * 0: disable down sampling. sampling rate 1GHz
 * 1: endable down sampling. sampling rate 500MHz
 *
 */
#define SONY_IMX459_DUCK_DIV2EN_REG_OFFSET (0x0014)
#define SONY_IMX459_DUCK_DIV2EN_DISABLE    (0x00)
#define SONY_IMX459_DUCK_DIV2EN_ENABLE     (0x01)

// -- H Direction ROI selection
// H_ROI_OFFSET_EL
/**
 * @brief H origin of shift region #0
 *
 * uint: element
 * type: uint8_t
 *
 */
#define SONY_IMX459_H_ROI_OFFSET_EL_REG_OFFSET (0x085A)

// H_ROI_AMBI_OFFSET_EL
/**
 * @brief H origin of ambient light acquisition region
 *
 * unit: element
 * type: uint8_t
 * must set the same value as H_ROI_OFFSET_EL
 *
 */
#define SONY_IMX459_H_ROI_AMBI_OFFSET_EL_REG_OFFSET (0x0890)

// H_PIX_MODE
/**
 * @brief number of horizontal pixels at distance measurement
 *
 * 1: 48 pixels (H 12 SPAD addition)
 * 2: 96 pixels (H 6 SPAD addition)
 * 3: 192 pixels (H 3 SPAD addition)
 *
 */
#define SONY_IMX459_H_PIX_MODE_REG_OFFSET (0x0305)
#define SONY_IMX459_H_PIX_MODE_48PIXELS   (0x01)
#define SONY_IMX459_H_PIX_MODE_96PIXELS   (0x02)
#define SONY_IMX459_H_PIX_MODE_192PIXELS  (0x03)

// -- ambient light

// B_AMBI_I1
/**
 * @brief number of horizontal pixels at ambient light
 *
 * 0: 192 pixels
 * 1: 576 pixels
 *
 */
#define SONY_IMX459_B_AMBI_I1_REG_OFFSET (0x0B10)
#define SONY_IMX459_B_AMBI_I1_192PIXELS  (0x00)
#define SONY_IMX459_B_AMBI_I1_576PIXELS  (0x01)

// B_AMBI_SMPLRATE
/**
 * @brief sampling rate for ambient light acquisition
 *
 * 0: once per ambient light reference clock
 * 1: once per 2 ambient light reference clock
 * 2: once per 4 ambient light reference clock
 * 3: once per 8 ambient light reference clock
 *
 */
#define SONY_IMX459_B_AMBI_SMPLRATE_REG_OFFSET (0x0B11)
#define SONY_IMX459_B_AMBI_SMPLRATE_1CLK       (0x00)
#define SONY_IMX459_B_AMBI_SMPLRATE_2CLK       (0x01)
#define SONY_IMX459_B_AMBI_SMPLRATE_4CLK       (0x02)
#define SONY_IMX459_B_AMBI_SMPLRATE_8CLK       (0x03)

// B_AMBI_RSHIFT
/**
 * @brief gain setting for the cumulative ambient light result
 *
 * 0: gain 1
 * 1: gain 1/2
 * 2: gain 1/4
 * ...
 * 15: 1/32768
 * 
 * default: 0
 *
 */
#define SONY_IMX459_B_AMBI_RSHIFT_REG_OFFSET (0x0B12)

// B_AMBI_MAX_COUNT
/**
 * @brief max index of ambient light acquisition samplings. (number of samples -
 * 1)
 *
 * type: uint16_t
 *
 */

#define SONY_IMX459_B_AMBI_MAX_COUNT_REG_OFFSET (0x0B14)

// -- reflected light
// SPAD_REC_PERIOD
/**
 * @brief reflected light measurement period
 *
 * uint: 4ns per 1GHz / 8ns per 500MHz
 * type: uint16_t
 *
 */
#define SONY_IMX459_SPAD_REC_PERIOD_REG_OFFSET (0x08A8)

// ---- histogram
// B_BIAS
/**
 * @brief initial value of the histogram value
 *
 * specify a positive value when you want to suppress the histogram value
 * becoming a negative value and saturating at 0 when the average value is
 * subtracted, such as when fluctuation of ambient light is large
 *
 */
#define SONY_IMX459_B_BIAS_REG_OFFSET (0x0B24)

// B_SUB_MEAN
/**
 * @brief setting when subtract the average value Bi from the pixel value
 *
 * 0: OFF: not subtract
 * 1: ON: subtract
 *
 */
#define SONY_IMX459_B_SUB_MEAN_REG_OFFSET (0x0B27)
#define SONY_IMX459_B_SUB_MEAN_OFF        (0x00)
#define SONY_IMX459_B_SUB_MEAN_ON         (0x01)

// ---- mean value measurement
// B_MEAN_SFT
/**
 * @brief the shift required to obtain the histogram mean value Bi
 *
 * MEAN_SFT = ceiling(log2(NUM_HISTOGRAM / 2))
 *
 */
#define SONY_IMX459_B_MEAN_SFT_REG_OFFSET (0x0B19)

// B_MEAN_AMP
/**
 * @brief coefficient required to obtain the mean value Bi of the histogram
 *
 * unit: 1/256
 * MEAN_AMP = floor((2 ^ MEAN_SFT) / (NUM_HISTOGRAM / 2) * 256 + 0.5)
 *
 */
#define SONY_IMX459_B_MEAN_AMP_REG_OFFSET (0x0B1A)

// B_MEAN_OFFSET
/**
 * @brief value to be used as correction for the histogram mean value Bi
 *
 * unit: 1/2
 *
 */
#define SONY_IMX459_B_MEAN_OFFSET_REG_OFFSET (0x0B1C)

// clang-format off
// ----
// example settings
// ----

// | sampling freq | distance | SPAD_REC_PERIOD | samples per emission | SAMPLENUM | B_MEAN_SFT(LN) | B_MEAN_AMP(AMP) |
// |---------------|----------|-----------------|----------------------|-----------|----------------|-----------------|
// | 1GHz          | 303.6m   |             506 |                 2024 |      1012 | 0xA            | 0x103           |
// | 1GHz          | 150.0m   |             250 |                 1000 |       500 | 0x9            | 0x106           |
// | 1GHz          | 73.2m    |             122 |                  488 |       244 | 0x8            | 0x10D           |
// | 500MHz        | 303.6m   |             253 |                 1012 |       506 | 0x9            | 0x103           |
// | 500MHz        | 300.0m   |             250 |                 1000 |       500 | 0x9            | 0x106           |
// | 500MHz        | 146.4m   |             122 |                  488 |       244 | 0x8            | 0x10D           |

// clang-format on

// ---- maximum long range peak measurement

// B_HIST_JDG_COUNT
/**
 * @brief start index to begin obtaining the maximum long range peak value
 *
 * type: uint16_t
 *
 */
#define SONY_IMX459_B_HIST_JDG_COUNT_REG_OFFSET (0x0204)

// ---- upsampling

// UPSAMPLE
/**
 * @brief upsampling mode setting
 *
 * 0: OFF
 * 2: ON
 *
 */
#define SONY_IMX459_UPSAMPLE_REG_OFFSET (0x0309)
#define SONY_IMX459_UPSAMPLE_OFF        (0x00)
#define SONY_IMX459_UPSAMPLE_ON         (0x02)

// ---- reference light measurement

// B_HIST_REF_COUNT
/**
 * @brief sampling number to start reference light measurement
 *
 * type: uint16_t
 *
 */
#define SONY_IMX459_B_HIST_REF_COUNT_REG_OFFSET (0x020E)

// ---- FIR filter

// B_FIR_MODE
/**
 * @brief FIR filter mode setting
 *
 * 0: 16 taps
 * 1: 32 taps
 *
 */
#define SONY_IMX459_B_FIR_MODE_REG_OFFSET (0x0B38)
#define SONY_IMX459_B_FIR_MODE_16TAPS     (0x00)
#define SONY_IMX459_B_FIR_MODE_32TAPS     (0x01)

// B_FIR_COEF_x
/**
 * @brief FIR filter coefficient setting
 *
 * type: int8_t
 * unit: 1/64
 *
 */
#define SONY_IMX459_B_FIR_COEF_0_REG_OFFSET  (0x0B5C)
#define SONY_IMX459_B_FIR_COEF_1_REG_OFFSET  (0x0B5D)
#define SONY_IMX459_B_FIR_COEF_2_REG_OFFSET  (0x0B5E)
#define SONY_IMX459_B_FIR_COEF_3_REG_OFFSET  (0x0B5F)
#define SONY_IMX459_B_FIR_COEF_4_REG_OFFSET  (0x0B60)
#define SONY_IMX459_B_FIR_COEF_5_REG_OFFSET  (0x0B61)
#define SONY_IMX459_B_FIR_COEF_6_REG_OFFSET  (0x0B62)
#define SONY_IMX459_B_FIR_COEF_7_REG_OFFSET  (0x0B63)
#define SONY_IMX459_B_FIR_COEF_8_REG_OFFSET  (0x0B64)
#define SONY_IMX459_B_FIR_COEF_9_REG_OFFSET  (0x0B65)
#define SONY_IMX459_B_FIR_COEF_10_REG_OFFSET (0x0B66)
#define SONY_IMX459_B_FIR_COEF_11_REG_OFFSET (0x0B67)
#define SONY_IMX459_B_FIR_COEF_12_REG_OFFSET (0x0B68)
#define SONY_IMX459_B_FIR_COEF_13_REG_OFFSET (0x0B69)
#define SONY_IMX459_B_FIR_COEF_14_REG_OFFSET (0x0B6A)
#define SONY_IMX459_B_FIR_COEF_15_REG_OFFSET (0x0B6B)
#define SONY_IMX459_B_FIR_COEF_16_REG_OFFSET (0x0B6C)
#define SONY_IMX459_B_FIR_COEF_17_REG_OFFSET (0x0B6D)
#define SONY_IMX459_B_FIR_COEF_18_REG_OFFSET (0x0B6E)
#define SONY_IMX459_B_FIR_COEF_19_REG_OFFSET (0x0B6F)
#define SONY_IMX459_B_FIR_COEF_20_REG_OFFSET (0x0B70)
#define SONY_IMX459_B_FIR_COEF_21_REG_OFFSET (0x0B71)
#define SONY_IMX459_B_FIR_COEF_22_REG_OFFSET (0x0B72)
#define SONY_IMX459_B_FIR_COEF_23_REG_OFFSET (0x0B73)
#define SONY_IMX459_B_FIR_COEF_24_REG_OFFSET (0x0B74)
#define SONY_IMX459_B_FIR_COEF_25_REG_OFFSET (0x0B75)
#define SONY_IMX459_B_FIR_COEF_26_REG_OFFSET (0x0B76)
#define SONY_IMX459_B_FIR_COEF_27_REG_OFFSET (0x0B77)
#define SONY_IMX459_B_FIR_COEF_28_REG_OFFSET (0x0B78)
#define SONY_IMX459_B_FIR_COEF_29_REG_OFFSET (0x0B79)
#define SONY_IMX459_B_FIR_COEF_30_REG_OFFSET (0x0B7A)
#define SONY_IMX459_B_FIR_COEF_31_REG_OFFSET (0x0B7B)

// ****************************************************************************
// output data format
// ****************************************************************************

// -- embedded data
// DATA_IN_SIZE_MODE
/**
 * @brief MIPI output frame structure
 *
 * 0: output all data with each valid data length
 * 1: aligns the data length of all data to the size of the active area
 *
 */
#define SONY_IMX459_DATA_IN_SIZE_MODE_REG_OFFSET (0x0150)
#define SONY_IMX459_DATA_IN_SIZE_MODE_VAR_LENGTH (0x00)
#define SONY_IMX459_DATA_IN_SIZE_MODE_ALIGNED    (0x01)

// EBD_X_OUT_SIZE_MANUAL_EN
/**
 * @brief EBD_X_OUT_SIZE manual input control
 *
 * 0: OFF
 * 1: ON
 *
 */
#define SONY_IMX459_EBD_X_OUT_SIZE_MANUAL_EN_REG_OFFSET (0x00E0)
#define SONY_IMX459_EBD_X_OUT_SIZE_MANUAL_EN_OFF        (0x00)
#define SONY_IMX459_EBD_X_OUT_SIZE_MANUAL_EN_ON         (0x01)

// EBD_X_OUT_SIZE_MANUAL
/**
 * @brief embedded data output size
 *
 * type: uint16_t
 * default: 0x00AE
 * range: [0xA, 0xAE]
 *
 */
#define SONY_IMX459_EBD_X_OUT_SIZE_MANUAL_REG_OFFSET (0x00E4)

// clang-format off
// +-------------------+--------------------------+-----------------------+----------------------------------------------------+
// | DATA_IN_SIZE_MODE | EBD_X_OUT_SIZE_MANUAL_EN | EBD_X_OUT_SIZE_MANUAL |              Number of Embedded Data               |
// +-------------------+--------------------------+-----------------------+----------------------------------------------------+
// |                 1 |                        - | -                     | Same number of embedded data as in the active area |
// |                 0 |                        0 | -                     | 174 Embedded Data                                  |
// |                 0 |                        1 | N                     | N embedded Data (0xA <= N <= 0xAE)                 |
// +-------------------+--------------------------+-----------------------+----------------------------------------------------+
// clang-format on

// -- ambient data

// -- statistics data

// -- active area

// DON'T exceed 4112 words per line (1 word is 12-bit)

// ----

// G_MIPI_PACK
/**
 * @brief number of pixels to be transfered in one MIPI packet
 *
 * 0: 1 pixel
 * 1: 4 pixels
 * 2: 8 pixels
 * 3: 12 pixels
 * 4: 16 pixels
 *
 */
#define SONY_IMX459_G_MIPI_PACK_REG_OFFSET (0x0A60)
#define SONY_IMX459_G_MIPI_PACK_1_PIXEL    (0x00)
#define SONY_IMX459_G_MIPI_PACK_4_PIXELS   (0x01)
#define SONY_IMX459_G_MIPI_PACK_8_PIXELS   (0x02)
#define SONY_IMX459_G_MIPI_PACK_12_PIXELS  (0x03)
#define SONY_IMX459_G_MIPI_PACK_16_PIXELS  (0x04)

// OUTPUT_PIX_START
/**
 * @brief output start pixel number
 *
 * type: uint16_t
 *
 */
#define SONY_IMX459_OUTPUT_PIX_START_REG_OFFSET (0x00AC)

// OUTPUT_PIX_END
/**
 * @brief output end pixel number
 *
 * default: 0x00Bf
 * type: uint16_t
 *
 */
#define SONY_IMX459_OUTPUT_PIX_END_REG_OFFSET (0x00AE)

// ---- common information
// G_OUTPUT_HEAD_0
/**
 * @brief pixel number, echo detection threshold
 *
 * 0: exclude
 * 1: include
 *
 */
#define SONY_IMX459_G_OUTPUT_HEAD_0_REG_OFFSET (0x0A38)
#define SONY_IMX459_G_OUTPUT_HEAD_0_EXCLUDE    (0x00)
#define SONY_IMX459_G_OUTPUT_HEAD_0_INCLUDE    (0x01)

// G_OUTPUT_HEAD_1
/**
 * @brief echo decision threshold 1/2
 *
 * 0: exclude
 * 1: include
 *
 */
#define SONY_IMX459_G_OUTPUT_HEAD_1_REG_OFFSET (0x0A3C)
#define SONY_IMX459_G_OUTPUT_HEAD_1_EXCLUDE    (0x00)
#define SONY_IMX459_G_OUTPUT_HEAD_1_INCLUDE    (0x01)

// G_OUTPUT_HEAD_2
/**
 * @brief Bn/NUM_Bi
 *
 * 0: exclude
 * 1: include
 *
 */
#define SONY_IMX459_G_OUTPUT_HEAD_2_REG_OFFSET (0x0A40)
#define SONY_IMX459_G_OUTPUT_HEAD_2_EXCLUDE    (0x00)
#define SONY_IMX459_G_OUTPUT_HEAD_2_INCLUDE    (0x01)

// G_OUTPUT_HEAD_3
/**
 * @brief reference light acquisition result
 *
 * 0: exclude
 * 1: include
 *
 */
#define SONY_IMX459_G_OUTPUT_HEAD_3_REG_OFFSET (0x0A44)
#define SONY_IMX459_G_OUTPUT_HEAD_3_EXCLUDE    (0x00)
#define SONY_IMX459_G_OUTPUT_HEAD_3_INCLUDE    (0x01)

// G_OUTPUT_HEAD_4
/**
 * @brief far range maximum signal intensity / MAX_Bi
 *
 * 0: exclude
 * 1: include
 *
 */
#define SONY_IMX459_G_OUTPUT_HEAD_4_REG_OFFSET (0x0A48)
#define SONY_IMX459_G_OUTPUT_HEAD_4_EXCLUDE    (0x00)
#define SONY_IMX459_G_OUTPUT_HEAD_4_INCLUDE    (0x01)

// ----ranging mode
// G_OUTPUT_NUM_ECHO
/**
 * @brief ranging/echo mode output echo count
 *
 * range: [1, 10]
 *
 */
#define SONY_IMX459_G_OUTPUT_NUM_ECHO_REG_OFFSET (0x0A34)

// B_ECHO_ORDER
/**
 * @brief echo priority
 *
 * 0: chronological
 * 1: score based
 *
 */
#define SONY_IMX459_B_ECHO_ORDER_REG_OFFSET    (0x0B42)
#define SONY_IMX459_B_ECHO_ORDER_CHRONOLOGICAL (0x00)
#define SONY_IMX459_B_ECHO_ORDER_SCORE_BASED   (0x01)

// G_OUTPUT_RANGE_PEAK
/**
 * @brief ranging mode: preak signal intensity and peak position result
 *
 * 0: exclude
 * 1: include
 *
 */
#define SONY_IMX459_G_OUTPUT_RANGE_PEAK_REG_OFFSET (0x0A50)
#define SONY_IMX459_G_OUTPUT_RANGE_PEAK_EXCLUDE    (0x00)
#define SONY_IMX459_G_OUTPUT_RANGE_PEAK_INCLUDE    (0x01)

// G_OUTPUT_RANGE_HALF
/**
 * @brief ranging mode: half width start and end position information result
 *
 * 0: exclude
 * 1: include
 *
 */
#define SONY_IMX459_G_OUTPUT_RANGE_HALF_REG_OFFSET (0x0A51)
#define SONY_IMX459_G_OUTPUT_RANGE_HALF_EXCLUDE    (0x00)
#define SONY_IMX459_G_OUTPUT_RANGE_HALF_INCLUDE    (0x01)

// G_OUTPUT_RANGE_ECHO
/**
 * @brief ranging mode: echo start / end position information result
 *
 * 0: exclude
 * 1: include
 *
 */
#define SONY_IMX459_G_OUTPUT_RANGE_ECHO_REG_OFFSET (0x0A52)
#define SONY_IMX459_G_OUTPUT_RANGE_ECHO_EXCLUDE    (0x00)
#define SONY_IMX459_G_OUTPUT_RANGE_ECHO_INCLUDE    (0x01)

// G_OUTPUT_RANGE_FLAG
/**
 * @brief rangin mode: peak minimum signal strength, echo number, flag result
 *
 * 0: exclude
 * 1: include
 *
 */
#define SONY_IMX459_G_OUTPUT_RANGE_FLAG_REG_OFFSET (0x0A53)
#define SONY_IMX459_G_OUTPUT_RANGE_FLAG_EXCLUDE    (0x00)
#define SONY_IMX459_G_OUTPUT_RANGE_FLAG_INCLUDE    (0x01)

// G_OUTPUT_RANGE_OTHER
/**
 * @brief ranging mode: valley minimum signal strength, far peak position result
 *
 * 0: exclude
 * 1: include
 *
 */
#define SONY_IMX459_G_OUTPUT_RANGE_OTHER_REG_OFFSET (0x0A54)
#define SONY_IMX459_G_OUTPUT_RANGE_OTHER_EXCLUDE    (0x00)
#define SONY_IMX459_G_OUTPUT_RANGE_OTHER_INCLUDE    (0x01)

// ---- echo mode
// G_OUTPUT_NUMBIN_MODE
/**
 * @brief echo mode: toggle output sample setting method
 *
 * 0: sets the number of output samples per echo
 * 1: sets the number of output samples per pixel
 *
 */
#define SONY_IMX459_G_OUTPUT_NUMBIN_MODE_REG_OFFSET (0x0A58)
#define SONY_IMX459_G_OUTPUT_NUMBIN_MODE_ECHO       (0x00)
#define SONY_IMX459_G_OUTPUT_NUMBIN_MODE_PIXEL      (0x01)

// G_OUTPUT_NUMBIN_VAL
/**
 * @brief echo mode: setting number of output samples
 *
 * type: uint16_t
 * range [12, ...]
 *
 */
#define SONY_IMX459_G_OUTPUT_NUMBIN_VAL_REG_OFFSET (0x0A5A)

// ---- histogram mode
// B_STRM_HIST_TIME_START
/**
 * @brief histogram mode: output start sampling number
 *
 * type: uint16_t
 * even number only
 *
 */
#define SONY_IMX459_B_STRM_HIST_TIME_START_REG_OFFSET (0x0148)

// B_STRM_HIST_TIME_END
/**
 * @brief histogram mode: output end sampling number
 *
 * type: uint16_t
 * odd number only
 *
 */
#define SONY_IMX459_B_STRM_HIST_TIME_END_REG_OFFSET (0x014A)

// G_OUTPUT_HIST_TIMEINFO
/**
 * @brief histogram mode: starting / ending position information result
 *
 * 0: exclude
 * 1: include
 *
 */
#define SONY_IMX459_G_OUTPUT_HIST_TIMEINFO_REG_OFFSET (0x0A5C)
#define SONY_IMX459_G_OUTPUT_HIST_TIMEINFO_EXCLUDE    (0x00)
#define SONY_IMX459_G_OUTPUT_HIST_TIMEINFO_INCLUDE    (0x01)

// ****************************************************************************
// other functions control
// ****************************************************************************
// -- voltmeter control
// TM_V_VALID_T1
/**
 * @brief control of voltmeter #1 (VDDLSC)
 *
 * 0: disable
 * 1: enable
 *
 */
#define SONY_IMX459_TM_V_VALID_T1_REG_OFFSET (0x0021)

// TM_V_VALID_T2
/**
 * @brief control of voltmeter #2 (VDDMIO)
 *
 * 0: disable
 * 1: enable
 *
 */
#define SONY_IMX459_TM_V_VALID_T2_REG_OFFSET (0x0022)

// TM_V_VALID_T4
/**
 * @brief control of voltmeter #4 (VRLD)
 *
 * 0: disable
 * 1: enable
 *
 */
#define SONY_IMX459_TM_V_VALID_T4_REG_OFFSET (0x0024)

// TM_V_VALID_T5
/**
 * @brief control of voltmeter #5 (VDDHPF)
 *
 * 0: disable
 * 1: enable
 *
 */
#define SONY_IMX459_TM_V_VALID_T5_REG_OFFSET (0x0025)

// TM_V_VALID_T7
/**
 * @brief control of voltmeter #7 (VDDHAN)
 *
 * 0: disable
 * 1: enable
 *
 */
#define SONY_IMX459_TM_V_VALID_T7_REG_OFFSET (0x0027)
