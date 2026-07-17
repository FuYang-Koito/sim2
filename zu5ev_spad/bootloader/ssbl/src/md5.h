/*
 * md5.h
 *
 *  Created on: May 29, 2018
 *      Author: cepton
 */

#ifndef _CRYPTO_MD5_H__
#define _CRYPTO_MD5_H__

#include "xil_types.h"

#define MD5LENGTH 16

struct MD5Context {
	u32 buf[4];
	u32 bits[2];
	u8 in[64];
};

typedef struct MD5Context MD5_CTX;

void MD5Init(struct MD5Context *context);
void MD5Update(struct MD5Context *context, u8 const *buf, u32 len);
void MD5Final(u8 digest[MD5LENGTH], struct MD5Context *context);
void MD5Transform(u32 buf[4], u32 const in[16]);

#endif /* _CRYPTO_MD5_H__ */