#include <assert.h>
#include <xil_assert.h>
#include <xil_printf.h>
#include <xparameters.h>

#include "qspi_flash.h"

#define MIN(a, b)  ((a) > (b)) ? (b) : (a)

// ================ Flash Configs   =====================

/*
 * The following constants define the commands which may be sent to the Flash
 * device.
 */
#define WRITE_STATUS_CMD          0x01
#define WRITE_CMD                 0x02
#define READ_CMD                  0x03
#define WRITE_DISABLE_CMD         0x04
#define READ_STATUS_CMD           0x05
#define WRITE_ENABLE_CMD          0x06
#define VOLATILE_WRITE_ENABLE_CMD 0x50
#define QUAD_MODE_ENABLE_BIT      0x06
#define FAST_READ_CMD             0x0B
#define DUAL_READ_CMD             0x3B
#define QUAD_READ_CMD             0x6B
#define BULK_ERASE_CMD            0xC7
#define SEC_ERASE_CMD             0xD8
#define READ_ID                   0x9F
#define READ_CONFIG_CMD           0x35
#define WRITE_CONFIG_CMD          0x01
#define ENTER_4B_ADDR_MODE        0xB7
#define EXIT_4B_ADDR_MODE         0xE9
#define EXIT_4B_ADDR_MODE_ISSI    0x29
/* 4-byte address opcodes */
#define READ_CMD_4B      0x13
#define FAST_READ_CMD_4B 0x0C
#define DUAL_READ_CMD_4B 0x3C
#define QUAD_READ_CMD_4B 0x6C
#define WRITE_CMD_4B     0x12
#define SEC_ERASE_CMD_4B 0xDC

#define BANK_REG_RD 0x16
#define BANK_REG_WR 0x17
/* Bank register is called Extended Address Register in Micron */
#define EXTADD_REG_RD        0xC8
#define EXTADD_REG_WR        0xC5
#define DIE_ERASE_CMD        0xC4
#define READ_FLAG_STATUS_CMD 0x70

#define WRITE_STATUS_REG_2_CMD  0x31
#define READ_STATUS_REG_2_CMD   0x35
#define WB_QUAD_MODE_ENABLE_BIT 0x01

/*
 * The following constants define the offsets within a FlashBuffer data
 * type for each kind of data.  Note that the read data offset is not the
 * same as the write data because the QSPIPSU driver is designed to allow full
 * duplex transfers such that the number of bytes received is the number
 * sent and received.
 */
#define COMMAND_OFFSET   0 /* Flash instruction */
#define ADDRESS_1_OFFSET 1 /* MSB byte of address to read or write */
#define ADDRESS_2_OFFSET 2 /* Middle byte of address to read or write */
#define ADDRESS_3_OFFSET 3 /* LSB byte of address to read or write */
#define ADDRESS_4_OFFSET                                      \
  4                   /* LSB byte of address to read or write \
                       * when 4 byte address                  \
                       */
#define DATA_OFFSET 5 /* Start of Data for Read/Write */
#define DUMMY_OFFSET                             \
  4 /* Dummy byte offset for fast, dual and quad \
     * reads                                     \
     */
#define DUMMY_SIZE                              \
  1 /* Number of dummy bytes for fast, dual and \
     * quad reads                               \
     */
#define DUMMY_CLOCKS                                                  \
  8                       /* Number of dummy bytes for fast, dual and \
                           * quad reads                               \
                           */
#define RD_ID_SIZE      4 /* Read ID command + 3 bytes ID response */
#define BULK_ERASE_SIZE 1 /* Bulk Erase command size */
#define SEC_ERASE_SIZE  4 /* Sector Erase command + Sector address */
#define BANK_SEL_SIZE                      \
  2 /* BRWR or EARWR command + 1 byte bank \
     * value                               \
     */
#define RD_CFG_SIZE                           \
  2 /* 1 byte Configuration register + RD CFG \
     * command                                \
     */
#define WR_CFG_SIZE                                              \
  3                      /* WRR command + 1 byte each Status and \
                          * Config Reg                           \
                          */
#define DIE_ERASE_SIZE 4 /* Die Erase command + Die address */

#define ENTER_4B 1
#define EXIT_4B  0

/*
 * The following constants specify the extra bytes which are sent to the
 * Flash on the QSPIPSu interface, that are not data, but control information
 * which includes the command and address
 */
#define OVERHEAD_SIZE 4

/*
 * Base address of Flash1
 */
#define FLASH1BASE 0x0000000

/*
 * Sixteen MB
 */
#define SIXTEENMB 0x1000000

/*
 * Mask for quad enable bit in Flash configuration register
 */
#define FLASH_QUAD_EN_MASK 0x02

#define FLASH_SRWD_MASK 0x80

/*
 * Bank mask
 */
#define BANKMASK 0xF000000

/*
 * Bus width
 */
#define BUSWIDTH_SINGLE 0
#define BUSWIDTH_DOUBLE 1

/*
 * Identification of Flash
 * Micron:
 * Byte 0 is Manufacturer ID;
 * Byte 1 is first byte of Device ID - 0xBB or 0xBA
 * Byte 2 is second byte of Device ID describes flash size:
 * 128Mbit : 0x18; 256Mbit : 0x19; 512Mbit : 0x20
 * Spansion:
 * Byte 0 is Manufacturer ID;
 * Byte 1 is Device ID - Memory Interface type - 0x20 or 0x02
 * Byte 2 is second byte of Device ID describes flash size:
 * 128Mbit : 0x18; 256Mbit : 0x19; 512Mbit : 0x20
 */
#define MICRON_ID_BYTE0   0x20
#define SPANSION_ID_BYTE0 0x01
#define WINBOND_ID_BYTE0  0xEF
#define MACRONIX_ID_BYTE0 0xC2
#define ISSI_ID_BYTE0     0x9D


