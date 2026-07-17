
#include <intc.h>

INTC Intc;

XStatus Intc_Init(u16 DeviceId)
{
  XStatus Status;
  INTC *IntcInstancePtr = &Intc;
  Intc_ExceptionInit();

#ifdef XPAR_INTC_0_DEVICE_ID
  /* Initialize the interrupt controller and connect the ISRs */
  Status = XIntc_Initialize(IntcInstancePtr, INTC_DEVICE_ID);

  if (Status != XST_SUCCESS) {
    xil_printf("Failed init intc\r\n");
    return XST_FAILURE;
  }

  /* Start the interrupt controller */
  Status = XIntc_Start(IntcInstancePtr, XIN_REAL_MODE);
  if (Status != XST_SUCCESS) {
    xil_printf("Failed to start intc\r\n");
    return XST_FAILURE;
  }
#else
  XScuGic_Config *IntcConfig;

  /*
   * Initialize the interrupt controller driver so that it is ready to
   * use.
   */
  IntcConfig = XScuGic_LookupConfig(INTC_DEVICE_ID);
  if (NULL == IntcConfig) {
    return XST_FAILURE;
  }

  Status = XScuGic_CfgInitialize(IntcInstancePtr, IntcConfig,
                                 IntcConfig->CpuBaseAddress);
  if (Status != XST_SUCCESS) {
    return XST_FAILURE;
  }
#endif

  return XST_SUCCESS;
}

void Intc_ExceptionInit()
{
  INTC *IntcInstancePtr = &Intc;
  Xil_ExceptionRegisterHandler(XIL_EXCEPTION_ID_INT,
                               (Xil_ExceptionHandler)INTC_HANDLER,
                               (void *)IntcInstancePtr);
}

XStatus Intc_CpuInit()
{
  /*
   * Program the priority mask of the CPU using the Priority mask register
   */
  XScuGic_CPUWriteReg(&Intc, XSCUGIC_CPU_PRIOR_OFFSET, 0xF0U);

  /*
   * If the CPU operates in both security domains, set parameters in the
   * control_s register.
   * 1. Set FIQen=1 to use FIQ for secure interrupts,
   * 2. Program the AckCtl bit
   * 3. Program the SBPR bit to select the binary pointer behavior
   * 4. Set EnableS = 1 to enable secure interrupts
   * 5. Set EnbleNS = 1 to enable non secure interrupts
   */

  /*
   * If the CPU operates only in the secure domain, setup the
   * control_s register.
   * 1. Set FIQen=1,
   * 2. Set EnableS=1, to enable the CPU interface to signal secure
   *  interrupts. Only enable the IRQ output unless secure interrupts
   * are needed.
   */
  XScuGic_CPUWriteReg(&Intc, XSCUGIC_CONTROL_OFFSET, 0x07U);

  return XST_SUCCESS;
}

XStatus Intc_ConnectISR(u16 IntrId, IntcIsrHandler IsrHandler, void *Param)
{
  XStatus Status        = XST_SUCCESS;
  INTC *IntcInstancePtr = &Intc;

#ifdef XPAR_INTC_0_DEVICE_ID
  Status = XIntc_Connect(IntcInstancePtr, IntrId, (XInterruptHandler)IsrHandler,
                         Param);
  if (Status != XST_SUCCESS) {
    xil_printf("Failed tx connect intc\r\n");
    return XST_FAILURE;
  }

  XIntc_Enable(IntcInstancePtr, IntrId);
#else
  Status = XScuGic_Connect(IntcInstancePtr, IntrId,
                           (Xil_InterruptHandler)IsrHandler, Param);
  if (Status != XST_SUCCESS) {
    return Status;
  }

  XScuGic_Enable(IntcInstancePtr, IntrId);
#endif

  return Status;
}

XStatus Intc_Connect(u16 IntrId, IntcIsrHandler IsrHandler, u8 Priority,
                     u8 Trigger, void *Param)
{
  INTC *IntcInstancePtr = &Intc;

#ifndef XPAR_INTC_0_DEVICE_ID
  XScuGic_SetPriorityTriggerType(IntcInstancePtr, IntrId, Priority, Trigger);
#endif

  return Intc_ConnectISR(IntrId, IsrHandler, Param);
}

XStatus Intc_Disconnect(u16 IntrId)
{
  INTC *IntcInstancePtr = &Intc;
#ifdef XPAR_INTC_0_DEVICE_ID
  XIntc_Disconnect(IntcInstancePtr, IntrId);
#else
  XScuGic_Disconnect(IntcInstancePtr, IntrId);
#endif
  return XST_SUCCESS;
}
