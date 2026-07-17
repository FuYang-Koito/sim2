#pragma once

#include <stddef.h>
#include <stdint.h>

#define SIZE_4K   (4096)
#define SIZE_16K  (16384)
#define SIZE_32K  (32768)
#define SIZE_64K  (65536)
#define SIZE_128K (65536 * 2)
#define SIZE_256K (262144)
#define SIZE_1M   (1048576)

#define REGION_ALLOC_SIZE SIZE_1M

#define VMEM_ULTRA_BASE_OFFSET (0x40000000)

#define VMEM_REGION_CONFIG          (0)
#define VMEM_REMOTE_ACTION          (1)
#define VMEM_REMOTE_ACTION_BUFFER   (2)
#define VMEM_REGION_CHARGE_TABLE    (3)
#define VMEM_REGION_REGINIT         (4)
#define VMEM_REGION_REF_CHGTABLE    (5)
#define VMEM_REGION_DST_CORR_TABLE  (6)
#define VMEM_REGION_COUNT           (7)

#define NVM_CONFIG_PSI      0x44415053
#define NVM_CONFIG_OFFSET   0x1000000         // 16MB
#define NVM_CONFIG_SIZE     sizeof(sys_conf)

#define NVM_CHARGE_TABLE_OFFSET 0x1080000    // 16MB + 512KB
#define NVM_CHARGE_TABLE_SIZE   sizeof(charging_table)

#define NVM_CHARGE_TABLE_PSI_OFFSET (NVM_CHARGE_TABLE_OFFSET + 128*1024)
#define NVM_CHARGE_TABLE_PSI_MAGIC  0x54474843  // "CHGT"

#define NVM_DST_CORR_TABLE_OFFSET   0x1110000
#define NVM_DST_CORR_TABLE_SIZE     sizeof(dist_correction_table)
#define NVM_DST_CORR_TABLE_PSI      0x54534944 // "DIST"

#define NVM_REGISTER_INIT_OFFSET    0x1100000   // 17MB
// #define NVM_REGISTER_INIT_SIZE      (16 * 1024) // 16KB

#define VMEM_FLAG_NO_FLUSH (0x01)

int vcheck_access(uint32_t addr, size_t size);
int vwrite_opts(uint32_t addr, size_t size, const uint8_t *data,
                uint32_t flags);

static inline int vwrite(uint32_t addr, size_t size, const uint8_t *data)
{
  return vwrite_opts(addr, size, data, 0);
}

int vread(uint32_t addr, size_t size, uint8_t *buff);
uint8_t *vread_ptr(uint32_t addr);
