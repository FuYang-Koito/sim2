#pragma once

#include <stdint.h>
#include <lwip/udp.h>

// "@CMD"
#define ETH_COMMAND_SIGNATURE (0x444d4340u)
// "@RES"
#define ETH_COMMAND_RETURN_SIGNATURE (0x53455240u)

#define ETH_COMMAND_WILDCARD_SERIAL_NUMBER (1)
#define ETH_COMMAND_MAX_SEQENCE_NUMBER     (0x7FFF)
#define CEPTON_ETHERNET_COMMAND_UDP_PORT   8809

#define ETH_COMMAND_MAX_SINGLE_READ_SIZE (1440)

// ============================================================================
// Return Code
#define ECMD_SUCCESS (0)

#define ECMD_WARNING                 (1)
#define ECMD_WARNING_PADDING_WRONG   (2)
#define ECMD_WARNING_TOO_MANY_CMD    (3)
#define ECMD_WARNING_OFFSET_OVERFLOW (4)

#define ECMD_ERROR                     (-1)
#define ECMD_ERROR_INVALID_CRC         (-2)
#define ECMD_ERROR_INVALID_LENGTH      (-3)
#define ECMD_ERROR_INVALID_PRIVILEGE   (-4)
#define ECMD_ERROR_INVALID_ADDR        (-5)
#define ECMD_ERROR_INVALID_SIGNATURE   (-6)
#define ECMD_ERROR_INVALID_SN          (-7)
#define ECMD_ERROR_INVALID_COMMAND_ID  (-8)
#define ECMD_ERROR_INVALID_SEQUENCE_ID (-9)
#define ECMD_ERROR_INVALID_READ_SIZE   (-10)
#define ECMD_ERROR_BUSY                (-11)
#define ECMD_ERROR_EXEC_TIMEOUT        (-12)
#define ECMD_ERROR_DEVICE_NOT_READY    (-13)
// ============================================================================

typedef enum {
  ETH_COMMAND_DUMP               = 1,
  ETH_COMMAND_REBOOT             = 7,
  ETH_COMMAND_SET_REG            = 23,
  ETH_COMMAND_GET_REG            = 25,
  ETH_COMMAND_SWITCH_PROG_MODE   = 27,
  ETH_COMMAND_REMOTE_ACTION_CALL = 28,
  ETH_COMMAND_ZYNQMP_OTA_EXIT    = 29,
  ETH_COMMAND_INVALID_COMMAND,
} eth_command_t;

typedef union {
  struct {
    uint16_t cmd_volatile      : 1;
    uint16_t protection_bypass : 1;
    uint16_t ack_upon_recv     : 1;
    uint16_t reserved          : 13;
  };
  uint16_t u;
} __attribute__((packed)) eth_command_property_t;

struct __attribute__((packed)) eth_command_hdr {
  uint32_t signature;
  uint32_t serial_number;
  uint16_t id;
  eth_command_property_t property;
  uint16_t sequence_id;
  uint16_t checksum;
};

struct __attribute__((packed)) eth_probe_hdr {
  uint32_t signature;
  uint32_t serial_number;
  uint16_t id;
  eth_command_property_t property;
};

struct __attribute__((packed)) eth_response_hdr {
  uint32_t signature;
  uint16_t sequence_id;
  int8_t error_code;
  int8_t nested_error;
};

struct __attribute__((packed)) eth_command_get {
  uint32_t address;
  uint16_t size;
};

struct __attribute__((packed)) eth_command_set {
  uint32_t address;
  uint16_t size;
  uint8_t payload[];
};

// min reaches at DUMP command
#define ETH_COMMAND_MIN_SIZE             (12)
#define ETH_COMMAND_TRANSACTION_HDR_SIZE sizeof(struct eth_command_get)

// this to be compatible with current Vista series
struct __attribute__((packed)) eth_command_dump_resp {
  uint32_t model_enum;  // firmware version will not be here
  uint32_t serial_number;
  uint8_t src_mac_addr[6];
  uint8_t dest_mac_addr[6];
  uint32_t src_ip;
  uint32_t dest_ip;
  uint16_t src_port;
  uint16_t dest_port;
  uint32_t software_sku;
  uint8_t app_mode_present;
  uint8_t nvm_busy;
  uint8_t padding[2];
  uint32_t release_version;
  uint16_t part_number[2];

  uint8_t reserved[80];
};

void eth_command_udp_handler(void *arg, struct udp_pcb *pcb, struct pbuf *p,
                             const ip_addr_t *addr, u16_t port);