FlashInfo SupportedFlashInfoTable[] = {
	/* Spansion */
	/*s25fl064l*/
	{0x016017, SECTOR_SIZE_64K, NUM_OF_SECTORS128, BYTES256_PER_PAGE,
		0x8000, 0x800000, 0xFFFF0000, 1},
	/*s25fl128l*/
	{0x016018, SECTOR_SIZE_64K, NUM_OF_SECTORS256, BYTES256_PER_PAGE,
		0x10000, 0x1000000, 0xFFFF0000, 1},
	/*s25fl256l*/
	{0x016019, SECTOR_SIZE_64K, NUM_OF_SECTORS512, BYTES256_PER_PAGE,
		0x20000, 0x2000000, 0xFFFF0000, 1},
	/*s25fl512s*/
	{0x010220, SECTOR_SIZE_64K, NUM_OF_SECTORS1024, BYTES256_PER_PAGE,
		0x40000, 0x4000000, 0xFFFF0000, 1},
	/* Spansion 1Gbit is handled as 512Mbit stacked */
	/* Micron */
	/*n25q128a11*/
	{0x20bb18, SECTOR_SIZE_64K, NUM_OF_SECTORS256, BYTES256_PER_PAGE,
		0x10000, 0x1000000, 0xFFFF0000, 1},
	/*n25q128a13*/
	{0x20ba18, SECTOR_SIZE_64K, NUM_OF_SECTORS256, BYTES256_PER_PAGE,
		0x10000, 0x1000000, 0xFFFF0000, 1},
	/*n25q256ax1*/
	{0x20bb19, SECTOR_SIZE_64K, NUM_OF_SECTORS512, BYTES256_PER_PAGE,
		0x20000, 0x2000000, 0xFFFF0000, 1},
	/*n25q256a*/
	{0x20ba19, SECTOR_SIZE_64K, NUM_OF_SECTORS512, BYTES256_PER_PAGE,
		0x20000, 0x2000000, 0xFFFF0000, 1},
	/*mt25qu512a*/
	{0x20bb20, SECTOR_SIZE_64K, NUM_OF_SECTORS1024, BYTES256_PER_PAGE,
		0x40000, 0x4000000, 0xFFFF0000, 2},
	/*n25q512ax3*/
	{0x20ba20, SECTOR_SIZE_64K, NUM_OF_SECTORS1024, BYTES256_PER_PAGE,
		0x40000, 0x4000000, 0xFFFF0000, 2},
	/*n25q00a*/
	{0x20bb21, SECTOR_SIZE_64K, NUM_OF_SECTORS2048, BYTES256_PER_PAGE,
		0x80000, 0x8000000, 0xFFFF0000, 4},
	/*n25q00*/
	{0x20ba21, SECTOR_SIZE_64K, NUM_OF_SECTORS2048, BYTES256_PER_PAGE,
		0x80000, 0x8000000, 0xFFFF0000, 4},
	/*mt25qu02g*/
	{0x20bb22, SECTOR_SIZE_64K, NUM_OF_SECTORS4096, BYTES256_PER_PAGE,
		0x100000, 0x10000000, 0xFFFF0000, 4},
	/*mt25ql02g*/
	{0x20ba22, SECTOR_SIZE_64K, NUM_OF_SECTORS4096, BYTES256_PER_PAGE,
		0x100000, 0x10000000, 0xFFFF0000, 4},
	/* Winbond */
	/*w25q128fw*/
	{0xef6018, SECTOR_SIZE_64K, NUM_OF_SECTORS256, BYTES256_PER_PAGE,
		0x10000, 0x1000000, 0xFFFF0000, 1},
	/*w25q128jv*/
	{0xef7018, SECTOR_SIZE_64K, NUM_OF_SECTORS256, BYTES256_PER_PAGE,
		0x10000, 0x1000000, 0xFFFF0000, 1},
	/*w25h02jv*/
	{0xef9022, SECTOR_SIZE_64K, NUM_OF_SECTORS4096, BYTES256_PER_PAGE,
		0x100000, 0x10000000, 0xFFFF0000, 4},
	/* Macronix */
	/*mx66l1g45g*/
	{0xc2201b, SECTOR_SIZE_64K, NUM_OF_SECTORS2048, BYTES256_PER_PAGE,
		0x80000, 0x8000000, 0xFFFF0000, 4},
	/*mx66l1g55g*/
	{0xc2261b, SECTOR_SIZE_64K, NUM_OF_SECTORS2048, BYTES256_PER_PAGE,
		0x80000, 0x8000000, 0xFFFF0000, 4},
	/*mx66u1g45g*/
	{0xc2253b, SECTOR_SIZE_64K, NUM_OF_SECTORS2048, BYTES256_PER_PAGE,
		0x80000, 0x8000000, 0xFFFF0000, 4},
	/*mx66l2g45g*/
	{0xc2201c, SECTOR_SIZE_64K, NUM_OF_SECTORS4096, BYTES256_PER_PAGE,
		0x100000, 0x10000000, 0xFFFF0000, 1},
	/*mx66u2g45g*/
	{0xc2253c, SECTOR_SIZE_64K, NUM_OF_SECTORS4096, BYTES256_PER_PAGE,
		0x100000, 0x10000000, 0xFFFF0000, 1},
	/* ISSI */
	/*is25wp080d*/
	{0x9d7014, SECTOR_SIZE_64K, NUM_OF_SECTORS16, BYTES256_PER_PAGE,
		0x1000, 0x100000, 0xFFFF0000, 1},
	/*is25lp080d*/
	{0x9d6014, SECTOR_SIZE_64K, NUM_OF_SECTORS16, BYTES256_PER_PAGE,
		0x1000, 0x100000, 0xFFFF0000, 1},
	/*is25wp016d*/
	{0x9d7015, SECTOR_SIZE_64K, NUM_OF_SECTORS32, BYTES256_PER_PAGE,
		0x2000, 0x200000, 0xFFFF0000, 1},
	/*is25lp016d*/
	{0x9d6015, SECTOR_SIZE_64K, NUM_OF_SECTORS32, BYTES256_PER_PAGE,
		0x2000, 0x200000, 0xFFFF0000, 1},
	/*is25wp032*/
	{0x9d7016, SECTOR_SIZE_64K, NUM_OF_SECTORS64, BYTES256_PER_PAGE,
		0x4000, 0x400000, 0xFFFF0000, 1},
	/*is25lp032*/
	{0x9d6016, SECTOR_SIZE_64K, NUM_OF_SECTORS64, BYTES256_PER_PAGE,
		0x4000, 0x400000, 0xFFFF0000, 1},
	/*is25wp064*/
	{0x9d7017, SECTOR_SIZE_64K, NUM_OF_SECTORS128, BYTES256_PER_PAGE,
		0x8000, 0x800000, 0xFFFF0000, 1},
	/*is25lp064*/
	{0x9d6017, SECTOR_SIZE_64K, NUM_OF_SECTORS128, BYTES256_PER_PAGE,
		0x8000, 0x800000, 0xFFFF0000, 1},
	/*is25wp128*/
	{0x9d7018, SECTOR_SIZE_64K, NUM_OF_SECTORS256, BYTES256_PER_PAGE,
		0x10000, 0x1000000, 0xFFFF0000, 1},
	/*is25lp128*/
	{0x9d6018, SECTOR_SIZE_64K, NUM_OF_SECTORS256, BYTES256_PER_PAGE,
		0x10000, 0x1000000, 0xFFFF0000, 1},
	/*is25lp256d*/
	{0x9d6019, SECTOR_SIZE_64K, NUM_OF_SECTORS512, BYTES256_PER_PAGE,
		0x20000, 0x2000000, 0xFFFF0000, 1},
	/*is25wp256d*/
	{0x9d7019, SECTOR_SIZE_64K, NUM_OF_SECTORS512, BYTES256_PER_PAGE,
		0x20000, 0x2000000, 0xFFFF0000, 1},
	/*is25lp512m*/
	{0x9d601a, SECTOR_SIZE_64K, NUM_OF_SECTORS1024, BYTES256_PER_PAGE,
		0x40000, 0x4000000, 0xFFFF0000, 2},
	/*is25wp512m*/
	{0x9d701a, SECTOR_SIZE_64K, NUM_OF_SECTORS1024, BYTES256_PER_PAGE,
		0x40000, 0x4000000, 0xFFFF0000, 2},
	/*is25lp01g*/
	{0x9d601b, SECTOR_SIZE_64K, NUM_OF_SECTORS2048, BYTES256_PER_PAGE,
		0x80000, 0x8000000, 0xFFFF0000, 1},
	/*is25wp01g*/
	{0x9d701b, SECTOR_SIZE_64K, NUM_OF_SECTORS2048, BYTES256_PER_PAGE,
		0x80000, 0x8000000, 0xFFFF0000, 1}
};

QspiFlashDev flash_dev;

static const FlashInfo *GetFlashInfo(u32 ReadId)
{
	u32 Index;

  for (Index = 0;
       Index < sizeof(SupportedFlashInfoTable) / sizeof(SupportedFlashInfoTable[0]);
       Index++) {
		if (ReadId == SupportedFlashInfoTable[Index].JedecId) {
      return &SupportedFlashInfoTable[Index];
		}
	}

	return NULL;
}

/*****************************************************************************/
/**
 *
 * This functions translates the address based on the type of interconnection.
 * In case of stacked, this function asserts the corresponding slave select.
 *
 * @param	QspiPsuPtr is a pointer to the QSPIPSU driver component to use.
 * @param	Address which is to be accessed (for erase, write or read)
 *
 * @return	RealAddr is the translated address - for single it is unchanged;
 *		for stacked, the lower flash size is subtracted;
 *		for parallel the address is divided by 2.
 *
 * @note	In addition to get the actual address to work on flash this
 *		function also selects the CS and BUS based on the configuration
 *		detected.
 *
 ******************************************************************************/
static u32 GetRealAddr(QspiFlashDev *QspiFlashPtr, u32 Address)
{
  XQspiPsu *QspiPsuPtr = &QspiFlashPtr->Qspi;
  const FlashInfo *Info = QspiFlashPtr->Info;
  u32 RealAddr;

  switch (QspiPsuPtr->Config.ConnectionMode) {
    case XQSPIPSU_CONNECTION_MODE_SINGLE:
      XQspiPsu_SelectFlash(QspiPsuPtr, XQSPIPSU_SELECT_FLASH_CS_LOWER,
                           XQSPIPSU_SELECT_FLASH_BUS_LOWER);
      RealAddr = Address;
      break;
    case XQSPIPSU_CONNECTION_MODE_STACKED:
      /* Select lower or upper Flash based on sector address */
      if (Address & Info->FlashDeviceSize) {
        XQspiPsu_SelectFlash(QspiPsuPtr, XQSPIPSU_SELECT_FLASH_CS_UPPER,
                             XQSPIPSU_SELECT_FLASH_BUS_LOWER);
        /*
         * Subtract first flash size when accessing second flash
         */
        RealAddr = Address & (~Info->FlashDeviceSize);
      } else {
        /*
         * Set selection to L_PAGE
         */
        XQspiPsu_SelectFlash(QspiPsuPtr, XQSPIPSU_SELECT_FLASH_CS_LOWER,
                             XQSPIPSU_SELECT_FLASH_BUS_LOWER);

        RealAddr = Address;
      }
      break;
    case XQSPIPSU_CONNECTION_MODE_PARALLEL:
      /*
       * The effective address in each flash is the actual
       * address / 2
       */
      XQspiPsu_SelectFlash(QspiPsuPtr, XQSPIPSU_SELECT_FLASH_CS_BOTH,
                           XQSPIPSU_SELECT_FLASH_BUS_BOTH);
      RealAddr = Address / 2;
      break;
    default:
      /* RealAddr wont be assigned in this case; */
      break;
  }

  return (RealAddr);
}

/*****************************************************************************/
/**
 * @brief
 * This API enters the flash device into 4 bytes addressing mode.
 * As per the Micron and ISSI spec, before issuing the command to enter
 * into 4 byte addr mode, a write enable command is issued.
 * For Macronix and Winbond flash parts write
 * enable is not required.
 *
 * @param	QspiPsuPtr is a pointer to the QSPIPSU driver component to use.
 * @param	Enable is a either 1 or 0 if 1 then enters 4 byte if 0 exits.
 *
 * @return
 *		- XST_SUCCESS if successful.
 *		- XST_FAILURE if it fails.
 *
 *
 ******************************************************************************/
