#include "vmem.h"

#include <charge_control.h>
#include <driver/imx4x9_dev.h>
#include <driver/imx4x9_signal_ctrl.h>
#include <driver/sony_imx479.h>
#include <peripheral.h>
#include <sleep.h>
#include <string.h>
#include <system_config.h>
#include <utils.h>
#include <xpseudo_asm.h>

#include "driver/mst_driver.h"
#include "inter_processor.h"
#include "remote_action_call.h"
#include "nvm_mgr.h"
#include "retro_classification.h"

#define RANGE_CONTAINS_VALUE(lo, hi, x)   ((x) >= (lo) && (x) < (hi))

#define MEMBERSIZE(type, member)     sizeof(((type *)0)->member)

#define MEMBEROFFSET(type, member)   offsetof(type, member)

#define MEMBERLAST(type, member)     \
  (MEMBEROFFSET(type, member) + MEMBERSIZE(type, member))

#define RANGE_OVERLAPPED(s0, e0, s1, e1)  (!((e1) <= (s0) || (s1) >= (e0)))

// range contains [offset, offset + sizeof(member))
#define RANGE_CONTAINS_MEMBER(s, e, t, m)  \
  RANGE_OVERLAPPED(s, e, MEMBEROFFSET(t, m), MEMBEROFFSET(t, m) + MEMBERSIZE(t, m))

// range contains [offset, offset + n)
#define RANGE_CONTAINS_MEMBER_VAR(s, e, t, m, n) \
  RANGE_OVERLAPPED(s, e, MEMBEROFFSET(t, m), MEMBEROFFSET(t, m) + (n))

#define SYSCFG_MEMBER_CHANGE(f)        RANGE_CONTAINS_MEMBER(start, end, struct system_config, f)
#define SYSCFG_MEMBER_CHANGE_VAR(f, n) RANGE_CONTAINS_MEMBER_VAR(start, end, struct system_config, f, n)

struct system_config sys_conf = { 0 };

static u8 *ipc_sys_conf = (u8 *)&a53_ipc_shm.syscfg;

gen2_charging_table charging_table __attribute__((aligned(4)));

// s32 dist_correction_table[DIST_CORR_TABLE_SIZE] __aligned(4);

uint8_t register_init_data[NVM_REGISTER_INIT_SIZE];
struct vmem_region {
  uint32_t base_addr;
  uint32_t size;

  uintptr_t ram_shallow_ptr;

  // FIXME: provide accessor
  int (*flush)(void);
  int (*commit)(const uint8_t *, uint32_t, size_t);
};

static int sys_config_flush(void)
{
  XStatus status = QspiFlashWrite(&flash_dev, NVM_CONFIG_OFFSET,
                                  (u8 *)&sys_conf, NVM_CONFIG_SIZE);
  return status == XST_SUCCESS ? 0 : -1;
}

static int charge_table_flush(void)
{
  XStatus status = QspiFlashWrite(&flash_dev, NVM_CHARGE_TABLE_OFFSET,
                                  (u8 *)&charging_table, NVM_CHARGE_TABLE_SIZE);
  return status == XST_SUCCESS ? 0 : -1;
}

static int regset_init_config_flush(void)
{
  XStatus status = QspiFlashWrite(&flash_dev, NVM_REGISTER_INIT_OFFSET,
                                  (u8 *)register_init_data, NVM_REGISTER_INIT_SIZE);
  return status == XST_SUCCESS ? 0 : -1;
}

static int dist_correction_table_flush(void)
{
  XStatus status = QspiFlashWrite(&flash_dev, NVM_DST_CORR_TABLE_OFFSET,
                                  (u8 *)&dist_correction_table, NVM_DST_CORR_TABLE_SIZE);
  return status == XST_SUCCESS ? 0 : -1;
}

static int commit_sys_config(const uint8_t *data, uint32_t offset, size_t len);
static int commit_charge_table(const uint8_t *data, uint32_t offset, size_t len);
static int commit_ref_charge_table(const uint8_t *data, uint32_t offset, size_t len);
static int commit_regset_init_config(const uint8_t *data, uint32_t offset, size_t len);
static int commit_dist_correction_table(const uint8_t *data, uint32_t offset, size_t len);

