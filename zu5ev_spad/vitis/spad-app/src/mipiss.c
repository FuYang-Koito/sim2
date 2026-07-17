#include <gpio.h>
#include <intc.h>
#include <spad_trg_ctl.h>
#include <system_config.h>
#include <utils.h>
#include <xil_printf.h>
#include <xparameters.h>

#include "mipiss.h"

XCsiSs csiss_imx459;
u32 mipiss_isr_mask = 0;

#define MASK_BIT_SET(m, b)    (((m) & (b)) != 0)

/*****************************************************************************/
/**
 *
 * This function is called when a DPHY level error event is received by
 * the MIPI CSI Rx Subsystem core.
 *
 * @param	InstancePtr is a pointer to the XCsiSs instance.
 * @param	Mask of interrupt which caused this event
 *
 * @return	None.
 *
 * @note		Use the XCsiSs_SetCallback driver function to set this
 *		function as the handler for DPHY level error event.
 *
 ******************************************************************************/
static void csiss_dphy_event_handler(void *InstancePtr, u32 Mask)
{
  xil_printf("+===> DPHY Level Error detected.\n\r");

  if (MASK_BIT_SET(Mask, XCSISS_ISR_SOTERR_MASK)) {
    xil_printf("Start of Transmission Error\n\r");
  }

  if (MASK_BIT_SET(Mask, XCSISS_ISR_SOTSYNCERR_MASK)) {
    xil_printf(
      "Start of Transmission "
      "Sync Error \n\r");
  }

  mipiss_isr_mask |= Mask;
}

/*****************************************************************************/
/**
 *
 * This function is called when a Packet level error event is received by
 * the MIPI CSI Rx Subsystem core.
 *
 * @param	InstancePtr is a pointer to the XCsiSs instance.
 * @param	Mask of interrupt which caused this event
 *
 * @return	None.
 *
 * @note		Use the XCsiSs_SetCallback driver function to set this
 *		function as the handler for Packet level error event.
 *
 ******************************************************************************/
static void csiss_pkt_lvl_event_handler(void *InstancePtr, u32 Mask)
{
  xil_printf("+===> Packet Level Error detected.\n\r");

  if (MASK_BIT_SET(Mask, XCSISS_ISR_ECC2BERR_MASK)) {
    xil_printf("2 bit ECC Error \n\r");
  }

  if (MASK_BIT_SET(Mask, XCSISS_ISR_ECC1BERR_MASK)) {
    xil_printf("1 bit ECC Error \n\r");
  }

  if (MASK_BIT_SET(Mask, XCSISS_ISR_CRCERR_MASK)) {
    xil_printf("Frame CRC Error \n\r");
  }

  if (MASK_BIT_SET(Mask, XCSISS_ISR_DATAIDERR_MASK)) {
    xil_printf("Data Id Error \n\r");
  }

  mipiss_isr_mask |= Mask;
}

/*****************************************************************************/
/**
 *
 * This function is called when a Protocol decoding level error event is
 * received by the MIPI CSI Rx Subsystem core.
 *
 * @param	InstancePtr is a pointer to the XCsiSs instance.
 * @param	Mask of interrupt which caused this event
 *
 * @return	None.
 *
 * @note		Use the XCsiSs_SetCallback driver function to set this
 *		function as the handler for Protocol Decoding level error
 *
 ******************************************************************************/