static int FlashEnterExit4BAddMode(QspiFlashDev *QspiFlashPtr,
                                   unsigned int Enable)
{
  XQspiPsu *QspiPsuPtr = &QspiFlashPtr->Qspi;
  const FlashInfo *Info = QspiFlashPtr->Info;
  int Status;
  u8 WriteEnableCmd;
  u8 Cmd;
  u8 WriteDisableCmd;
  u8 ReadStatusCmd;
  u8 WriteBuffer[2] = {0};
  u8 FlashStatus[2] = {0};
  XQspiPsu_Msg FlashMsg[2] = { 0 };

  if (Enable) {
    Cmd = ENTER_4B_ADDR_MODE;
  } else {
    if (QspiFlashPtr->Vendor == ISSI_ID)
      Cmd = EXIT_4B_ADDR_MODE_ISSI;
    else
      Cmd = EXIT_4B_ADDR_MODE;
  }

  switch (QspiFlashPtr->Vendor) {
    case ISSI_ID:
    case MICRON_ID:
      WriteEnableCmd = WRITE_ENABLE_CMD;
      GetRealAddr(QspiFlashPtr, 0x00000000);
      /*
       * Send the write enable command to the Flash so that it can be
       * written to, this needs to be sent as a separate
       * transfer before the write
       */
      FlashMsg[0].TxBfrPtr  = &WriteEnableCmd;
      FlashMsg[0].RxBfrPtr  = NULL;
      FlashMsg[0].ByteCount = 1;
      FlashMsg[0].BusWidth  = XQSPIPSU_SELECT_MODE_SPI;
      FlashMsg[0].Flags     = XQSPIPSU_MSG_FLAG_TX;

      Status = XQspiPsu_PolledTransfer(QspiPsuPtr, FlashMsg, 1);
      if (Status != XST_SUCCESS) {
        return XST_FAILURE;
      }
      break;

    case SPANSION_ID:

      /* Read Extended Addres Register */
      WriteBuffer[0]        = BANK_REG_RD;
      FlashMsg[0].TxBfrPtr  = &WriteBuffer[0];
      FlashMsg[0].RxBfrPtr  = NULL;
      FlashMsg[0].ByteCount = 1;
      FlashMsg[0].BusWidth  = XQSPIPSU_SELECT_MODE_SPI;
      FlashMsg[0].Flags     = XQSPIPSU_MSG_FLAG_TX;

      FlashMsg[1].TxBfrPtr  = NULL;
      FlashMsg[1].RxBfrPtr  = &WriteBuffer[1];
      FlashMsg[1].ByteCount = 1;
      FlashMsg[1].BusWidth  = XQSPIPSU_SELECT_MODE_SPI;
      FlashMsg[1].Flags     = XQSPIPSU_MSG_FLAG_RX;
      Status                = XQspiPsu_PolledTransfer(QspiPsuPtr, FlashMsg, 2);
      if (Status != XST_SUCCESS) {
        return XST_FAILURE;
      }
      if (Enable) {
        WriteBuffer[0] = BANK_REG_WR;
        WriteBuffer[1] |= 1 << 7;
      } else {
        WriteBuffer[0] = BANK_REG_WR;
        WriteBuffer[1] &= ~(0x01 << 7);
      }

      FlashMsg[0].TxBfrPtr  = &WriteBuffer[0];
      FlashMsg[0].RxBfrPtr  = NULL;
      FlashMsg[0].BusWidth  = XQSPIPSU_SELECT_MODE_SPI;
      FlashMsg[0].Flags     = XQSPIPSU_MSG_FLAG_TX;
      FlashMsg[0].ByteCount = 1;
      FlashMsg[1].TxBfrPtr  = &WriteBuffer[1];
      FlashMsg[2].RxBfrPtr  = NULL;
      FlashMsg[2].BusWidth  = XQSPIPSU_SELECT_MODE_SPI;
      FlashMsg[2].Flags     = XQSPIPSU_MSG_FLAG_TX;
      FlashMsg[2].ByteCount = 1;

      Status = XQspiPsu_PolledTransfer(QspiPsuPtr, FlashMsg, 2);
      if (Status != XST_SUCCESS) {
        return XST_FAILURE;
      }
      WriteBuffer[0]        = BANK_REG_RD;
      FlashMsg[0].TxBfrPtr  = &WriteBuffer[0];
      FlashMsg[0].RxBfrPtr  = NULL;
      FlashMsg[0].ByteCount = 1;
      FlashMsg[0].BusWidth  = XQSPIPSU_SELECT_MODE_SPI;
      FlashMsg[0].Flags     = XQSPIPSU_MSG_FLAG_TX;

      FlashMsg[1].TxBfrPtr  = NULL;
      FlashMsg[1].RxBfrPtr  = &FlashStatus[0];
      FlashMsg[1].ByteCount = 1;
      FlashMsg[1].BusWidth  = XQSPIPSU_SELECT_MODE_SPI;
      FlashMsg[1].Flags     = XQSPIPSU_MSG_FLAG_RX;

      Status = XQspiPsu_PolledTransfer(QspiPsuPtr, FlashMsg, 2);
      if (Status != XST_SUCCESS) {
        return XST_FAILURE;
      }

      return Status;

    default:
      /*
       * For Macronix and Winbond flash parts
       * Write enable command is not required.
       */
      break;
  }

  GetRealAddr(QspiFlashPtr, 0x00000000);

  FlashMsg[0].TxBfrPtr  = &Cmd;
  FlashMsg[0].RxBfrPtr  = NULL;
  FlashMsg[0].ByteCount = 1;
  FlashMsg[0].BusWidth  = XQSPIPSU_SELECT_MODE_SPI;
  FlashMsg[0].Flags     = XQSPIPSU_MSG_FLAG_TX;

  Status = XQspiPsu_PolledTransfer(QspiPsuPtr, FlashMsg, 1);

  if (Status != XST_SUCCESS) {
    return XST_FAILURE;
  }

  while (1) {
    ReadStatusCmd = QspiFlashPtr->StatusCommand;

    FlashMsg[0].TxBfrPtr  = &ReadStatusCmd;
    FlashMsg[0].RxBfrPtr  = NULL;
    FlashMsg[0].ByteCount = 1;
    FlashMsg[0].BusWidth  = XQSPIPSU_SELECT_MODE_SPI;
    FlashMsg[0].Flags     = XQSPIPSU_MSG_FLAG_TX;

    FlashMsg[1].TxBfrPtr  = NULL;
    FlashMsg[1].RxBfrPtr  = FlashStatus;
    FlashMsg[1].ByteCount = 2;
    FlashMsg[1].BusWidth  = XQSPIPSU_SELECT_MODE_SPI;
    FlashMsg[1].Flags     = XQSPIPSU_MSG_FLAG_RX;

    if (QspiPsuPtr->Config.ConnectionMode ==
        XQSPIPSU_CONNECTION_MODE_PARALLEL) {
      FlashMsg[1].Flags |= XQSPIPSU_MSG_FLAG_STRIPE;
    }

    Status = XQspiPsu_PolledTransfer(QspiPsuPtr, FlashMsg, 2);
    if (Status != XST_SUCCESS) {
      return XST_FAILURE;
    }

    if (QspiPsuPtr->Config.ConnectionMode ==
        XQSPIPSU_CONNECTION_MODE_PARALLEL) {
      if (QspiFlashPtr->FSRFlag) {
        FlashStatus[1] &= FlashStatus[0];
      } else {
        FlashStatus[1] |= FlashStatus[0];
      }
    }

    if (QspiFlashPtr->FSRFlag) {
      if ((FlashStatus[1] & 0x80) != 0) {
        break;
      }
    } else {
      if ((FlashStatus[1] & 0x01) == 0) {
        break;
      }
    }
  }

  switch (QspiFlashPtr->Vendor) {
    case ISSI_ID:
    case MICRON_ID:
      WriteDisableCmd = WRITE_DISABLE_CMD;
      GetRealAddr(QspiFlashPtr, 0x00000000);
      /*
       * Send the write enable command to the Flash so
       * that it can be written to, this needs to be sent
       *  as a separate transfer before the write
       */
      FlashMsg[0].TxBfrPtr  = &WriteDisableCmd;
      FlashMsg[0].RxBfrPtr  = NULL;
      FlashMsg[0].ByteCount = 1;
      FlashMsg[0].BusWidth  = XQSPIPSU_SELECT_MODE_SPI;
      FlashMsg[0].Flags     = XQSPIPSU_MSG_FLAG_TX;

      Status = XQspiPsu_PolledTransfer(QspiPsuPtr, FlashMsg, 1);

      if (Status != XST_SUCCESS) {
        return XST_FAILURE;
      }

      break;

    default:
      /*
       * For Macronix and Winbond flash parts
       * Write disable command is not required.
       */
      break;
  }

  return Status;
}

/*****************************************************************************/
/**
 *
 * Reads the flash ID and identifies the flash in FCT table.
 *
 * @param	QspiPsuPtr is a pointer to the QSPIPSU driver component to use.
 *
 * @return	XST_SUCCESS if successful, else XST_FAILURE.
 *
 * @note	None.
 *
 *****************************************************************************/
static int FlashReadID(QspiFlashDev *QspiFlashPtr)
{
  XQspiPsu *QspiPsuPtr = &QspiFlashPtr->Qspi;
  int Status;
  u8 TxBfrPtr;
  u8 ReadBfrPtr[3];
  u32 ReadId = 0;
  XQspiPsu_Msg FlashMsg[2] = { 0 };

  /*
   * Read ID
   */
  TxBfrPtr              = READ_ID;
  FlashMsg[0].TxBfrPtr  = &TxBfrPtr;
  FlashMsg[0].RxBfrPtr  = NULL;
  FlashMsg[0].ByteCount = 1;
  FlashMsg[0].BusWidth  = XQSPIPSU_SELECT_MODE_SPI;
  FlashMsg[0].Flags     = XQSPIPSU_MSG_FLAG_TX;

  FlashMsg[1].TxBfrPtr  = NULL;
  FlashMsg[1].RxBfrPtr  = ReadBfrPtr;
  FlashMsg[1].ByteCount = 3;
  FlashMsg[1].BusWidth  = XQSPIPSU_SELECT_MODE_SPI;
  FlashMsg[1].Flags     = XQSPIPSU_MSG_FLAG_RX;

  Status = XQspiPsu_PolledTransfer(QspiPsuPtr, FlashMsg, 2);
  if (Status != XST_SUCCESS) {
    return XST_FAILURE;
  }

  xil_printf("FlashID=0x%x 0x%x 0x%x\n\r", ReadBfrPtr[0], ReadBfrPtr[1],
             ReadBfrPtr[2]);

  ReadId = ((ReadBfrPtr[0] << 16) | (ReadBfrPtr[1] << 8) | ReadBfrPtr[2]);

  const FlashInfo *Info = GetFlashInfo(ReadId);

  if (Info == NULL)
    return XST_FAILURE;

  QspiFlashPtr->Info = Info;

  QspiFlashPtr->Vendor = (u32)ReadBfrPtr[0];

  return XST_SUCCESS;
}

/*****************************************************************************/
/**
 * @brief
 * This API enables Quad mode for the flash parts which require to enable quad
 * mode before using Quad commands.
 * For S25FL-L series flash parts this is required as the default configuration
 * is x1/x2 mode.
 *
 * @param	QspiPsuPtr is a pointer to the QSPIPSU driver component to use.
 *
 * @return
 *		- XST_SUCCESS if successful.
 *		- XST_FAILURE if it fails.
 *
 *
 ******************************************************************************/
