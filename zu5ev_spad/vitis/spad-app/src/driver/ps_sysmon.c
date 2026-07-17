#include "xparameters.h"
#include "ps_sysmon.h"

XSysMonPsu xsysmon_psu;

#define ASSERT_SUCCESS(expr) do { \
  XStatus e = (expr);             \
  if (e != XST_SUCCESS)           \
    return e;                     \
} while (0)

#define CELSIUS_TO_KELVIN(c) ((c) + 273.15f)

XStatus PsSysMonInit(void)
{
  XSysMonPsu_Config *sysmon_conf = XSysMonPsu_LookupConfig(XPAR_XSYSMONPSU_0_DEVICE_ID);

  if (sysmon_conf == NULL)
    return XST_NOT_ENABLED;

  ASSERT_SUCCESS(XSysMonPsu_CfgInitialize(&xsysmon_psu, sysmon_conf, sysmon_conf->BaseAddress));
  ASSERT_SUCCESS(XSysMonPsu_SelfTest(&xsysmon_psu));

  /*
   * Disable the Channel Sequencer before configuring the Sequence
   * registers.
   */
  XSysMonPsu_SetSequencerMode(&xsysmon_psu, XSM_SEQ_MODE_SAFE, XSYSMON_PS);


  XSysMonPsu_SetAdcClkDivisor(&xsysmon_psu, 32, XSYSMON_PS);
  XSysMonPsu_SetAvg(&xsysmon_psu, XSM_AVG_16_SAMPLES, XSYSMON_PS);

  ASSERT_SUCCESS(XSysMonPsu_SetSeqAvgEnables(
    &xsysmon_psu, XSYSMONPSU_SEQ_CH0_TEMP_MASK, XSYSMON_PS));

  ASSERT_SUCCESS(XSysMonPsu_SetSeqChEnables(&xsysmon_psu,
                                            XSYSMONPSU_SEQ_CH0_TEMP_MASK, XSYSMON_PS));


  /* Enable the Channel Sequencer in continuous sequencer cycling mode. */
  XSysMonPsu_SetSequencerMode(&xsysmon_psu,
                              XSM_SEQ_MODE_CONTINPASS, XSYSMON_PS);

  return XST_SUCCESS;
}

void PsSysMonReadOnchipTempsKelvin(float *t, float *max_t, float *min_t) {
  u16 raw;

  /// Current temperature
  raw = XSysMonPsu_GetAdcData(&xsysmon_psu, XSM_CH_TEMP, XSYSMON_PS);
  *t = CELSIUS_TO_KELVIN(XSysMonPsu_RawToTemperature_OnChip(raw));

  /// Max temperature up to now
  raw = XSysMonPsu_GetMinMaxMeasurement(&xsysmon_psu, XSM_MAX_TEMP, XSYSMON_PS);
  *max_t = CELSIUS_TO_KELVIN(XSysMonPsu_RawToTemperature_OnChip(raw));

  /// Min temperature up to now
  raw = XSysMonPsu_GetMinMaxMeasurement(&xsysmon_psu, XSM_MIN_TEMP, XSYSMON_PS);
  *min_t = CELSIUS_TO_KELVIN(XSysMonPsu_RawToTemperature_OnChip(raw));
}

bool PsSysMonEosIsSet(void) {
  u64 status = XSysMonPsu_IntrGetStatus(&xsysmon_psu);

  bool eos = (status & ((u64)XSYSMONPSU_ISR_1_EOS_MASK << XSYSMONPSU_IXR_1_SHIFT)) ==
    ((u64)XSYSMONPSU_ISR_1_EOS_MASK << XSYSMONPSU_IXR_1_SHIFT);

  XSysMonPsu_IntrClear(&xsysmon_psu, status);

  return eos;
}