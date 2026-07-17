#pragma once

#include <stdint.h>
#include <stdlib.h>
#include <utils.h>

#define REMOTE_ACTION_CALL_MAX_ARGS_SIZE (1024)

extern uint8_t imx4x9_register_read_buf[REMOTE_ACTION_CALL_MAX_ARGS_SIZE];

typedef enum {
  SET_IMX4x9_ACTIVE_SUBCMD = 0,
  SET_IMX4x9_STANDBY_SUBCMD,
  SET_IMX4x9_REG_SUBCMD,
  GET_IMX4x9_REG_SUBCMD,
  ONESHOT_TRIGGER_SUBCMD,
} remote_action_call_func_t;

int execute_imx4x9_subcommand(const uint8_t *data, uint32_t offset,
                            size_t size);