static void csiss_port_lvl_event_handler(void *InstancePtr, u32 Mask)
{
  xil_printf("+===> Packet Level Error detected.\n\r");

  if (MASK_BIT_SET(Mask, XCSISS_ISR_VC3FSYNCERR_MASK)) {
    xil_printf("VC3 Frame Sync Error \n\r");
  }

  if (MASK_BIT_SET(Mask, XCSISS_ISR_VC2FSYNCERR_MASK)) {
    xil_printf("VC2 Frame Sync Error \n\r");
  }

  if (MASK_BIT_SET(Mask, XCSISS_ISR_VC1FSYNCERR_MASK)) {
    xil_printf("VC1 Frame Sync Error \n\r");
  }

  if (MASK_BIT_SET(Mask, XCSISS_ISR_VC0FSYNCERR_MASK)) {
    xil_printf("VC0 Frame Sync Error \n\r");
  }

  if (MASK_BIT_SET(Mask, XCSISS_ISR_VC3FLVLERR_MASK)) {
    xil_printf("VC3 Frame Level Error \n\r");
  }

  if (MASK_BIT_SET(Mask, XCSISS_ISR_VC2FLVLERR_MASK)) {
    xil_printf("VC2 Frame Level Error \n\r");
  }

  if (MASK_BIT_SET(Mask, XCSISS_ISR_VC1FLVLERR_MASK)) {
    xil_printf("VC1 Frame Level Error \n\r");
  }

  if (MASK_BIT_SET(Mask, XCSISS_ISR_VC0FLVLERR_MASK)) {
    xil_printf("VC0 Frame Level Error \n\r");
  }

  mipiss_isr_mask |= Mask;
}

/*****************************************************************************/
/**
 *
 * This function is called when a Other errors event is received by the
 * MIPI CSI Rx Subsystem core.
 *
 * @param	InstancePtr is a pointer to the XCsiSs instance.
 * @param	Mask of interrupt which caused this event
 *
 * @return	None.
 *
 * @note		Use the XCsiSs_SetCallback driver function to set this
 *		function as the handler for Other error event.
 *
 ******************************************************************************/
static void csiss_err_evelt_handler(void *InstancePtr, u32 Mask)
{
#ifdef STDOUT_BASEADDRESS
  XCsiSs *CsiSsInstance = (XCsiSs *)InstancePtr;
#endif

  xil_printf("+===> Other Errors detected. Error flag: 0x%08x\n\r", Mask);

  if (MASK_BIT_SET(Mask, XCSISS_ISR_YUV420_MASK)) {
    xil_printf("YUV420 Word count corruption Error\n\r");
  }

  if (MASK_BIT_SET(Mask, XCSISS_ISR_WC_MASK)) {
    xil_printf("Word count corruption Error\n\r");
  }

  if (MASK_BIT_SET(Mask, XCSISS_ISR_ILC_MASK)) {
    xil_printf("Incorrect Lane Count Error \n\r");
  }

  if (MASK_BIT_SET(Mask, XCSISS_ISR_SLBF_MASK)) {
    sys_conf.spad_sw_trigger_en = 0;
    spad_trg_ctl_config(XPAR_SPAD_TRG_CTL_0_S00_AXI_BASEADDR,
                        sys_conf.spad_sw_trigger_en == 0x01 &&
                        sys_conf.imx4x9_devsts_active == 0x01,
                        false, sys_conf.spad_trg_encoder_check,
                        sys_conf.spad_trg_enc_dir_invert);
    xil_printf("Stream line buffer full Error \n\r");
  }

  mipiss_isr_mask |= Mask;
}

/*****************************************************************************/
/**
 *
 * This function is called when a Short Packet FIFO event is received by
 * the MIPI CSI Rx Subsystem core.
 *
 * @param	InstancePtr is a pointer to the XCsiSs instance.
 *
 * @param	Mask of interrupt which caused this event
 *
 * @return	None.
 *
 * @note		Use the XCsiSs_SetCallback driver function to set this
 *		function as the handler for Short Packet FIFO error event.
 *
 ******************************************************************************/
