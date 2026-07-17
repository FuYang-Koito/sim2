#include "processor.h"

#include "xpseudo_asm.h"

uint64_t processorCycleCounter() {
  // Version 2022.1 of the IDE does not provide the xpm_counter.h file.  The
  // code is copied here.
  return mfcp(pmccntr_el0);
}