static const struct vmem_region vmems[] = {
    [VMEM_REGION_CONFIG] =
        {
            .base_addr = VMEM_ULTRA_BASE_OFFSET +
                         VMEM_REGION_CONFIG * REGION_ALLOC_SIZE,
            .size = sizeof(sys_conf),
            .ram_shallow_ptr = (uintptr_t)&sys_conf,
            .flush = sys_config_flush,
            .commit = commit_sys_config,
        },

    [VMEM_REMOTE_ACTION] =
        {
            .base_addr = VMEM_ULTRA_BASE_OFFSET +
                         VMEM_REMOTE_ACTION * REGION_ALLOC_SIZE,
            .size = REMOTE_ACTION_CALL_MAX_ARGS_SIZE,
            .commit = execute_imx4x9_subcommand,
        },

    [VMEM_REMOTE_ACTION_BUFFER] =
        {
            .base_addr = VMEM_ULTRA_BASE_OFFSET +
                         VMEM_REMOTE_ACTION_BUFFER * REGION_ALLOC_SIZE,
            .size = REMOTE_ACTION_CALL_MAX_ARGS_SIZE,
            .ram_shallow_ptr = (uintptr_t)imx4x9_register_read_buf,
        },
    [VMEM_REGION_CHARGE_TABLE] =
        {
            .base_addr = VMEM_ULTRA_BASE_OFFSET +
                         VMEM_REGION_CHARGE_TABLE * REGION_ALLOC_SIZE,
            .size = sizeof(charging_table.active_charging_table),
            .ram_shallow_ptr = (uintptr_t)&(charging_table.active_charging_table),
            .flush = charge_table_flush,
            .commit = commit_charge_table,
        },
    [VMEM_REGION_REGINIT] =
        {
            .base_addr = VMEM_ULTRA_BASE_OFFSET +
                         VMEM_REGION_REGINIT * REGION_ALLOC_SIZE,
            .size = sizeof(register_init_data),
            .ram_shallow_ptr = (uintptr_t)register_init_data,
            .flush = regset_init_config_flush,
            .commit = commit_regset_init_config,
        },
    [VMEM_REGION_REF_CHGTABLE] =
        {
            .base_addr = VMEM_ULTRA_BASE_OFFSET +
                         VMEM_REGION_REF_CHGTABLE * REGION_ALLOC_SIZE,
            .size = sizeof(charging_table.ref_charging_table),
            .ram_shallow_ptr = (uintptr_t)&(charging_table.ref_charging_table),
            // share share `flush` function cause both tables are stored in the same flash sectors
            .flush = charge_table_flush,
            .commit = commit_ref_charge_table,
        },
    [VMEM_REGION_DST_CORR_TABLE] =
        {
            .base_addr = VMEM_ULTRA_BASE_OFFSET +
                         VMEM_REGION_DST_CORR_TABLE * REGION_ALLOC_SIZE,
            .size = sizeof(dist_correction_table),
            .ram_shallow_ptr = (uintptr_t)dist_correction_table,
            .flush = dist_correction_table_flush,
            .commit = commit_dist_correction_table,
        },
};

static const struct vmem_region *get_vmem_desc(uint32_t addr)
{
  uint32_t region_id = (addr - VMEM_ULTRA_BASE_OFFSET) / REGION_ALLOC_SIZE;
  if (region_id < ARRAY_SIZE(vmems)) {
    return &vmems[region_id];
  } else {
    return NULL;
  }
}

static int region_access_is_valid(const struct vmem_region *reg,
                                  uint32_t offset, size_t size)
{
  return (reg != NULL) && ((offset + size) <= reg->size);
}

int vcheck_access(uint32_t addr, size_t size)
{
  const struct vmem_region *reg = get_vmem_desc(addr);
  uint32_t offset = addr - reg->base_addr;
  return region_access_is_valid(reg, offset, size);
}

int vwrite_opts(uint32_t addr, size_t size, const uint8_t *data, uint32_t flags)
{
  const struct vmem_region *reg = get_vmem_desc(addr);
  uint32_t offset = addr - reg->base_addr;
  int ec = 0;
  if (region_access_is_valid(reg, offset, size)) {
    if (reg->ram_shallow_ptr) {
      memcpy((void *)(reg->ram_shallow_ptr + offset), data, size);
    }
    if (reg->commit) {
      ec = reg->commit(data, offset, size);
    }
    if (ec == 0) {
      if (((flags & VMEM_FLAG_NO_FLUSH) == 0) && reg->flush) {
        ec = reg->flush();
      }
    }
  } else {
    ec = -1;
  }
  return ec;
}

int vread(uint32_t addr, size_t size, uint8_t *buff)
{
  const struct vmem_region *reg = get_vmem_desc(addr);
  uint32_t offset = addr - reg->base_addr;
  if (region_access_is_valid(reg, offset, size)) {
    if (reg->ram_shallow_ptr) {
      memcpy(buff, (void *)(reg->ram_shallow_ptr + offset), size);
    }
    return 0;
  } else {
    return -1;
  }
}

uint8_t *vread_ptr(uint32_t addr)
{
  const struct vmem_region *reg = get_vmem_desc(addr);
  uint32_t offset = addr - reg->base_addr;
  if (reg)
    return (uint8_t *)(reg->ram_shallow_ptr + offset);
  else
    return NULL;
}

