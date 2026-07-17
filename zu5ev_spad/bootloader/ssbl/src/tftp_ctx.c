#include <string.h>
#include "system_config.h"
#include "tftp_ctx.h"
#include "md5.h"

/// @brief Image data buffer, max of 7MB
static u8 appimg_buffer[SIZE_7MB] __aligned(8);

/// @brief OTA connection state
appimg_state appimg_ctx;

struct tftp_context appimg_tftp_ctx = {
  .open = appimg_open,
  .close = appimg_close,
  .read = appimg_read,
  .write = appimg_write,
};

void *appimg_open(const char *fname, const char *mode, u8_t write)
{
  if (appimg_ctx.inuse)
    return NULL;

  if (memcmp(fname, APPIMG, sizeof(APPIMG)) != 0)
    return NULL;

  appimg_ctx.offset = 0;
  appimg_ctx.capacity = sizeof(appimg_buffer);
  appimg_ctx.buf = appimg_buffer;
  appimg_ctx.attrs = 0;
  appimg_ctx.inuse = true;

  return (void *)&appimg_ctx;
}

void appimg_close(void *handle)
{
  appimg_state *appimg = (appimg_state *)handle;
  appimg->inuse = false;
}

int appimg_read(void *handle, void *buf, int bytes)
{
  return 0;
}


int appimg_write(void *handle, struct pbuf *p)
{
  appimg_state *appimg = (appimg_state *)handle;

  if (!appimg->inuse)
    return -1;

  u32 n = p->len;

  if (appimg->offset + n > appimg->capacity)
    return -2;

  memcpy(&appimg->buf[appimg->offset], p->payload, n);

  appimg->offset += n;

  return (int)n;
}
