
#ifndef _QSPI_FLASH_INCLUDED__
#define _QSPI_FLASH_INCLUDED__

#include <xqspipsu.h>

#define FLASH_SIZE_8M   0x0100000
#define FLASH_SIZE_16M  0x0200000
#define FLASH_SIZE_32M  0x0400000
#define FLASH_SIZE_64M  0x0800000
#define FLASH_SIZE_128M 0x1000000
#define FLASH_SIZE_256M 0x2000000
#define FLASH_SIZE_512M 0x4000000
#define FLASH_SIZE_1G   0x8000000

#define FLASH_SIZE_16MB 0x1000000

#define  MICRON_ID    0x20
#define  SPANSION_ID  0x01
#define  WINBOND_ID   0xEF
#define  MACRONIX_ID  0xC2
#define  ISSI_ID      0x9D

typedef struct {
	u32 JedecId;
	u32 SectSize;
	u32 NumSect;
	u32 PageSize;
	u32 NumPage;
	u32 FlashDeviceSize;
	u32 SectMask;
	u8  NumDie;
} FlashInfo;

typedef struct {
  XQspiPsu Qspi;
  const FlashInfo *Info;
  u32 Vendor;
  u32 PageSize;
  u8  ReadCommand;
  u8  WriteCommand;
  u8  EraseCommand;
  u8  StatusCommand;
  u32 FSRFlag;
  u32 Ready;
} QspiFlashDev;

extern QspiFlashDev flash_dev;

/****************************************************************************
 * This function initializes QSPI flash device.
 *
 * @param  QSpiFlash is the QspiFlasDev driver instance
 *
 * @return
 *   - XST_SUCCESS
 *   - XST_FAILURE
 ****************************************************************************/
XStatus QspiFlashOpen(QspiFlashDev *QspiFlashPtr, u16 DeviceId);

/****************************************************************************
 * This function write given data to the destination address in the flash.
 *
 * @param  QspiFlashPtr is the QspiFlasDev driver instance
 * @param  DestAddress  is the offset of the destination address in flash
 * @param  Data is the address of the memory to write to flash
 * @param  Length is the number of bytes to write
 * @return
 *   - XST_SUCCESS
 *   - XST_FAILURE
 ****************************************************************************/
XStatus QspiFlashWrite(QspiFlashDev *QspiFlashPtr, u32 DestAddress, const u8 *Data,
                       s32 Length);

/****************************************************************************
 * This function read flash data to the given memory location.
 *
 * @param  QspiFlashPtr is the QspiFlasDev driver instance
 * @param  SourceAddress is the offset of the source address in flash
 * @param  Data is the address to write to
 * @param  Length is the number of bytes to write
 * @return
 *   - XST_SUCCESS
 *   - XST_FAILURE
 ****************************************************************************/
XStatus QspiFlashRead(QspiFlashDev *QspiFlashPtr, u32 SourceAddress, u8 *Data,
                      s32 Length);

#endif