static int commit_sys_config(const uint8_t *data, uint32_t offset, size_t len)
{
  uint32_t start = offset;
  uint32_t end = start + len;

  slave_events_t ev = { .u = 0 };

  if (SYSCFG_MEMBER_CHANGE(hv)) {
    if (STATIC_HV_ENABLED(sys_conf.hv)) {
      inter_processor.bias_dac = HV_TO_DAC(sys_conf.hv);
    }
  }

  if (SYSCFG_MEMBER_CHANGE(spad_charge_mask)) {
    ChargeControlWirteChannelOnMask(XPAR_CHARGE_CONTROL_0_S00_AXI_BASEADDR,
                                    sys_conf.spad_charge_mask);
  }

  if (SYSCFG_MEMBER_CHANGE_VAR(single_laser_col_enable, 2) ||
      SYSCFG_MEMBER_CHANGE_VAR(trigger_period, 12)) {
    /// Stop firing for 1ms
    spad_trg_ctl_config(XPAR_SPAD_TRG_CTL_0_S00_AXI_BASEADDR,
                        false,
                        false, sys_conf.spad_trg_encoder_check,
                        sys_conf.spad_trg_enc_dir_invert);
    usleep(1000);

    // Re-configure power controller
    UltraLaserPowerController_Sync(&ultra_power_control);
  }

  if (SYSCFG_MEMBER_CHANGE_VAR(power_level, 2)) {
    ChargeControlSetPower(XPAR_CHARGE_CONTROL_0_S00_AXI_BASEADDR,
                          sys_conf.power_level & 0x1f, sys_conf.is_auto_power_enabled);
  }

  if (SYSCFG_MEMBER_CHANGE(probing_power_level)) {
      ChargeControlSetProbingPower(XPAR_CHARGE_CONTROL_0_S00_AXI_BASEADDR,
                               sys_conf.probing_power_level);
  }

  if (SYSCFG_MEMBER_CHANGE(pixel2laser_map) ||
      SYSCFG_MEMBER_CHANGE(pxl_overlap_count)) {

    if (sys_conf.pxl_overlap_count > 5)
      sys_conf.pxl_overlap_count = 5;
    buildFastIdMappings();

    /// set event flag to update mapping on slave core
    ev.new_mapping = 1;
  }

  if (SYSCFG_MEMBER_CHANGE_VAR(yy0_k1, 24) ||
      SYSCFG_MEMBER_CHANGE_VAR(yy_ref_k1, 12) ||
      SYSCFG_MEMBER_CHANGE(etalon_dist_thresh))
  {
    /// set event flag to update type calc LUT tables on slave core
    ev.new_retro_params = 1;
  }

  /// Make sure spad config aligned with spec
  nvm_sanitize_spad_config();

  /// Make sure max power distance LUTs are all sorted
  sanitize_mp_dst_tables();

  /// Configure SPAD control related drivers with up-to-date config
  imx4x9_trg_ctrl_config();

  /// Enable signal control after set new configuration
  spad_trg_ctl_config(XPAR_SPAD_TRG_CTL_0_S00_AXI_BASEADDR,
                      sys_conf.spad_sw_trigger_en == 0x01 &&
                      sys_conf.imx4x9_devsts_active == 0x01,
                      false,
                      sys_conf.spad_trg_encoder_check,
                      sys_conf.spad_trg_enc_dir_invert);

  mst_driver_param_sync();

  /// set event flag to update new parameters on slave core
  ev.new_params = 1;

  /// sync the change to the other A53 core
  memcpy(&ipc_sys_conf[offset], &(((const u8 *)&sys_conf)[offset]), len);

  /// make sure all memory to config copy is updated before posting events
  dmb();

  /// post the events to slave A53 cores
  a53_ipc_shm.events[0].u = ev.u;
  a53_ipc_shm.events[1].u = ev.u;

  return 0;
}

static int commit_charge_table(const uint8_t *data, uint32_t offset, size_t len)
{
  const u32 *table = (const u32 *)&charging_table.active_charging_table;
  int table_offset = offset / 4;
  int count = len / 4;

  ChargeControlWirteChargeTable(XPAR_CHARGE_CONTROL_0_S00_AXI_BASEADDR,
                                &table[table_offset], table_offset, count);
  return 0;
}

static int commit_ref_charge_table(const uint8_t *data, uint32_t offset, size_t len)
{
  const u32 *table = (const u32 *)&charging_table.ref_charging_table;
  int table_offset = offset / 4;
  int count = len / 4;

  ChargeControlWriteRefChargeTable(&ultra_power_control,
                                &table[table_offset], table_offset, count);
  return 0;
}

static int commit_regset_init_config(const uint8_t *data, uint32_t offset, size_t len)
{
  return 0;
}

static int commit_dist_correction_table(const uint8_t *data, uint32_t offset, size_t len)
{
  Xil_DCacheFlushRange((uintptr_t)&dist_correction_table[0],
                       sizeof(dist_correction_table));
  dmb();
  a53_ipc_shm.events[1].new_dist_corr_table = 1;
  return 0;
}