static void csiss_spkt_event_handler(void *InstancePtr, u32 Mask)
{
  XCsiSs *CsiSsInstance = (XCsiSs *)InstancePtr;

  xil_printf("+===> Short Packet Event detected.\n\r");

  if (MASK_BIT_SET(Mask, XCSISS_ISR_SPFIFONE_MASK)) {
    xil_printf("Fifo not empty \n\r");
    XCsiSs_GetShortPacket(InstancePtr);
    xil_printf(
      "Data Type = 0x%x,"
      "Virtual Channel = 0x%x, Data = 0x%x",
      CsiSsInstance->SpktData.DataType,
      CsiSsInstance->SpktData.VirtualChannel, CsiSsInstance->SpktData.Data);
  }

  if (MASK_BIT_SET(Mask, XCSISS_ISR_SPFIFOF_MASK)) {
    sys_conf.spad_sw_trigger_en = 0;
    spad_trg_ctl_config(XPAR_SPAD_TRG_CTL_0_S00_AXI_BASEADDR,
                        sys_conf.spad_sw_trigger_en == 0x01 &&
                        sys_conf.imx4x9_devsts_active == 0x01,
                        false, sys_conf.spad_trg_encoder_check,
                        sys_conf.spad_trg_enc_dir_invert);
    xil_printf("Fifo Full \n\r");
  }

  mipiss_isr_mask |= Mask;
}

/*****************************************************************************/
/**
 *
 * This function is called when a Frame is received by the MIPI CSI Rx
 * Subsystem core.
 *
 * @param	InstancePtr is a pointer to the XCsiSs instance.
 *
 * @param	Mask of interrupt which caused this event
 *
 * @return	None.
 *
 * @note		Use the XCsiSs_SetCallback driver function to set this
 *		function as the handler for Frame Receieved event.
 *
 ******************************************************************************/
static void csiss_frame_recvd_event_handler(void *InstancePtr, u32 Mask)
{
  mipiss_isr_mask |= Mask;
}

void mipiss_init(void)
{
  XStatus status;
  XCsiSs_Config *cfg = XCsiSs_LookupConfig(XPAR_CSISS_0_DEVICE_ID);

  if (!cfg) {
    return;
  }

  status = XCsiSs_CfgInitialize(&csiss_imx459, cfg, cfg->BaseAddr);
  if (status != XST_SUCCESS) {
    return;
  }

  XCsiSs_Reset(&csiss_imx459);
  XCsiSs_Activate(&csiss_imx459, 0);
  uint32_t mask = XCSISS_ISR_ALLINTR_MASK;

  // during debug phase, the MIPI interface might periodically be in OFF state.
  // We will remove this code during the production phase
  mask = CLEAR_MASK(mask, XCSI_ISR_STOP_MASK);

  mask = CLEAR_MASK(mask, XCSISS_ISR_FR_MASK);

  status = XCsiSs_Configure(&csiss_imx459, XPAR_CSI_0_CSI_LANES, mask);

  if (status != XST_SUCCESS) {
    return;
  }

  // setup interrupt
  XCsiSs_SetCallBack(&csiss_imx459, XCSISS_HANDLER_DPHY,
                     csiss_dphy_event_handler, &csiss_imx459);
  XCsiSs_SetCallBack(&csiss_imx459, XCSISS_HANDLER_PKTLVL,
                     csiss_pkt_lvl_event_handler, &csiss_imx459);
  XCsiSs_SetCallBack(&csiss_imx459, XCSISS_HANDLER_PROTLVL,
                     csiss_port_lvl_event_handler, &csiss_imx459);
  XCsiSs_SetCallBack(&csiss_imx459, XCSISS_HANDLER_SHORTPACKET,
                     csiss_spkt_event_handler, &csiss_imx459);
  XCsiSs_SetCallBack(&csiss_imx459, XCSISS_HANDLER_FRAMERECVD,
                     csiss_frame_recvd_event_handler, &csiss_imx459);
  XCsiSs_SetCallBack(&csiss_imx459, XCSISS_HANDLER_OTHERERROR,
                     csiss_err_evelt_handler, &csiss_imx459);

  Intc_ConnectISR(XPAR_FABRIC_MIPICSISS_0_VEC_ID, XCsiSs_IntrHandler,
                  &csiss_imx459);

  XCsiSs_Activate(&csiss_imx459, 1);
}
