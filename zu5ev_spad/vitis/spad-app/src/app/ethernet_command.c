#include <lwip/ip.h>
#include <string.h>
#include <system_config.h>

#include "ethernet_command.h"
#include "vmem.h"

#define CEPTON_CRC16_INIT   (0X0000U)
#define CEPTON_CRC16_XO_ROT (0x0000U)
extern const uint16_t cept_crc16_table[256];

#define COMMAND_EXECUTOR_DELAY_1MS (1)

struct __attribute__((packed)) eth_command {
  struct eth_command_hdr hdr;
  uint8_t payload[];
};

struct __attribute__((packed)) eth_response {
  struct eth_response_hdr hdr;
  uint8_t payload[];
};

static uint16_t cept_crc16_digest(const uint8_t *m, int m_len,
                                  const uint16_t *crc_tbl,
                                  const uint16_t crc_init,
                                  const uint16_t crc_xo_rot)
{
  uint16_t crc            = crc_init;
  const uint8_t *read_ptr = m;
  uint32_t digest_len     = m_len;
  while (digest_len > 0) {
    crc = crc_tbl[(crc ^ *read_ptr) & 0xFFL] ^ (crc >> 8);
    ++read_ptr;
    --digest_len;
  }
  crc = crc ^ crc_xo_rot;
  return crc;
}

static int eth_command_checksum_digest(const uint8_t *start, int length,
                                       uint16_t *digest)
{
  *digest = cept_crc16_digest(start, length, cept_crc16_table,
                              CEPTON_CRC16_INIT, CEPTON_CRC16_XO_ROT);
  return 0;
}

static int eth_command_hdr_verify(const struct eth_command *cmd, int size)
{
  if (size < ETH_COMMAND_MIN_SIZE)
    return ECMD_ERROR_INVALID_LENGTH;

  // signature
  if (cmd->hdr.signature != ETH_COMMAND_SIGNATURE)
    return ECMD_ERROR_INVALID_SIGNATURE;

  // serial number
  if (cmd->hdr.serial_number != ETH_COMMAND_WILDCARD_SERIAL_NUMBER &&
      cmd->hdr.serial_number != sys_conf.serial_number &&
      cmd->hdr.id != ETH_COMMAND_DUMP) {
    return ECMD_ERROR_INVALID_SN;
  }

  if (cmd->hdr.id != ETH_COMMAND_SET_REG &&
      cmd->hdr.id != ETH_COMMAND_GET_REG) {
    // DUMP command is legacy support
    if (cmd->hdr.id == ETH_COMMAND_DUMP || cmd->hdr.id == ETH_COMMAND_REBOOT ||
        cmd->hdr.id == ETH_COMMAND_JMP_TO_FACTORY)
      return ECMD_SUCCESS;
    else
      return ECMD_ERROR_INVALID_COMMAND_ID;
  }

  // reserved sequence ID
  if (cmd->hdr.sequence_id > ETH_COMMAND_MAX_SEQENCE_NUMBER)
    return ECMD_ERROR_INVALID_SEQUENCE_ID;

  return ECMD_SUCCESS;
}

static int eth_command_crc_verify(const struct eth_command *cmd, int size)
{
  uint16_t crc_digest;
  eth_command_checksum_digest(
      cmd->payload, size - sizeof(struct eth_command_hdr), &crc_digest);
  if (cmd->hdr.checksum != crc_digest)
    return ECMD_ERROR_INVALID_CRC;

  return ECMD_SUCCESS;
}

static void assemble_dump_resp(struct eth_command_dump_resp *resp)
{
  memset(resp, 0, sizeof(*resp));
  resp->model_enum    = X120_ULTRA_MODEL_ENUM;
  resp->serial_number = sys_conf.serial_number;
  memcpy(resp->src_mac_addr, sys_conf.src_mac, 6);
  memcpy(resp->dest_mac_addr, "\xFF\xFF\xFF\xFF\xFF\xFF", 6);
  resp->src_ip           = sys_conf.src_ip;
  resp->dest_ip          = sys_conf.point_dest_ip;
  resp->src_port         = sys_conf.point_src_port;
  resp->dest_port        = sys_conf.point_dest_port;
  resp->software_sku     = 0;
  resp->app_mode_present = 1;
  resp->nvm_busy         = 0;
}

static void eth_command_dump_response(struct pbuf *pbuf)
{
  struct eth_command_dump_resp *resp = pbuf->payload;

  assemble_dump_resp(resp);
}

