#include <stdbool.h>
#include <string.h>

#include "appimg.h"
#include "md5.h"
#include "multiboot.h"
#include "system_config.h"
#include "qspi_flash.h"

static u8 appimg_data[SIZE_7MB] __aligned(8);

/// @brief flag to indicate if most recent flash is valid or not
bool appimg_valid = false;

static bool appimg_verify_digest(
  const u8 *appimg, u32 size, const u8 *digest
)
{
  struct MD5Context md5ctx;
  u8 md5hash[MD5LENGTH];

  MD5Init(&md5ctx);

  MD5Update(&md5ctx, appimg, size);

  MD5Final(md5hash, &md5ctx);

  return memcmp(md5hash, digest, MD5LENGTH) == 0;
}

bool verify_appimg(const BootInfo *b) {
  if (appimg_valid)
    return true;

  if (b->appimg_size > SIZE_7MB)
    return false;

  XStatus status = QspiFlashRead(&flash_dev, APPIMG_FLASH_OFFSET,
                                 appimg_data, b->appimg_size);

  if (status != XST_SUCCESS) {
    xil_printf("verify_appimg(..) - read appimg from flash fail, error %d\r\n",
               status);
    return false;
  }

  return appimg_verify_digest(appimg_data, b->appimg_size, b->digest);
}

int verify_and_update_appimg(const appimg_state *appimg)
{
  if (appimg->inuse || appimg->offset < 1024 * 1024)
    return -1;

  XStatus status;
  u32 appimg_size = appimg->offset - 16;
  const u8 *bootbin = &appimg->buf[0];
  const u8 *digest = &appimg->buf[appimg_size];

  // check the digest is correct or not
  if (!appimg_verify_digest(bootbin, appimg_size, digest))
    return -2;

  // write the image to flash
  status = QspiFlashWrite(&flash_dev, APPIMG_FLASH_OFFSET, bootbin, appimg_size);

  if (status != XST_SUCCESS)
    return -3;

  /// update the boot info
  memcpy(appimg_boot_info.digest, digest, MD5LENGTH);

  appimg_boot_info.newly_booted = 0;
  appimg_boot_info.appimg_size = appimg_size;
  appimg_boot_info.appimg_updated = 1;

  // write the boot info to flash
  status = QspiFlashWrite(&flash_dev, BOOT_INFO_OFFSET,
                          (const u8 *)&appimg_boot_info, sizeof(appimg_boot_info));

  if (status != XST_SUCCESS)
    return -4;

  return 0;
}




