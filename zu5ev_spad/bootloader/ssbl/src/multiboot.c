
#include "xil_printf.h"
#include "ssbl_hw.h"
#include "multiboot.h"
#include "xpseudo_asm.h"
#include "xil_io.h"
#include "xplatform_info.h"
#include "system_config.h"
#include "qspi_flash.h"

void Ssbl_UpdateMultiBoot(u32 mbvalue)
{
  u32 rv;

  Xil_Out32(CSU_CSU_MULTI_BOOT, mbvalue);

  /**
   * Due to a bug in 1.0 Silicon, PS hangs after System Reset if RPLL is used.
   * Hence, just for 1.0 Silicon, bypass the RPLL clock before giving
   * System Reset.
   */
  if (XGetPSVersion_Info() == (u32)XPS_VERSION_1)
  {
    rv = Xil_In32(CRL_APB_RPLL_CTRL) |
      CRL_APB_RPLL_CTRL_BYPASS_MASK;
    Xil_Out32(CRL_APB_RPLL_CTRL, rv);
  }

  /* make sure every thing completes */
  dsb();
  isb();

  /* Soft reset the system */
  xil_printf("Performing System Soft Reset\n\r");

  rv = Xil_In32(CRL_APB_RESET_CTRL);

  Xil_Out32(CRL_APB_RESET_CTRL,
            rv | CRL_APB_RESET_CTRL_SOFT_RESET_MASK);

  /* wait here until reset happens */
  while (1) {
    ;
  }

  return;
}

void Ssbl_BootAuto() {
  Ssbl_UpdateMultiBoot(APPIMG_MBVALUE);
}


void Ssbl_BootNewApp() {
  if (appimg_boot_info.appimg_updated != 0) {
    appimg_boot_info.appimg_updated = 0;
    appimg_boot_info.newly_booted = 1;

    QspiFlashWrite(&flash_dev, BOOT_INFO_OFFSET,
                   (const u8 *)&appimg_boot_info, sizeof(appimg_boot_info));
  }

  Ssbl_BootAuto();
}