static int FlashEnableQuadMode(QspiFlashDev *QspiFlashPtr)
{
  XQspiPsu *QspiPsuPtr = &QspiFlashPtr->Qspi;
  int Status;
  u8 WriteEnableCmd;
  u8 ReadStatusCmd;
  u8 TxBfrPtr;
  u8 FlashStatus[2];
  u8 StatusRegVal;
  u8 WriteBuffer[3] = {0};
  u8 ReadBfrPtr[3];
  XQspiPsu_Msg FlashMsg[2] = { 0 };

  switch (QspiFlashPtr->Vendor) {
    case SPANSION_ID:
      TxBfrPtr              = READ_CONFIG_CMD;
      FlashMsg[0].TxBfrPtr  = &TxBfrPtr;
      FlashMsg[0].RxBfrPtr  = NULL;
      FlashMsg[0].ByteCount = 1;
      FlashMsg[0].BusWidth  = XQSPIPSU_SELECT_MODE_SPI;
      FlashMsg[0].Flags     = XQSPIPSU_MSG_FLAG_TX;

      FlashMsg[1].TxBfrPtr  = NULL;
      FlashMsg[1].RxBfrPtr  = &WriteBuffer[2];
      FlashMsg[1].ByteCount = 1;
      FlashMsg[1].BusWidth  = XQSPIPSU_SELECT_MODE_SPI;
      FlashMsg[1].Flags     = XQSPIPSU_MSG_FLAG_RX;

      Status = XQspiPsu_PolledTransfer(QspiPsuPtr, FlashMsg, 2);
      if (Status != XST_SUCCESS) {
        return XST_FAILURE;
      }

      WriteEnableCmd = WRITE_ENABLE_CMD;
      /*
       * Send the write enable command to the Flash
       * so that it can be written to, this needs
       * to be sent as a separate transfer before
       * the write
       */
      FlashMsg[0].TxBfrPtr  = &WriteEnableCmd;
      FlashMsg[0].RxBfrPtr  = NULL;
      FlashMsg[0].ByteCount = 1;
      FlashMsg[0].BusWidth  = XQSPIPSU_SELECT_MODE_SPI;
      FlashMsg[0].Flags     = XQSPIPSU_MSG_FLAG_TX;

      Status = XQspiPsu_PolledTransfer(QspiPsuPtr, FlashMsg, 1);
      if (Status != XST_SUCCESS) {
        return XST_FAILURE;
      }

      GetRealAddr(QspiFlashPtr, 0x00000000);

      WriteBuffer[0] = WRITE_CONFIG_CMD;
      WriteBuffer[1] |= 0x02;
      WriteBuffer[2] |= 0x01 << 1;

      FlashMsg[0].TxBfrPtr  = &WriteBuffer[0];
      FlashMsg[0].RxBfrPtr  = NULL;
      FlashMsg[0].BusWidth  = XQSPIPSU_SELECT_MODE_SPI;
      FlashMsg[0].Flags     = XQSPIPSU_MSG_FLAG_TX;
      FlashMsg[0].ByteCount = 1;
      FlashMsg[1].TxBfrPtr  = &WriteBuffer[1];
      FlashMsg[1].RxBfrPtr  = NULL;
      FlashMsg[1].ByteCount = 2;
      FlashMsg[1].BusWidth  = XQSPIPSU_SELECT_MODE_SPI;
      FlashMsg[1].Flags     = XQSPIPSU_MSG_FLAG_TX;

      Status = XQspiPsu_PolledTransfer(QspiPsuPtr, FlashMsg, 2);
      if (Status != XST_SUCCESS) {
        return XST_FAILURE;
      }

      while (1) {
        TxBfrPtr              = READ_STATUS_CMD;
        FlashMsg[0].TxBfrPtr  = &TxBfrPtr;
        FlashMsg[0].RxBfrPtr  = NULL;
        FlashMsg[0].ByteCount = 1;
        FlashMsg[0].BusWidth  = XQSPIPSU_SELECT_MODE_SPI;
        FlashMsg[0].Flags     = XQSPIPSU_MSG_FLAG_TX;

        FlashMsg[1].TxBfrPtr  = NULL;
        FlashMsg[1].RxBfrPtr  = FlashStatus;
        FlashMsg[1].ByteCount = 2;
        FlashMsg[1].BusWidth  = XQSPIPSU_SELECT_MODE_SPI;
        FlashMsg[1].Flags     = XQSPIPSU_MSG_FLAG_RX;

        Status = XQspiPsu_PolledTransfer(QspiPsuPtr, FlashMsg, 2);
        if (Status != XST_SUCCESS) {
          return XST_FAILURE;
        }

        if (QspiPsuPtr->Config.ConnectionMode ==
            XQSPIPSU_CONNECTION_MODE_PARALLEL) {
          if (QspiFlashPtr->FSRFlag) {
            FlashStatus[1] &= FlashStatus[0];
          } else {
            FlashStatus[1] |= FlashStatus[0];
          }
        }

        if ((FlashStatus[1] & 0x01) == 0x00)
          break;
      }
      TxBfrPtr              = READ_CONFIG_CMD;
      FlashMsg[0].TxBfrPtr  = &TxBfrPtr;
      FlashMsg[0].RxBfrPtr  = NULL;
      FlashMsg[0].ByteCount = 1;
      FlashMsg[0].BusWidth  = XQSPIPSU_SELECT_MODE_SPI;
      FlashMsg[0].Flags     = XQSPIPSU_MSG_FLAG_TX;

      FlashMsg[1].TxBfrPtr  = NULL;
      FlashMsg[1].RxBfrPtr  = ReadBfrPtr;
      FlashMsg[1].ByteCount = 1;
      FlashMsg[1].BusWidth  = XQSPIPSU_SELECT_MODE_SPI;
      FlashMsg[1].Flags     = XQSPIPSU_MSG_FLAG_RX;

      Status = XQspiPsu_PolledTransfer(QspiPsuPtr, FlashMsg, 2);
      if (Status != XST_SUCCESS) {
        return XST_FAILURE;
      }

    case ISSI_ID:
      /*
       * Read Status Register to a buffer
       */
      ReadStatusCmd         = READ_STATUS_CMD;
      FlashMsg[0].TxBfrPtr  = &ReadStatusCmd;
      FlashMsg[0].RxBfrPtr  = NULL;
      FlashMsg[0].ByteCount = 1;
      FlashMsg[0].BusWidth  = XQSPIPSU_SELECT_MODE_SPI;
      FlashMsg[0].Flags     = XQSPIPSU_MSG_FLAG_TX;
      FlashMsg[1].TxBfrPtr  = NULL;
      FlashMsg[1].RxBfrPtr  = FlashStatus;
      FlashMsg[1].ByteCount = 2;
      FlashMsg[1].BusWidth  = XQSPIPSU_SELECT_MODE_SPI;
      FlashMsg[1].Flags     = XQSPIPSU_MSG_FLAG_RX;
      if (QspiPsuPtr->Config.ConnectionMode ==
          XQSPIPSU_CONNECTION_MODE_PARALLEL) {
        FlashMsg[1].Flags |= XQSPIPSU_MSG_FLAG_STRIPE;
      }
      Status = XQspiPsu_PolledTransfer(QspiPsuPtr, FlashMsg, 2);
      if (Status != XST_SUCCESS) {
        return XST_FAILURE;
      }
      if (QspiPsuPtr->Config.ConnectionMode ==
          XQSPIPSU_CONNECTION_MODE_PARALLEL) {
        if (QspiFlashPtr->FSRFlag) {
          FlashStatus[1] &= FlashStatus[0];
        } else {
          FlashStatus[1] |= FlashStatus[0];
        }
      }
      /*
       * Set Quad Enable Bit in the buffer
       */
      StatusRegVal = FlashStatus[1];
      StatusRegVal |= 0x1 << QUAD_MODE_ENABLE_BIT;

      /*
       * Write enable
       */
      WriteEnableCmd = WRITE_ENABLE_CMD;
      /*
       * Send the write enable command to the Flash so that it can be
       * written to, this needs to be sent as a separate transfer
       * before the write
       */
      FlashMsg[0].TxBfrPtr  = &WriteEnableCmd;
      FlashMsg[0].RxBfrPtr  = NULL;
      FlashMsg[0].ByteCount = 1;
      FlashMsg[0].BusWidth  = XQSPIPSU_SELECT_MODE_SPI;
      FlashMsg[0].Flags     = XQSPIPSU_MSG_FLAG_TX;
      Status                = XQspiPsu_PolledTransfer(QspiPsuPtr, FlashMsg, 1);
      if (Status != XST_SUCCESS) {
        return XST_FAILURE;
      }

      /*
       * Write Status register
       */
      WriteBuffer[COMMAND_OFFSET] = WRITE_STATUS_CMD;
      FlashMsg[0].TxBfrPtr        = WriteBuffer;
      FlashMsg[0].RxBfrPtr        = NULL;
      FlashMsg[0].ByteCount       = 1;
      FlashMsg[0].BusWidth        = XQSPIPSU_SELECT_MODE_SPI;
      FlashMsg[0].Flags           = XQSPIPSU_MSG_FLAG_TX;

      FlashMsg[1].TxBfrPtr  = &StatusRegVal;
      FlashMsg[1].RxBfrPtr  = NULL;
      FlashMsg[1].ByteCount = 1;
      FlashMsg[1].BusWidth  = XQSPIPSU_SELECT_MODE_SPI;
      FlashMsg[1].Flags     = XQSPIPSU_MSG_FLAG_TX;
      if (QspiPsuPtr->Config.ConnectionMode ==
          XQSPIPSU_CONNECTION_MODE_PARALLEL) {
        FlashMsg[1].Flags |= XQSPIPSU_MSG_FLAG_STRIPE;
      }
      Status = XQspiPsu_PolledTransfer(QspiPsuPtr, FlashMsg, 2);
      if (Status != XST_SUCCESS) {
        return XST_FAILURE;
      }

      /*
       * Write Disable
       */
      WriteEnableCmd        = WRITE_DISABLE_CMD;
      FlashMsg[0].TxBfrPtr  = &WriteEnableCmd;
      FlashMsg[0].RxBfrPtr  = NULL;
      FlashMsg[0].ByteCount = 1;
      FlashMsg[0].BusWidth  = XQSPIPSU_SELECT_MODE_SPI;
      FlashMsg[0].Flags     = XQSPIPSU_MSG_FLAG_TX;
      Status                = XQspiPsu_PolledTransfer(QspiPsuPtr, FlashMsg, 1);
      if (Status != XST_SUCCESS) {
        return XST_FAILURE;
      }
      break;
    case WINBOND_ID:
      ReadStatusCmd         = READ_STATUS_REG_2_CMD;
      FlashMsg[0].TxBfrPtr  = &ReadStatusCmd;
      FlashMsg[0].RxBfrPtr  = NULL;
      FlashMsg[0].ByteCount = 1;
      FlashMsg[0].BusWidth  = XQSPIPSU_SELECT_MODE_SPI;
      FlashMsg[0].Flags     = XQSPIPSU_MSG_FLAG_TX;
      FlashMsg[1].TxBfrPtr  = NULL;
      FlashMsg[1].RxBfrPtr  = FlashStatus;
      FlashMsg[1].ByteCount = 2;
      FlashMsg[1].BusWidth  = XQSPIPSU_SELECT_MODE_SPI;
      FlashMsg[1].Flags     = XQSPIPSU_MSG_FLAG_RX;
      Status                = XQspiPsu_PolledTransfer(QspiPsuPtr, FlashMsg, 2);
      if (Status != XST_SUCCESS) {
        return XST_FAILURE;
      }

      if (QspiPsuPtr->Config.ConnectionMode ==
          XQSPIPSU_CONNECTION_MODE_PARALLEL) {
        if (QspiFlashPtr->FSRFlag) {
          FlashStatus[1] &= FlashStatus[0];
        } else {
          FlashStatus[1] |= FlashStatus[0];
        }
      }
      /*
       * Set Quad Enable Bit in the buffer
       */
      StatusRegVal = FlashStatus[1];
      StatusRegVal |= 0x1 << WB_QUAD_MODE_ENABLE_BIT;
      /*
       * Write Enable
       */
      WriteEnableCmd        = WRITE_ENABLE_CMD;
      FlashMsg[0].TxBfrPtr  = &WriteEnableCmd;
      FlashMsg[0].RxBfrPtr  = NULL;
      FlashMsg[0].ByteCount = 1;
      FlashMsg[0].BusWidth  = XQSPIPSU_SELECT_MODE_SPI;
      FlashMsg[0].Flags     = XQSPIPSU_MSG_FLAG_TX;
      Status                = XQspiPsu_PolledTransfer(QspiPsuPtr, FlashMsg, 1);
      if (Status != XST_SUCCESS) {
        return XST_FAILURE;
      }
      /*
       * Write Status register
       */
      WriteBuffer[COMMAND_OFFSET] = WRITE_STATUS_REG_2_CMD;
      FlashMsg[0].TxBfrPtr        = WriteBuffer;
      FlashMsg[0].RxBfrPtr        = NULL;
      FlashMsg[0].ByteCount       = 1;
      FlashMsg[0].BusWidth        = XQSPIPSU_SELECT_MODE_SPI;
      FlashMsg[0].Flags           = XQSPIPSU_MSG_FLAG_TX;

      FlashMsg[1].TxBfrPtr  = &StatusRegVal;
      FlashMsg[1].RxBfrPtr  = NULL;
      FlashMsg[1].ByteCount = 1;
      FlashMsg[1].BusWidth  = XQSPIPSU_SELECT_MODE_SPI;
      FlashMsg[1].Flags     = XQSPIPSU_MSG_FLAG_TX;
      Status                = XQspiPsu_PolledTransfer(QspiPsuPtr, FlashMsg, 2);
      if (Status != XST_SUCCESS) {
        return XST_FAILURE;
      }

      while (1) {
        ReadStatusCmd         = READ_STATUS_CMD;
        FlashMsg[0].TxBfrPtr  = &ReadStatusCmd;
        FlashMsg[0].RxBfrPtr  = NULL;
        FlashMsg[0].ByteCount = 1;
        FlashMsg[0].BusWidth  = XQSPIPSU_SELECT_MODE_SPI;
        FlashMsg[0].Flags     = XQSPIPSU_MSG_FLAG_TX;
        FlashMsg[1].TxBfrPtr  = NULL;
        FlashMsg[1].RxBfrPtr  = FlashStatus;
        FlashMsg[1].ByteCount = 2;
        FlashMsg[1].BusWidth  = XQSPIPSU_SELECT_MODE_SPI;
        FlashMsg[1].Flags     = XQSPIPSU_MSG_FLAG_RX;
        Status = XQspiPsu_PolledTransfer(QspiPsuPtr, FlashMsg, 2);
        if (Status != XST_SUCCESS) {
          return XST_FAILURE;
        }

        if (QspiPsuPtr->Config.ConnectionMode ==
            XQSPIPSU_CONNECTION_MODE_PARALLEL) {
          if (QspiFlashPtr->FSRFlag) {
            FlashStatus[1] &= FlashStatus[0];
          } else {
            FlashStatus[1] |= FlashStatus[0];
          }
        }
        if ((FlashStatus[1] & 0x01) == 0x00) {
          break;
        }
      }
      /*
       * Write Disable
       */
      WriteEnableCmd        = WRITE_DISABLE_CMD;
      FlashMsg[0].TxBfrPtr  = &WriteEnableCmd;
      FlashMsg[0].RxBfrPtr  = NULL;
      FlashMsg[0].ByteCount = 1;
      FlashMsg[0].BusWidth  = XQSPIPSU_SELECT_MODE_SPI;
      FlashMsg[0].Flags     = XQSPIPSU_MSG_FLAG_TX;
      Status                = XQspiPsu_PolledTransfer(QspiPsuPtr, FlashMsg, 2);
      if (Status != XST_SUCCESS) {
        return XST_FAILURE;
      }
      break;

    default:
      /*
       * Currently only S25FL-L series requires the
       * Quad enable bit to be set to 1.
       */
      Status = XST_SUCCESS;
      break;
  }

  return Status;
}