static int eth_command_reboot()
{
  return ECMD_ERROR_INVALID_COMMAND_ID;
}

/// @brief Function that soft reset the APU and jump to bootloader image
/// @return always 0
/// @note this function will never return
static int eth_command_jmp_to_factory()
{
  jumping_to_factory = true;
  return ECMD_SUCCESS;
}

void eth_command_udp_handler(__attribute__((unused)) void *arg,
                             struct udp_pcb *pcb, struct pbuf *p,
                             const ip_addr_t *addr, u16_t port)
{
  int ec = ECMD_SUCCESS;
  const struct eth_command *cmd = (const struct eth_command *)p->payload;
  const struct eth_command_get *eth_getter =
      (const struct eth_command_get *)cmd->payload;
  const struct eth_command_set *eth_setter =
      (const struct eth_command_set *)cmd->payload;
  uint32_t command_transaction_size =
      p->tot_len - sizeof(struct eth_command_hdr);

  struct pbuf *pbuf = NULL;
  if (cmd->hdr.id == ETH_COMMAND_DUMP) {
    pbuf = pbuf_alloc(PBUF_TRANSPORT, sizeof(struct eth_command_dump_resp),
                      PBUF_RAM);
  } else if (cmd->hdr.id == ETH_COMMAND_GET_REG) {
    pbuf = pbuf_alloc(PBUF_TRANSPORT,
                      sizeof(struct eth_response) + eth_getter->size, PBUF_RAM);
  } else {
    pbuf = pbuf_alloc(PBUF_TRANSPORT, sizeof(struct eth_response), PBUF_RAM);
  }

  if (!pbuf) {
    goto eth_command_skip;
  }
  struct eth_response *resp = (struct eth_response *)pbuf->payload;

  ec = eth_command_hdr_verify(cmd, p->tot_len);
  if (ec != ECMD_SUCCESS)
    goto eth_command_asm_resp;

  // legacy command that doesn't need crc check
  if (cmd->hdr.id == ETH_COMMAND_DUMP) {
    eth_command_dump_response(pbuf);
    // common command that doesn't need error code
    goto eth_command_send_resp;
  } else if (cmd->hdr.id == ETH_COMMAND_REBOOT) {
    ec = eth_command_reboot();
    goto eth_command_asm_resp;
  } else if (cmd->hdr.id == ETH_COMMAND_JMP_TO_FACTORY) {
    ec = eth_command_jmp_to_factory();
    goto eth_command_asm_resp;
  }

  ec = eth_command_crc_verify(cmd, p->tot_len);
  if (ec != ECMD_SUCCESS)
    goto eth_command_asm_resp;

  uint32_t vm_flag = 0;
  if (cmd->hdr.property.cmd_volatile) {
    vm_flag |= VMEM_FLAG_NO_FLUSH;
  }

  if (cmd->hdr.id == ETH_COMMAND_SET_REG) {
    if (command_transaction_size <
        eth_setter->size + ETH_COMMAND_TRANSACTION_HDR_SIZE) {
      ec = ECMD_ERROR_INVALID_LENGTH;
    } else if (cmd->hdr.serial_number == ETH_COMMAND_WILDCARD_SERIAL_NUMBER &&
               cmd->hdr.serial_number != sys_conf.serial_number) {
      ec = ECMD_ERROR_INVALID_SN;
    } else {
      ec = vwrite_opts(eth_setter->address, eth_setter->size,
                       eth_setter->payload, vm_flag);
    }
  } else if (cmd->hdr.id == ETH_COMMAND_GET_REG) {
    if (command_transaction_size < ETH_COMMAND_TRANSACTION_HDR_SIZE) {
      ec = ECMD_ERROR_INVALID_LENGTH;
    } else {
      ec = vread(eth_getter->address, eth_getter->size, resp->payload);
      if (ec != ECMD_SUCCESS) {
        pbuf_realloc(pbuf, sizeof(struct eth_response));
      }
    }
  } else {
    ec = ECMD_ERROR_INVALID_COMMAND_ID;
  }

  if (ec != ECMD_SUCCESS)
    goto eth_command_asm_resp;

eth_command_asm_resp:
  resp->hdr.signature   = ETH_COMMAND_RETURN_SIGNATURE;
  resp->hdr.error_code  = ec;
  resp->hdr.sequence_id = cmd->hdr.sequence_id;
  resp->hdr.reserved    = 0;

eth_command_send_resp:
  udp_sendto(pcb, pbuf, addr, port);
  pbuf_free(pbuf);
eth_command_skip:
  pbuf_free(p);
}
