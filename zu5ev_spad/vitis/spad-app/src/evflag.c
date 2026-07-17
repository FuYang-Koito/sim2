#include <evflag.h>
#include <stdatomic.h>

static _Atomic uint32_t private_flags = 0;

static struct {
  void (*handler)(void *);
  void *arg;
} handlers[32] = {0};

void evflag_post(eflag_t flag)
{
  atomic_fetch_or_explicit(&private_flags, (1 << (int)flag),
                           memory_order_acq_rel);
}

void evflag_register_handler(eflag_t flag, void (*handler)(void *), void *arg)
{
  int index               = (int)flag;
  handlers[index].handler = handler;
  handlers[index].arg     = arg;
}

void evflag_main(void)
{
  uint32_t local;
#if EVLFAG_SMP
  local = atomic_exchange_explicit(&private_flags, 0, memory_order_acq_rel);
#else
  local = atomic_exchange_explicit(&private_flags, 0, memory_order_relaxed);
#endif
  int index = 0;

  while (local != 0) {
    if ((local & 0x01) && handlers[index].handler) {
      handlers[index].handler(handlers[index].arg);
    }

    local >>= 1;
    index += 1;
  }
}
