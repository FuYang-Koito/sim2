
#include <stdio.h>
#include "xparameters.h"
#include "netif/xadapter.h"
#include "platform.h"
#include "platform_config.h"
#include "lwipopts.h"
#include "xil_printf.h"
#include "qspi_flash.h"
#include "system_config.h"
#include "sleep.h"
#include "lwip/priv/tcp_priv.h"
#include "lwip/init.h"
#include "lwip/inet.h"
#include "lwip/igmp.h"
#include "xil_cache.h"
#include "lwip/apps/tftp_server.h"
#include "tftp_ctx.h"
#include "ethernet_command.h"
#include "multiboot.h"
#include "appimg.h"

struct netif server_netif;
struct udp_pcb *cmd_connection = NULL;

static void print_ip(char *msg, ip_addr_t *ip)
{
  print(msg);
  xil_printf("%d.%d.%d.%d\r\n", ip4_addr1(ip), ip4_addr2(ip),
             ip4_addr3(ip), ip4_addr4(ip));
}

static void print_ip_settings(ip_addr_t *ip, ip_addr_t *mask, ip_addr_t *gw)
{
  print_ip("Board IP:       ", ip);
  print_ip("Netmask :       ", mask);
  print_ip("Gateway :       ", gw);
}

static void assign_default_ip(ip_addr_t *ip, ip_addr_t *mask, ip_addr_t *gw)
{
  ip->addr = sys_conf.src_ip.addr;
  mask->addr = sys_conf.net_mask.addr;
  gw->addr = sys_conf.gate_way.addr;
}

XStatus flash_init() {
  XStatus status;

  status = QspiFlashOpen(&flash_dev, XPAR_PSU_QSPI_0_DEVICE_ID);

  if (status != XST_SUCCESS) {
    xil_printf("Unable to open QSPI flash device\r\n");
  }

  return status;
}

XStatus peripherals_init() {
  XStatus status;

  status = flash_init();

  if (status != XST_SUCCESS)
    return status;

  status = read_system_config();

  if (status != XST_SUCCESS) {
    xil_printf("read_system_config() returns error %d\r\n", status);
  }

  status = read_boot_info();

  return status;
}

void jump_to_app() {
  if (appimg_boot_info.boot_auto != 0 ||
      appimg_boot_info.appimg_updated != 0) {
    // if (verify_appimg(&appimg_boot_info)) {
      Ssbl_BootNewApp();
    // }
  }
  /// @note this should be unreachable if `Ssbl_BootAuto()` is called
}

XStatus ethcmd_server_init(u16 port) {
  struct udp_pcb *pcb = udp_new();

  if (!pcb) {
    return XST_FAILURE;
  }

  if (udp_bind(pcb, IPADDR_ANY, port) != ERR_OK) {
    udp_remove(pcb);
    return XST_FAILURE;
  }

  ip_set_option(pcb, SOF_BROADCAST);
  cmd_connection = pcb;

  // allow any address to receive mcast to 224.168.32.32
#if LWIP_IPV4 && LWIP_IGMP
  ip_addr_t mc_addr = IPADDR4_INIT_BYTES(224, 168, 32, 32);
  igmp_joingroup(IP_ADDR_ANY, &mc_addr);
#endif

  udp_recv(pcb, eth_command_udp_handler, NULL);

  return 0;
}

void ethcmd_server_close() {
  if (cmd_connection != NULL)
    udp_remove(cmd_connection);
}

int main(void) {
  XStatus status;
  struct netif *netif;

  netif = &server_netif;

  init_platform();

  status = peripherals_init();

  if (status != XST_SUCCESS)
    return -1;

  /// Jump to app if autoboot is enabled and a valid image is in flash
  jump_to_app();

  xil_printf("----- Cepton Second Stage Bootloader v1.0 -----\r\n");

  /* initialize lwIP */
  lwip_init();

  /* Add network interface to the netif_list, and set it as default */
  if (!xemac_add(netif, NULL, NULL, NULL, sys_conf.src_mac,
                 XPAR_XEMACPS_0_BASEADDR)) {
    xil_printf("Error adding N/W interface\r\n");
    return -2;
  }

  netif_set_default(netif);

  /* now enable interrupts */
  platform_enable_interrupts();

  /* specify that the network if is up */
  netif_set_up(netif);

#if (LWIP_DHCP==1)
  /* Create a new DHCP client for this interface.
   * Note: you must call dhcp_fine_tmr() and dhcp_coarse_tmr() at
   * the predefined regular intervals after starting the client.
   */
  dhcp_start(netif);
  dhcp_timoutcntr = 24;
  while (((netif->ip_addr.addr) == 0) && (dhcp_timoutcntr > 0))
    xemacif_input(netif);

  if (dhcp_timoutcntr <= 0) {
    if ((netif->ip_addr.addr) == 0) {
      xil_printf("ERROR: DHCP request timed out\r\n");
      assign_default_ip(&(netif->ip_addr),
                        &(netif->netmask), &(netif->gw));
    }
  }

  /* print IP address, netmask and gateway */
#else
  assign_default_ip(&(netif->ip_addr), &(netif->netmask), &(netif->gw));
#endif

  print_ip_settings(&(netif->ip_addr), &(netif->netmask), &(netif->gw));

  /// @note To fix `NULL`, define file operations and allow it to write QSPI flash
  err_t e = tftp_init(&appimg_tftp_ctx);

  if (e != ERR_OK) {
    xil_printf("Unable to setup TFTP server\r\n");
    return -2;
  }

  status = ethcmd_server_init(8809);

  if (status != XST_SUCCESS) {
    xil_printf("Unable to open UDP connection for eth command\r\n");
    return -3;
  }

  while (1) {
    xemacif_input(netif);
  }

  tftp_cleanup();

  ethcmd_server_close();

  /* never reached */
  cleanup_platform();

  return 0;
}
