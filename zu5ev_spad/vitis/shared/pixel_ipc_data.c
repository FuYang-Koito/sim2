
#include "xil_mmu.h"
#include "xil_cache.h"
#include "pixel_ipc_data.h"
#include "inter_processor.h"

#if defined(__aarch64__)
# define MEMORY_SECTION_SIZE  0x200000
#else
# define MEMORY_SECTION_SIZE  0x100000
#endif

#ifdef __aarch64__
// extern const char __scu_memory_start[];
// extern const char __scu_memory_end[];

void init_pixel_ipc_memory(void) {
  // uintptr_t maddr = (uintptr_t)__scu_memory_start;
  // uintptr_t mend = (uintptr_t)__scu_memory_end;

  // for (;maddr < mend;
  //      maddr += MEMORY_SECTION_SIZE)
  // {
  //   Xil_SetTlbAttributes(maddr, NORM_WB_CACHE | NON_SECURE);
  // }

  a53_ipc_shm.px_ranging_writpos = 0;
  a53_ipc_shm.px_ranging_readpos = 0;
  pixel_ranging_data_ring.write_index = 0;
  pixel_ranging_data_ring.read_index = 0;
}
#endif
