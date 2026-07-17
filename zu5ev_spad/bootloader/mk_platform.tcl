# This script recreates Vitis platform from a .xsa file
# Check out README.md of this repo to see how to use it

# Set current dir and workspace dir relative to the script's dir
cd [file dirname [file normalize $argv0]]
setws [pwd]

# Path to the Vivado export file
set hw_path "../build/top_wrapper.xsa"

# Remove the platform to avoid existing platform error
catch {platform remove {spad-platform}}

# Recreate the platform from the .xsa file.  I tried making the FSBL run on R.
# Then it seemed like A would not start from DDR memory.  So the FSBL runs on A
# and the option for enabling TCM EEC is used.
platform create \
    -name "spad-platform" \
    -hw $hw_path \
    -proc "psu_cortexa53_0" \
    -os "standalone" \
    -arch "64-bit" \
    -fsbl-target "psu_cortexa53_0" \

platform active {spad-platform}

# Otherwise R may not work right when debugging.
# platform config -extra-compiler-flags fsbl \
#     [concat [platform config -extra-compiler-flags fsbl] \
#          -DFSBL_A53_TCM_ECC_EXCLUDE_VAL=0U]

domain active zynqmp_fsbl

bsp config stdout "none"
bsp config stdin "none"

bsp regenerate

domain active standalone_domain

# Configure LWIP library
bsp setlib -name lwip211
bsp config igmp_options "true"
bsp config mem_size "16777216"
bsp config memp_n_pbuf "128"
bsp config memp_n_tcp_seg "512"
bsp config n_rx_descriptors "128"
bsp config n_tx_coalesce "4"
bsp config n_tx_descriptors "2048"
bsp config no_sys_no_timers "false"
bsp config pbuf_pool_size "2048"

bsp config -append extra_compiler_flags \
    -DLWIP_ALLOW_MEM_FREE_FROM_OTHER_CONTEXT=1

# Configure stdio
set io_device [expr {[info exists argv(-debug)] ? "psu_coresight_0" : "none"}]
bsp config stdin $io_device
bsp config stdout $io_device

# Triggers BSP code generation after config change
bsp regenerate

# Save the config in the platform.spr file and generate BSP code
platform write

exec bash copy_patched_files.sh