/*****************************************************************************/
/**
 *
 * Read the flash in Linear QSPI mode.
 *
 * @param        InstancePtr is a pointer to the XQspiPs instance.
 * @param        RecvBufPtr is a pointer to a buffer for received data.
 * @param        Address is the starting address within the flash from
 *               from where data needs to be read.
 * @param        ByteCount contains the number of bytes to receive.
 *
 * @return
 *               - XST_SUCCESS if read is performed
 *               - XST_FAILURE if Linear mode is not set
 *
 * @note         None.
 *
 *
 ******************************************************************************/

static XStatus XQspiPsu_LqspiRead(XQspiPsu *InstancePtr, u8 *RecvBufPtr,
                                  u32 Address, unsigned ByteCount)
{
  Xil_AssertNonvoid(InstancePtr != NULL);
  Xil_AssertNonvoid(RecvBufPtr != NULL);
  Xil_AssertNonvoid(ByteCount > 0);
  Xil_AssertNonvoid(InstancePtr->IsReady == XIL_COMPONENT_IS_READY);

#ifndef XPAR_PSU_QSPI_LINEAR_0_S_AXI_BASEADDR
#define XPAR_PSU_QSPI_LINEAR_0_S_AXI_BASEADDR 0xC0000000
#endif

  if (XQspiPsu_GetLqspiConfigReg(InstancePtr) & XQSPIPSU_LQSPI_CR_LINEAR_MASK) {
    memcpy((void *)RecvBufPtr,
           (const void *)(uintptr_t)(XPAR_PSU_QSPI_LINEAR_0_S_AXI_BASEADDR +
                                     Address),
           (size_t)ByteCount);
    return XST_SUCCESS;
  } else {
    return XST_FAILURE;
  }
}

/*****************************************************************************/
/**
 *
 * This function performs a read. Default setting is in DMA mode.
 *
 * @param	QspiPsuPtr is a pointer to the QSPIPSU driver component to use.
 * @param	Address contains the address of the first sector which
 *		needs to be erased.
 * @param	ByteCount contains the total size to be erased.
 * @param	Command is the command used to read data from the flash.
 *		Supports normal, fast, dual and quad read commands.
 * @param	WriteBfrPtr is pointer to the write buffer which contains data
 *		to be transmitted
 * @param	ReadBfrPtr is pointer to the read buffer to which valid received
 *data should be written
 *
 * @return	XST_SUCCESS if successful, else XST_FAILURE.
 *
 * @note	None.
 *
 ******************************************************************************/
