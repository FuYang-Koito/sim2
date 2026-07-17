#pragma once

#include "xparameters.h"
#include "xstatus.h"

#ifdef XPAR_INTC_0_DEVICE_ID
#include "xintc.h"
#else
#include "xscugic.h"
#endif

#ifdef XPAR_INTC_0_DEVICE_ID
#define INTC_DEVICE_ID XPAR_INTC_0_DEVICE_ID
#else
#define INTC_DEVICE_ID XPAR_SCUGIC_SINGLE_DEVICE_ID
#endif

#ifdef XPAR_INTC_0_DEVICE_ID
#define INTC         XIntc
#define INTC_HANDLER XIntc_InterruptHandler
#else
#define INTC         XScuGic
#define INTC_HANDLER XScuGic_InterruptHandler
#endif

extern INTC Intc;

enum IntcTriggerType {
  INTC_TRIGGER_PPI_LEVEL = 0x01,
  INTC_TRIGGER_PPI_EDGE  = 0x03,
};

typedef void (*IntcIsrHandler)(void *InstancePtr);

XStatus Intc_Init(u16 DeviceId);
XStatus Intc_ConnectISR(u16 IntrId, IntcIsrHandler IsrHandler, void *Param);
XStatus Intc_Connect(u16 IntrId, IntcIsrHandler IsrHandler, u8 Priority,
                     u8 Trigger, void *Param);
XStatus Intc_Disconnect(u16 IntrId);
void Intc_ExceptionInit();
XStatus Intc_CpuInit();
