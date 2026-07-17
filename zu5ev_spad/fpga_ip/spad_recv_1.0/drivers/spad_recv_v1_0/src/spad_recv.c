

/***************************** Include Files *******************************/
#include "spad_recv.h"

union spad_recv_sw_trigger_control {
  struct {
    uint8_t f_sync  : 1;
    uint8_t s_sync  : 1;
    uint8_t trg_i   : 1;
    uint8_t pst_trg : 1;
    uint8_t rsv     : 3;
    uint8_t en      : 1;

    uint8_t rsv_0[3];
  };
  uint32_t u;
};

/************************** Function Definitions ***************************/

void spad_recv_set_trigger_control(uintptr_t base, uint8_t nr_trg_i,
                                   uint8_t nr_slot, uint16_t t_trg,
                                   uint32_t t_ssyn)
{
  union {
    struct {
      uint8_t nr_trg_i;
      uint8_t nr_slot;
      uint16_t t_trg;
    };
    uint32_t u;
  } config = {
      .nr_trg_i = nr_trg_i,
      .nr_slot  = nr_slot,
      .t_trg    = t_trg,
  };
  spad_recv_write_reg(base, SPAD_RECV_REG_TRIGGER_CONTROL_0_OFFSET, config.u);
  spad_recv_write_reg(base, SPAD_RECV_REG_TRIGGER_CONTROL_1_OFFSET, t_ssyn);
}

void spad_recv_enable_sw_trigger_control(uintptr_t base, bool enable)
{
  union spad_recv_sw_trigger_control config;
  config.u = spad_recv_read_reg(base, SPAD_RECV_REG_SW_TRIGGER_CONTROL_OFFSET);
  if (enable) {
    config.en = 1;
  } else {
    config.en = 0;
  }
  spad_recv_write_reg(base, SPAD_RECV_REG_SW_TRIGGER_CONTROL_OFFSET, config.u);
}

void spad_recv_frame_trigger_enable(uintptr_t base, bool enable)
{
  uint32_t config =
      spad_recv_read_reg(base, SPAD_RECV_REG_SW_FRAME_TRIGGER_CONTROL_0_OFFSET);
  uint32_t mask = 0x01;
  if (enable) {
    config |= mask;
  } else {
    config &= ~mask;
  }
  spad_recv_write_reg(base, SPAD_RECV_REG_SW_FRAME_TRIGGER_CONTROL_0_OFFSET,
                      config);
}

void spad_recv_frame_trigger_control(uintptr_t base, uint32_t counter)
{
  spad_recv_write_reg(base, SPAD_RECV_REG_SW_FRAME_TRIGGER_CONTROL_1_OFFSET,
                      counter);
}

void spad_recv_sw_trigger(uintptr_t base, uint8_t f_sync, uint8_t s_sync,
                          uint8_t trg_i, uint8_t pst_trg)
{
  union spad_recv_sw_trigger_control config;
  config.u = spad_recv_read_reg(base, SPAD_RECV_REG_SW_TRIGGER_CONTROL_OFFSET);
  config.f_sync  = f_sync;
  config.s_sync  = s_sync;
  config.trg_i   = trg_i;
  config.pst_trg = pst_trg;
  spad_recv_write_reg(base, SPAD_RECV_REG_SW_TRIGGER_CONTROL_OFFSET, config.u);
}