XStatus FlashRead(QspiFlashDev *QspiFlashPtr, u32 Address, u32 ByteCount,
                  u8 Command, u8 *ReadBfrPtr)
{
  XQspiPsu *QspiPsuPtr = &QspiFlashPtr->Qspi;
  const FlashInfo *Info = QspiFlashPtr->Info;
  u32 RealAddr;
  u32 DiscardByteCnt;
  u32 FlashMsgCnt;
  int Status;
  u8 WriteBfrPtr[5];
  XQspiPsu_Msg FlashMsg[3] = {};

  /* For Dual Stacked, split and read for boundary crossing */
  /*
   * Translate address based on type of connection
   * If stacked assert the slave select based on address
   */
  RealAddr = GetRealAddr(QspiFlashPtr, Address);

  WriteBfrPtr[COMMAND_OFFSET] = Command;
  if (Info->FlashDeviceSize > SIXTEENMB) {
    WriteBfrPtr[ADDRESS_1_OFFSET] = (u8)((RealAddr & 0xFF000000) >> 24);
    WriteBfrPtr[ADDRESS_2_OFFSET] = (u8)((RealAddr & 0xFF0000) >> 16);
    WriteBfrPtr[ADDRESS_3_OFFSET] = (u8)((RealAddr & 0xFF00) >> 8);
    WriteBfrPtr[ADDRESS_4_OFFSET] = (u8)(RealAddr & 0xFF);
    DiscardByteCnt                = 5;
  } else {
    WriteBfrPtr[ADDRESS_1_OFFSET] = (u8)((RealAddr & 0xFF0000) >> 16);
    WriteBfrPtr[ADDRESS_2_OFFSET] = (u8)((RealAddr & 0xFF00) >> 8);
    WriteBfrPtr[ADDRESS_3_OFFSET] = (u8)(RealAddr & 0xFF);
    DiscardByteCnt                = 4;
  }

  FlashMsg[0].TxBfrPtr  = WriteBfrPtr;
  FlashMsg[0].RxBfrPtr  = NULL;
  FlashMsg[0].ByteCount = DiscardByteCnt;
  FlashMsg[0].BusWidth  = XQSPIPSU_SELECT_MODE_SPI;
  FlashMsg[0].Flags     = XQSPIPSU_MSG_FLAG_TX;

  FlashMsgCnt = 1;

  /* It is recommended to have a separate entry for dummy */
  if ((Command == FAST_READ_CMD) || (Command == DUAL_READ_CMD) ||
      (Command == QUAD_READ_CMD) || (Command == FAST_READ_CMD_4B) ||
      (Command == DUAL_READ_CMD_4B) || (Command == QUAD_READ_CMD_4B)) {
    /* Update Dummy cycles as per flash specs for QUAD IO */

    /*
     * It is recommended that Bus width value during dummy
     * phase should be same as data phase
     */
    if ((Command == FAST_READ_CMD) || (Command == FAST_READ_CMD_4B)) {
      FlashMsg[1].BusWidth = XQSPIPSU_SELECT_MODE_SPI;
    }

    if ((Command == DUAL_READ_CMD) || (Command == DUAL_READ_CMD_4B)) {
      FlashMsg[1].BusWidth = XQSPIPSU_SELECT_MODE_DUALSPI;
    }

    if ((Command == QUAD_READ_CMD) || (Command == QUAD_READ_CMD_4B)) {
      FlashMsg[1].BusWidth = XQSPIPSU_SELECT_MODE_QUADSPI;
    }

    FlashMsg[1].TxBfrPtr  = NULL;
    FlashMsg[1].RxBfrPtr  = NULL;
    FlashMsg[1].ByteCount = DUMMY_CLOCKS;
    FlashMsg[1].Flags     = 0;

    FlashMsgCnt++;
  }

  /* Dummy cycles need to be changed as per flash specs for QUAD IO */
  if ((Command == FAST_READ_CMD) || (Command == FAST_READ_CMD_4B)) {
    FlashMsg[FlashMsgCnt].BusWidth = XQSPIPSU_SELECT_MODE_SPI;
  }

  if ((Command == DUAL_READ_CMD) || (Command == DUAL_READ_CMD_4B)) {
    FlashMsg[FlashMsgCnt].BusWidth = XQSPIPSU_SELECT_MODE_DUALSPI;
  }

  if ((Command == QUAD_READ_CMD) || (Command == QUAD_READ_CMD_4B)) {
    FlashMsg[FlashMsgCnt].BusWidth = XQSPIPSU_SELECT_MODE_QUADSPI;
  }

  FlashMsg[FlashMsgCnt].TxBfrPtr  = NULL;
  FlashMsg[FlashMsgCnt].RxBfrPtr  = ReadBfrPtr;
  FlashMsg[FlashMsgCnt].ByteCount = ByteCount;
  FlashMsg[FlashMsgCnt].Flags     = XQSPIPSU_MSG_FLAG_RX;

  if (QspiPsuPtr->Config.ConnectionMode == XQSPIPSU_CONNECTION_MODE_PARALLEL) {
    FlashMsg[FlashMsgCnt].Flags |= XQSPIPSU_MSG_FLAG_STRIPE;
  }

  Status = XQspiPsu_PolledTransfer(QspiPsuPtr, FlashMsg, FlashMsgCnt + 1);
  if (Status != XST_SUCCESS) {
    return XST_FAILURE;
  }

  return XST_SUCCESS;
}

/*****************************************************************************/
/**
 *
 * This function writes to the  serial Flash connected to the QSPIPSU interface.
 * All the data put into the buffer must be in the same page of the device with
 * page boundaries being on 256 byte boundaries.
 *
 * @param	QspiPsuPtr is a pointer to the QSPIPSU driver component to use.
 * @param	Address contains the address to write data to in the Flash.
 * @param	ByteCount contains the number of bytes to write.
 * @param	WriteBfrPtr is pointer to the write buffer (which is to be
 *transmitted)
 *
 * @return	XST_SUCCESS if successful, else XST_FAILURE.
 *
 * @note	None.
 *
 ******************************************************************************/
static XStatus FlashProgram(QspiFlashDev *QspiFlashPtr, u32 Address,
                            u32 ByteCount, u8 *WriteBfrPtr)
{
  XQspiPsu *QspiPsuPtr = &QspiFlashPtr->Qspi;
  const FlashInfo *Info = QspiFlashPtr->Info;
  u8 WriteEnableCmd;
  u8 ReadStatusCmd;
  u8 Command = QspiFlashPtr->WriteCommand;
  u8 FlashStatus[2];
  u8 WriteCmd[5];
  u32 RealAddr;
  u32 CmdByteCount;
  XStatus Status;
  XQspiPsu_Msg FlashMsg[2] = { 0 };

  WriteEnableCmd = WRITE_ENABLE_CMD;
  /*
   * Translate address based on type of connection
   * If stacked assert the slave select based on address
   */
  RealAddr = GetRealAddr(QspiFlashPtr, Address);

  /*
   * Send the write enable command to the Flash so that it can be
   * written to, this needs to be sent as a separate transfer before
   * the write
   */
  FlashMsg[0].TxBfrPtr  = &WriteEnableCmd;
  FlashMsg[0].RxBfrPtr  = NULL;
  FlashMsg[0].ByteCount = 1;
  FlashMsg[0].BusWidth  = XQSPIPSU_SELECT_MODE_SPI;
  FlashMsg[0].Flags     = XQSPIPSU_MSG_FLAG_TX;

  Status = XQspiPsu_PolledTransfer(QspiPsuPtr, FlashMsg, 1);
  if (Status != XST_SUCCESS) {
    return XST_FAILURE;
  }

  WriteCmd[COMMAND_OFFSET] = Command;

  /* To be used only if 4B address program cmd is supported by flash */
  if (Info->FlashDeviceSize > SIXTEENMB) {
    WriteCmd[ADDRESS_1_OFFSET] = (u8)((RealAddr & 0xFF000000) >> 24);
    WriteCmd[ADDRESS_2_OFFSET] = (u8)((RealAddr & 0xFF0000) >> 16);
    WriteCmd[ADDRESS_3_OFFSET] = (u8)((RealAddr & 0xFF00) >> 8);
    WriteCmd[ADDRESS_4_OFFSET] = (u8)(RealAddr & 0xFF);
    CmdByteCount               = 5;
  } else {
    WriteCmd[ADDRESS_1_OFFSET] = (u8)((RealAddr & 0xFF0000) >> 16);
    WriteCmd[ADDRESS_2_OFFSET] = (u8)((RealAddr & 0xFF00) >> 8);
    WriteCmd[ADDRESS_3_OFFSET] = (u8)(RealAddr & 0xFF);
    CmdByteCount               = 4;
  }

  FlashMsg[0].TxBfrPtr  = WriteCmd;
  FlashMsg[0].RxBfrPtr  = NULL;
  FlashMsg[0].ByteCount = CmdByteCount;
  FlashMsg[0].BusWidth  = XQSPIPSU_SELECT_MODE_SPI;
  FlashMsg[0].Flags     = XQSPIPSU_MSG_FLAG_TX;

  FlashMsg[1].TxBfrPtr  = WriteBfrPtr;
  FlashMsg[1].RxBfrPtr  = NULL;
  FlashMsg[1].ByteCount = ByteCount;
  FlashMsg[1].BusWidth  = XQSPIPSU_SELECT_MODE_SPI;
  FlashMsg[1].Flags     = XQSPIPSU_MSG_FLAG_TX;
  if (QspiPsuPtr->Config.ConnectionMode == XQSPIPSU_CONNECTION_MODE_PARALLEL) {
    FlashMsg[1].Flags |= XQSPIPSU_MSG_FLAG_STRIPE;
  }

  Status = XQspiPsu_PolledTransfer(QspiPsuPtr, FlashMsg, 2);
  if (Status != XST_SUCCESS) {
    return XST_FAILURE;
  }

  /*
   * Wait for the write command to the Flash to be completed, it takes
   * some time for the data to be written
   */
  while (1) {
    ReadStatusCmd         = QspiFlashPtr->StatusCommand;
    FlashMsg[0].TxBfrPtr  = &ReadStatusCmd;
    FlashMsg[0].RxBfrPtr  = NULL;
    FlashMsg[0].ByteCount = 1;
    FlashMsg[0].BusWidth  = XQSPIPSU_SELECT_MODE_SPI;
    FlashMsg[0].Flags     = XQSPIPSU_MSG_FLAG_TX;

    FlashMsg[1].TxBfrPtr  = NULL;
    FlashMsg[1].RxBfrPtr  = FlashStatus;
    FlashMsg[1].ByteCount = 2;
    FlashMsg[1].BusWidth  = XQSPIPSU_SELECT_MODE_SPI;
    FlashMsg[1].Flags     = XQSPIPSU_MSG_FLAG_RX;
    if (QspiPsuPtr->Config.ConnectionMode ==
        XQSPIPSU_CONNECTION_MODE_PARALLEL) {
      FlashMsg[1].Flags |= XQSPIPSU_MSG_FLAG_STRIPE;
    }

    Status = XQspiPsu_PolledTransfer(QspiPsuPtr, FlashMsg, 2);
    if (Status != XST_SUCCESS) {
      return XST_FAILURE;
    }

    if (QspiPsuPtr->Config.ConnectionMode ==
        XQSPIPSU_CONNECTION_MODE_PARALLEL) {
      if (QspiFlashPtr->FSRFlag) {
        FlashStatus[1] &= FlashStatus[0];
      } else {
        FlashStatus[1] |= FlashStatus[0];
      }
    }

    if (QspiFlashPtr->FSRFlag) {
      if ((FlashStatus[1] & 0x80) != 0) {
        break;
      }
    } else {
      if ((FlashStatus[1] & 0x01) == 0) {
        break;
      }
    }
  }

  return 0;
}

