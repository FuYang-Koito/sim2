
#include "imx_register_init.h"
#include "app/md5.h"
#include <driver/sony_imx459.h>
#include <driver/imx4x9_ic2.h>

static inline void SetRegister(const register_setval *regset) {
  switch (regset->type)
  {
    case 1:
      imx4x9_reg_write8((u16)regset->address, regset->w8);
      break;
    case 2:
      imx4x9_reg_write16((u16)regset->address, regset->w16);
      break;
    case 3:
      imx4x9_reg_write16((u16)regset->address, regset->w16);
      imx4x9_reg_write8((u16)regset->address + 2, regset->raw[2]);
      break;
    case 4:
      imx4x9_reg_write32((u16)regset->address, regset->w32);
      break;
    default:
      break;
  }
}

int LoadRegisterInitData(const u8 *data, u32 size) {
  struct MD5Context ctx;
  u8 md5[MD5LENGTH];

  const register_values_init *reginit = (const register_values_init *)data;

  if (reginit->magic != REGINIT_MAGIC)
    return -1;

  if (reginit->len < sizeof(*reginit) || // too small
      reginit->len > size || // too big
      reginit->count > 2048 || // too many register values
      (reginit->offset + reginit->count * 4) > size // size mismatch (min. size with given count)
      )
    return -2;

  MD5Init(&ctx);

  const u8 *contents = &data[reginit->offset];
  const u32 length = reginit->len - reginit->offset;

  MD5Update(&ctx, contents, length);
  MD5Final(md5, &ctx);

  // MD5 mismatch
  if (memcmp(reginit->digest, md5, MD5LENGTH) != 0)
    return -3;

  int n = 0;
  u32 offset = 0;

  const register_setval *regset = (const register_setval *)contents;

  for (; offset < length; n++) {
    SetRegister(regset);
    offset += REGSIZE(regset);
    regset = REGNEXT(regset);
  }

  return n;
}
