#pragma once

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif  // __cplusplus

#define EVLFAG_SMP (1)

typedef enum {
  EVFLAG_SYS_TICK = 0,
  EVFLAG_NETWORK = 1,
  EVFLAG_MAX = 32,
} eflag_t;

void evflag_post(eflag_t flag);
void evflag_mp_post(eflag_t flag, int core_id);
void evflag_register_handler(eflag_t flag, void (*handler)(void *), void *arg);
void evflag_main(void);

#ifdef __cplusplus
}
#endif  // __cplusplus
