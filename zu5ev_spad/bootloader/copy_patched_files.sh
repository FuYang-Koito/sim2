set -e
cp -T patched_files/xemacps_control.c spad-platform/psu_cortexa53_0/standalone_domain/bsp/psu_cortexa53_0/libsrc/emacps_v3_16/src/xemacps_control.c
cp -T patched_files/xemacpsif_physpeed.c spad-platform/psu_cortexa53_0/standalone_domain/bsp/psu_cortexa53_0/libsrc/lwip211_v1_7/src/contrib/ports/xilinx/netif/xemacpsif_physpeed.c
