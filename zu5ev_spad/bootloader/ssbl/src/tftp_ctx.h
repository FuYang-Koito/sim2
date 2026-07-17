#pragma once

#include <stdbool.h>
#include "xil_types.h"
#include "lwip/arch.h"
#include "lwip/pbuf.h"
#include "lwip/apps/tftp_server.h"

/// Max image size is 7MB
#define SIZE_7MB   (7 * 1024 * 1024)

/// TFTP upload file name is "APPIMG"
#define APPIMG     "APPIMG"

typedef struct appimg_state_s {
  u32  offset;
  u32  capacity;
  u8  *buf;
  u32  attrs;
  bool inuse;
} appimg_state;

extern struct tftp_context appimg_tftp_ctx;
extern appimg_state appimg_ctx;

/// Open file for read/write.
/// @param fname Filename
/// @param mode Mode string from TFTP RFC 1350 (netascii, octet, mail)
/// @param write Flag indicating read (0) or write (!= 0) access
/// @returns File handle supplied to other functions
void *appimg_open(const char *fname, const char *mode, u8_t write);


/// @brief Close file handle
/// @param handle File handle returned by open()
void appimg_close(void *handle);

/// @brief Read from app image file
/// @param handle File handle returned by open()
/// @param buf Target buffer to copy read data to
/// @param bytes Number of bytes to copy to buf
/// @returns &gt;= 0: Success; &lt; 0: Error
int appimg_read(void *handle, void *buf, int bytes);

/// @brief Write to app image file
/// @param handle File handle returned by open()
/// @param pbuf PBUF adjusted such that payload pointer points
///             to the beginning of write data. In other words,
///             TFTP headers are stripped off.
/// @returns &gt;= 0: Success; &lt; 0: Error
int appimg_write(void *handle, struct pbuf *p);