/*****************************************************************************/
/**
 *
 * This functions performs a bulk erase operation when the
 * flash device has a single die. Works for both Spansion and Micron
 *
 * @param	QspiPsuPtr is a pointer to the QSPIPSU driver component to use.
 * @param	WriteBfrPtr is the pointer to command+address to be sent
 *
 * @return	XST_SUCCESS if successful, else XST_FAILURE.
 *
 * @note	None.
 *
 ******************************************************************************/
static XStatus BulkErase(QspiFlashDev *QspiFlashPtr)
{
  XQspiPsu *QspiPsuPtr = &QspiFlashPtr->Qspi;
  u8 WriteEnableCmd;
  u8 ReadStatusCmd;
  u8 FlashStatus[2];
  u8 WriteBfrPtr[5];
  int Status;
  XQspiPsu_Msg FlashMsg[2] = { 0 };

  WriteEnableCmd = WRITE_ENABLE_CMD;
  /*
   * Send the write enable command to the Flash so that it can be
   * written to, this needs to be sent as a separate transfer before
   * the write
   */
  FlashMsg[0].TxBfrPtr  = &WriteEnableCmd;
  FlashMsg[0].RxBfrPtr  = NULL;
  FlashMsg[0].ByteCount = 1;
  FlashMsg[0].BusWidth  = XQSPIPSU_SELECT_MODE_SPI;
  FlashMsg[0].Flags     = XQSPIPSU_MSG_FLAG_TX;

  Status = XQspiPsu_PolledTransfer(QspiPsuPtr, FlashMsg, 1);
  if (Status != XST_SUCCESS) {
    return XST_FAILURE;
  }

  WriteBfrPtr[COMMAND_OFFSET] = BULK_ERASE_CMD;
  FlashMsg[0].TxBfrPtr        = WriteBfrPtr;
  FlashMsg[0].RxBfrPtr        = NULL;
  FlashMsg[0].ByteCount       = 1;
  FlashMsg[0].BusWidth        = XQSPIPSU_SELECT_MODE_SPI;
  FlashMsg[0].Flags           = XQSPIPSU_MSG_FLAG_TX;

  Status = XQspiPsu_PolledTransfer(QspiPsuPtr, FlashMsg, 1);
  if (Status != XST_SUCCESS) {
    return XST_FAILURE;
  }

  /*
   * Wait for the write command to the Flash to be completed, it takes
   * some time for the data to be written
   */
  while (1) {
    ReadStatusCmd         = QspiFlashPtr->StatusCommand;
    FlashMsg[0].TxBfrPtr  = &ReadStatusCmd;
    FlashMsg[0].RxBfrPtr  = NULL;
    FlashMsg[0].ByteCount = 1;
    FlashMsg[0].BusWidth  = XQSPIPSU_SELECT_MODE_SPI;
    FlashMsg[0].Flags     = XQSPIPSU_MSG_FLAG_TX;

    FlashMsg[1].TxBfrPtr  = NULL;
    FlashMsg[1].RxBfrPtr  = FlashStatus;
    FlashMsg[1].ByteCount = 2;
    FlashMsg[1].BusWidth  = XQSPIPSU_SELECT_MODE_SPI;
    FlashMsg[1].Flags     = XQSPIPSU_MSG_FLAG_RX;
    if (QspiPsuPtr->Config.ConnectionMode ==
        XQSPIPSU_CONNECTION_MODE_PARALLEL) {
      FlashMsg[1].Flags |= XQSPIPSU_MSG_FLAG_STRIPE;
    }

    Status = XQspiPsu_PolledTransfer(QspiPsuPtr, FlashMsg, 2);
    if (Status != XST_SUCCESS) {
      return XST_FAILURE;
    }

    if (QspiPsuPtr->Config.ConnectionMode ==
        XQSPIPSU_CONNECTION_MODE_PARALLEL) {
      if (QspiFlashPtr->FSRFlag) {
        FlashStatus[1] &= FlashStatus[0];
      } else {
        FlashStatus[1] |= FlashStatus[0];
      }
    }

    if (QspiFlashPtr->FSRFlag) {
      if ((FlashStatus[1] & 0x80) != 0) {
        break;
      }
    } else {
      if ((FlashStatus[1] & 0x01) == 0) {
        break;
      }
    }
  }

  return 0;
}

/*****************************************************************************/
/**
 *
 * This function erases the sectors in the  serial Flash connected to the
 * QSPIPSU interface.
 *
 * @param	QspiPsuPtr is a pointer to the QSPIPSU driver component to use.
 * @param	Address contains the address of the first sector which needs to
 *		be erased.
 * @param	ByteCount contains the total size to be erased.
 *
 * @return	XST_SUCCESS if successful, else XST_FAILURE.
 *
 * @note	None.
 *
 ******************************************************************************/
static XStatus FlashErase(QspiFlashDev *QspiFlashPtr, u32 Address,
                          u32 ByteCount)
{
  XQspiPsu *QspiPsuPtr = &QspiFlashPtr->Qspi;
  const FlashInfo *Info = QspiFlashPtr->Info;
  u8 WriteEnableCmd;
  u8 ReadStatusCmd;
  u8 FlashStatus[2];
  u8 WriteBfrPtr[5];
  int Sector;
  u32 RealAddr;
  u32 NumSect;
  XStatus Status;
  u32 SectSize;
  u32 SectMask;
  XQspiPsu_Msg FlashMsg[2] = { 0 };

  WriteEnableCmd = WRITE_ENABLE_CMD;

	if(QspiPsuPtr->Config.ConnectionMode == XQSPIPSU_CONNECTION_MODE_PARALLEL) {
		SectMask = Info->SectMask - Info->SectSize;
		SectSize = Info->SectSize * 2;
		NumSect = Info->NumSect;
	} else if (QspiPsuPtr->Config.ConnectionMode == XQSPIPSU_CONNECTION_MODE_STACKED) {
		NumSect = Info->NumSect * 2;
		SectMask = Info->SectMask;
		SectSize = Info->SectSize;
	} else {
		SectSize = Info->SectSize;
		NumSect = Info->NumSect;
		SectMask = Info->SectMask;
	}

  /*
   * If erase size is same as the total size of the flash, use bulk erase
   * command or die erase command multiple times as required
   */
  if (ByteCount == NumSect * SectSize) {
    if (QspiPsuPtr->Config.ConnectionMode == XQSPIPSU_CONNECTION_MODE_STACKED) {
      XQspiPsu_SelectFlash(QspiPsuPtr, XQSPIPSU_SELECT_FLASH_CS_LOWER,
                           XQSPIPSU_SELECT_FLASH_BUS_LOWER);
    }

    BulkErase(QspiFlashPtr);

    /*
     * If stacked mode, bulk erase second flash
     */
    if (QspiPsuPtr->Config.ConnectionMode == XQSPIPSU_CONNECTION_MODE_STACKED) {
      XQspiPsu_SelectFlash(QspiPsuPtr, XQSPIPSU_SELECT_FLASH_CS_UPPER,
                           XQSPIPSU_SELECT_FLASH_BUS_LOWER);

      BulkErase(QspiFlashPtr);
    }

    return XST_SUCCESS;
  }

  /*
   * If the erase size is less than the total size of the flash, use
   * sector erase command
   */

  /*
   * Calculate no. of sectors to erase based on byte count
   */
  NumSect = ByteCount / SectSize + 1;

  /*
   * If ByteCount to k sectors,
   * but the address range spans from N to N+k+1 sectors, then
   * increment no. of sectors to be erased
   */

  if (((Address + ByteCount) & SectMask) ==
      ((Address + (NumSect * SectSize)) & SectMask)) {
    NumSect++;
  }

  for (Sector = 0; Sector < NumSect; Sector++) {
    /*
     * Translate address based on type of connection
     * If stacked assert the slave select based on address
     */
    RealAddr = GetRealAddr(QspiFlashPtr, Address);

    /*
     * Send the write enable command to the Flash so that it can be
     * written to, this needs to be sent as a separate
     * transfer before the write
     */
    FlashMsg[0].TxBfrPtr  = &WriteEnableCmd;
    FlashMsg[0].RxBfrPtr  = NULL;
    FlashMsg[0].ByteCount = 1;
    FlashMsg[0].BusWidth  = XQSPIPSU_SELECT_MODE_SPI;
    FlashMsg[0].Flags     = XQSPIPSU_MSG_FLAG_TX;

    Status = XQspiPsu_PolledTransfer(QspiPsuPtr, FlashMsg, 1);
    if (Status != XST_SUCCESS) {
      return XST_FAILURE;
    }
    WriteBfrPtr[COMMAND_OFFSET] = QspiFlashPtr->EraseCommand;

    /*
     * To be used only if 4B address sector erase cmd is
     * supported by flash
     */
    if (Info->FlashDeviceSize > SIXTEENMB) {
      WriteBfrPtr[ADDRESS_1_OFFSET] = (u8)((RealAddr & 0xFF000000) >> 24);
      WriteBfrPtr[ADDRESS_2_OFFSET] = (u8)((RealAddr & 0xFF0000) >> 16);
      WriteBfrPtr[ADDRESS_3_OFFSET] = (u8)((RealAddr & 0xFF00) >> 8);
      WriteBfrPtr[ADDRESS_4_OFFSET] = (u8)(RealAddr & 0xFF);
      FlashMsg[0].ByteCount         = 5;
    } else {
      WriteBfrPtr[ADDRESS_1_OFFSET] = (u8)((RealAddr & 0xFF0000) >> 16);
      WriteBfrPtr[ADDRESS_2_OFFSET] = (u8)((RealAddr & 0xFF00) >> 8);
      WriteBfrPtr[ADDRESS_3_OFFSET] = (u8)(RealAddr & 0xFF);
      FlashMsg[0].ByteCount         = 4;
    }
    FlashMsg[0].TxBfrPtr = WriteBfrPtr;
    FlashMsg[0].RxBfrPtr = NULL;
    FlashMsg[0].BusWidth = XQSPIPSU_SELECT_MODE_SPI;
    FlashMsg[0].Flags    = XQSPIPSU_MSG_FLAG_TX;

    Status = XQspiPsu_PolledTransfer(QspiPsuPtr, FlashMsg, 1);
    if (Status != XST_SUCCESS) {
      return XST_FAILURE;
    }

    /*
     * Wait for the erase command to be completed
     */
    while (1) {
      ReadStatusCmd         = QspiFlashPtr->StatusCommand;
      FlashMsg[0].TxBfrPtr  = &ReadStatusCmd;
      FlashMsg[0].RxBfrPtr  = NULL;
      FlashMsg[0].ByteCount = 1;
      FlashMsg[0].BusWidth  = XQSPIPSU_SELECT_MODE_SPI;
      FlashMsg[0].Flags     = XQSPIPSU_MSG_FLAG_TX;

      FlashMsg[1].TxBfrPtr  = NULL;
      FlashMsg[1].RxBfrPtr  = FlashStatus;
      FlashMsg[1].ByteCount = 2;
      FlashMsg[1].BusWidth  = XQSPIPSU_SELECT_MODE_SPI;
      FlashMsg[1].Flags     = XQSPIPSU_MSG_FLAG_RX;
      if (QspiPsuPtr->Config.ConnectionMode ==
          XQSPIPSU_CONNECTION_MODE_PARALLEL) {
        FlashMsg[1].Flags |= XQSPIPSU_MSG_FLAG_STRIPE;
      }

      Status = XQspiPsu_PolledTransfer(QspiPsuPtr, FlashMsg, 2);
      if (Status != XST_SUCCESS) {
        return XST_FAILURE;
      }

      if (QspiPsuPtr->Config.ConnectionMode ==
          XQSPIPSU_CONNECTION_MODE_PARALLEL) {
        if (QspiFlashPtr->FSRFlag) {
          FlashStatus[1] &= FlashStatus[0];
        } else {
          FlashStatus[1] |= FlashStatus[0];
        }
      }

      if (QspiFlashPtr->FSRFlag) {
        if ((FlashStatus[1] & 0x80) != 0) {
          break;
        }
      } else {
        if ((FlashStatus[1] & 0x01) == 0) {
          break;
        }
      }
    }
    Address += SectSize;
  }

  return 0;
}

