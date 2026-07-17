
#include <sleep.h>
#include <peripheral.h>
#include <driver/imx4x9_ic2.h>

#define ASSERT_COM_READY(e)      \
  do {                           \
    if (!get_cis_com_ready())    \
      return (e);                \
  } while (0)

XStatus XiicRead(XIicPs *inst, u16 reg, u8 *buf, u32 n) {
  XStatus status;
  u16 addr = Xil_Ntohs(reg);

  status = XIicPs_MasterSendPolled(inst, (u8 *)&addr, 2,
                                   SONY_IMX4x9_IIC_ADDRESS);

  if (status != XST_SUCCESS) {
    xil_printf("> XiicRead(): master send error %d\r\n", status);
    return status;
  }

  status = XIicPs_MasterRecvPolled(inst, buf, n,
                                   SONY_IMX4x9_IIC_ADDRESS);

  if (status != XST_SUCCESS) {
    xil_printf("> XiicRead(): master recv error %d\r\n", status);
  }

  return status;
}

XStatus XiicWrite(XIicPs *inst, u16 reg, const u8 *data, u32 n) {
  static u8 buffer[130];
  XStatus status;

  Xil_AssertNonvoid(n < 128);

  // fill in the register address
  buffer[0] = (u8)(reg >> 8);
  buffer[1] = (u8)(reg & 0xff);

  // copy data to buffer
  memcpy(&buffer[2], data, n);

  status = XIicPs_MasterSendPolled(inst, buffer, 2 + n,
                                   SONY_IMX4x9_IIC_ADDRESS);

  if (status != XST_SUCCESS) {
    xil_printf("> XiicWrite(): master send error %d\r\n", status);
  }

  return status;
}

XStatus XiicWriteOne(XIicPs *inst, u16 reg, u8 data) {
  return XiicWrite(inst, reg, &data, 1);
}

bool XiicTransferEmpty(XIicPs *inst) {
  u32 iic_base = inst->Config.BaseAddress;
  u32 status_reg = XIicPs_ReadReg(iic_base, XIICPS_SR_OFFSET);
  return (inst->SendByteCount == 0) &&
    ((status_reg & (XIICPS_SR_TXDV_MASK | XIICPS_SR_BA_MASK)) == 0);
}

uint8_t imx4x9_reg_read8(uint16_t addr)
{
  u8 data;
  wait_for_com_ready();
  XiicRead(&iic_cis, addr, &data, 1);
  return data;
}

uint16_t imx4x9_reg_read16(uint16_t addr)
{
  u16 data;
  wait_for_com_ready();
  XiicRead(&iic_cis, addr, (u8 *)&data, 2);
  return data;
}

uint32_t imx4x9_reg_read32(uint16_t addr)
{
  u32 data;
  wait_for_com_ready();
  XiicRead(&iic_cis, addr, (u8 *)&data, 4);
  return data;
}

int imx4x9_reg_try_read8(uint16_t addr, uint8_t *data)
{
  ASSERT_COM_READY(-1);

  if (XiicRead(&iic_cis, addr, data, 1) != XST_SUCCESS)
    return -2;

  return 0;
}

int imx4x9_reg_try_read16(uint16_t addr, uint16_t *data)
{
  ASSERT_COM_READY(-1);

  if (XiicRead(&iic_cis, addr, (u8 *)data, 2) != XST_SUCCESS)
    return -2;

  return 0;
}

int imx4x9_reg_try_read32(uint16_t addr, uint32_t *data)
{
  ASSERT_COM_READY(-1);

  if (XiicRead(&iic_cis, addr, (u8 *)data, 4) != XST_SUCCESS)
    return -2;

  return 0;
}

void imx4x9_reg_write8(uint16_t addr, uint8_t data)
{
  wait_for_com_ready();
  XiicWriteOne(&iic_cis, addr, data);
}

void imx4x9_reg_write16(uint16_t addr, uint16_t data)
{
  wait_for_com_ready();
  XiicWrite(&iic_cis, addr, (const u8 *)&data, 2);
}

void imx4x9_reg_write32(uint16_t addr, uint32_t data)
{
  wait_for_com_ready();
  XiicWrite(&iic_cis, addr, (const u8 *)&data, 4);
}

int imx4x9_reg_try_write8(uint16_t addr, uint8_t data)
{
  ASSERT_COM_READY(-1);
  return XiicWriteOne(&iic_cis, addr, data);
}

int imx4x9_reg_try_write16(uint16_t addr, uint16_t data)
{
  ASSERT_COM_READY(-1);
  return XiicWrite(&iic_cis, addr, (const u8 *)&data, 2);
}

int imx4x9_reg_try_write32(uint16_t addr, uint32_t data)
{
  ASSERT_COM_READY(-1);
  return XiicWrite(&iic_cis, addr, (const u8 *)&data, 4);
}

int imx4x9_reg_try_write_bytes(uint16_t addr, const uint8_t *data, u32 count)
{
  ASSERT_COM_READY(-1);
  return XiicWrite(&iic_cis, addr, data, count);
}

void imx4x9_write_and_check_8(uint16_t addr, uint8_t data)
{
  imx4x9_reg_write8(addr, data);
  uint8_t readback = imx4x9_reg_read8(addr);
  if (readback != data) {
    xil_printf(
        "IMX459: ADDR write 0x%04x failed, write 0x%02x, readback 0x%02x\r\n",
        addr, data, readback);
  }
  usleep(1000);
}

void imx4x9_write_and_check_16(uint16_t addr, uint16_t data)
{
  imx4x9_reg_write16(addr, data);
  uint16_t readback = imx4x9_reg_read16(addr);
  if (readback != data) {
    xil_printf(
        "IMX459: ADDR write 0x%04x failed, write 0x%04x, readback 0x%04x\r\n",
        addr, data, readback);
  }
  usleep(1000);
}

void imx4x9_write_and_check_32(uint16_t addr, uint32_t data)
{
  imx4x9_reg_write32(addr, data);
  uint32_t readback = imx4x9_reg_read32(addr);
  if (readback != data) {
    xil_printf(
        "IMX459: ADDR write 0x%04x failed, write 0x%08x, readback 0x%08x\r\n",
        addr, data, readback);
  }
  usleep(1000);
}

void imx4x9_write_and_check_24(uint16_t addr, uint32_t data)
{
  imx4x9_write_and_check_16(addr, (uint16_t)(data & 0xFFFF));
  imx4x9_write_and_check_8(addr + 2, (uint8_t)((data >> 16) & 0xFF));
}