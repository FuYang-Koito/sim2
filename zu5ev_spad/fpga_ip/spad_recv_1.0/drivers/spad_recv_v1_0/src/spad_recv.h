
#ifndef SPAD_RECV_H
#define SPAD_RECV_H

/****************** Include Files ********************/
#include <stdbool.h>
#include <xil_io.h>
#include <xstatus.h>

#define SPAD_RECV_REG_TRIGGER_CONTROL_0_OFFSET          4
#define SPAD_RECV_REG_TRIGGER_CONTROL_1_OFFSET          8
#define SPAD_RECV_REG_SW_TRIGGER_CONTROL_OFFSET         12
#define SPAD_RECV_REG_SW_FRAME_TRIGGER_CONTROL_0_OFFSET 16
#define SPAD_RECV_REG_SW_FRAME_TRIGGER_CONTROL_1_OFFSET 20

#define spad_recv_write_reg(base, offset, data) \
  Xil_Out32((base) + (offset), (u32)(data))

#define spad_recv_read_reg(base, offset) Xil_In32((base) + (offset))

void spad_recv_set_trigger_control(uintptr_t base, uint8_t nr_trg_i,
                                   uint8_t nr_slot, uint16_t t_trg,
                                   uint32_t t_ssyn);

// timer based f_sync trigger
void spad_recv_frame_trigger_enable(uintptr_t base, bool enable);
void spad_recv_frame_trigger_control(uintptr_t base, uint32_t counter);

void spad_recv_enable_sw_trigger_control(uintptr_t base, bool enable);
void spad_recv_sw_trigger(uintptr_t base, uint8_t f_sync, uint8_t s_sync,
                          uint8_t trg_i, uint8_t pst_trg);

#endif  // SPAD_RECV_H