// ======================================================

XStatus QspiFlashOpen(QspiFlashDev *QspiFlashPtr, u16 DeviceId)
{
  XStatus Status;
  XQspiPsu_Config *QspiPsuConfig;
  XQspiPsu *QspiPsuInstancePtr = &QspiFlashPtr->Qspi;

  /*
   * Initialize the QSPIPSU driver so that it's ready to use
   */
  QspiPsuConfig = XQspiPsu_LookupConfig(DeviceId);
  if (QspiPsuConfig == NULL) {
    return XST_FAILURE;
  }

  /*
   * In Dual parallel mode ZynqMP GQSPI writes data
   * in bytes(Even bytes in lower flash and
   * odd bytes in upper flash), where as LQSPI reads
   * the data in bitwise. So this is causing
   * data mismatch while reading. So proceed with single
   * mode irrespective of flash connection.
   */
  QspiPsuConfig->ConnectionMode = XQSPIPSU_CONNECTION_MODE_SINGLE;

  Status = XQspiPsu_CfgInitialize(QspiPsuInstancePtr, QspiPsuConfig,
                                  QspiPsuConfig->BaseAddress);
  if (Status != XST_SUCCESS) {
    return XST_FAILURE;
  }

  xil_printf("Cfg Init done, Baseaddress: 0x%x\n\r",
             QspiPsuInstancePtr->Config.BaseAddress);

  /*
   * Set Manual Start
   */
  xil_printf("Set options 1...\n\r");
  XQspiPsu_SetOptions(QspiPsuInstancePtr, XQSPIPSU_MANUAL_START_OPTION);

  xil_printf("Set Prescalar...\n\r");
  /*
   * Set the prescaler for QSPIPSU clock
   */
  XQspiPsu_SetClkPrescaler(QspiPsuInstancePtr, XQSPIPSU_CLK_PRESCALE_8);

  XQspiPsu_SelectFlash(QspiPsuInstancePtr, XQSPIPSU_SELECT_FLASH_CS_LOWER,
                       XQSPIPSU_SELECT_FLASH_BUS_LOWER);

  /*
   * Read flash ID and obtain all flash related information
   * It is important to call the read id function before
   * performing proceeding to any operation, including
   * preparing the WriteBuffer
   */
  xil_printf("Read ID...\n\r");
  Status = FlashReadID(QspiFlashPtr);
  if (Status != XST_SUCCESS) {
    return XST_FAILURE;
  }

  xil_printf("Flash connection mode : %d\n\r", QspiPsuConfig->ConnectionMode);
  xil_printf("where 0 - Single; 1 - Stacked; 2 - Parallel\n\r");

  const FlashInfo *Info = QspiFlashPtr->Info;

  QspiFlashPtr->PageSize = Info->PageSize;

  /*
   * Initialize MaxData according to page size.
   */
  if (QspiPsuConfig->ConnectionMode == XQSPIPSU_CONNECTION_MODE_PARALLEL)
    QspiFlashPtr->PageSize *= 2;

  /*
   * Some flash needs to enable Quad mode before using
   * quad commands.
   */
  Status = FlashEnableQuadMode(QspiFlashPtr);
  if (Status != XST_SUCCESS)
    return XST_FAILURE;

  /*
   * Address size and read command selection
   * Micron flash on REMUS doesn't support these 4B write/erase commands
   */
  if (QspiPsuInstancePtr->Config.BusWidth == BUSWIDTH_SINGLE)
    QspiFlashPtr->ReadCommand = FAST_READ_CMD;
  else if (QspiPsuInstancePtr->Config.BusWidth == BUSWIDTH_DOUBLE)
    QspiFlashPtr->ReadCommand = DUAL_READ_CMD;
  else
    QspiFlashPtr->ReadCommand = QUAD_READ_CMD;

  QspiFlashPtr->WriteCommand = WRITE_CMD;
  QspiFlashPtr->EraseCommand = SEC_ERASE_CMD;
  QspiFlashPtr->StatusCommand = READ_STATUS_CMD;
  QspiFlashPtr->FSRFlag = 0;

  // only support 1 die flash
  Xil_AssertVoid(Info->NumDie == 1);

  if (Info->FlashDeviceSize > SIXTEENMB) {
    Status = FlashEnterExit4BAddMode(QspiFlashPtr, ENTER_4B);

    if (Status != XST_SUCCESS) {
      return XST_FAILURE;
    }

    if (QspiFlashPtr->Vendor == SPANSION_ID) {
      if (QspiPsuInstancePtr->Config.BusWidth == BUSWIDTH_SINGLE)
        QspiFlashPtr->ReadCommand = FAST_READ_CMD_4B;
      else if (QspiPsuInstancePtr->Config.BusWidth == BUSWIDTH_DOUBLE)
        QspiFlashPtr->ReadCommand = DUAL_READ_CMD_4B;
      else
        QspiFlashPtr->ReadCommand = QUAD_READ_CMD_4B;

      QspiFlashPtr->WriteCommand = WRITE_CMD_4B;
      QspiFlashPtr->EraseCommand = SEC_ERASE_CMD_4B;
    }
  }

  return XST_SUCCESS;
}

XStatus QspiFlashWrite(QspiFlashDev *QspiFlashPtr, u32 DestAddress, const u8 *Data,
                       s32 Length)
{
  XQspiPsu *QspiPsuInstancePtr = &QspiFlashPtr->Qspi;
  s32 PageSize = QspiFlashPtr->PageSize;
  s32 PageSizeMask             = PageSize - 1;
  s32 RemainSize               = Length;
  XStatus Status;

  if (FlashErase(QspiFlashPtr, DestAddress, Length) != XST_SUCCESS)
    return XST_FAILURE;

  s32 Size         = PageSize - (DestAddress & PageSizeMask);
  u32 WriteAddress = DestAddress;

  if (Size != 0) {
    Size = MIN(Size, Length);

    Status = FlashProgram(QspiFlashPtr, WriteAddress, Size, Data);

    if (Status != XST_SUCCESS)
      return Status;

    WriteAddress += Size;
    Data += Size;
    RemainSize -= Size;
  }

  while (RemainSize > 0) {
    Size = MIN(RemainSize, PageSize);

    Status = FlashProgram(QspiFlashPtr, WriteAddress, Size, Data);

    if (Status != XST_SUCCESS)
      break;

    WriteAddress += Size;
    Data += Size;
    RemainSize -= Size;
  }

  return Status;
}

XStatus QspiFlashRead(QspiFlashDev *QspiFlashPtr, u32 SourceAddress, u8 *Data,
                      s32 Length)
{
  return FlashRead(QspiFlashPtr, SourceAddress, Length,
                   QspiFlashPtr->ReadCommand, Data);
}
