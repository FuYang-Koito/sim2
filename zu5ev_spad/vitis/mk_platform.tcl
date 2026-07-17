# This script recreates Vitis platform from a .xsa file
# Check out README.md of this repo to see how to use it

# Set current dir and workspace dir relative to the script's dir
cd [file dirname [file normalize $argv0]]
setws [pwd]

set build_config "debug"

if {$argc > 0 && [lindex $argv 0] == "release"} {
  set build_config "release"
}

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
#    [concat [platform config -extra-compiler-flags fsbl] \
#         -DFSBL_A53_TCM_ECC_EXCLUDE_VAL=0U]

domain active zynqmp_fsbl

bsp config stdout "none"
bsp config stdin "none"

bsp regenerate

# Create the domain for the real-time software.
domain create -name real_time -proc psu_cortexr5_0

# Create domain for cortexa53_1
domain create \
  -name "psu_cortexa53_1" \
  -proc "psu_cortexa53_1" \
  -os "standalone" \
  -arch "64-bit"

domain active psu_cortexa53_1

bsp config stdin "none"
bsp config stdout "none"

bsp config -append extra_compiler_flags \
    -DUSE_AMP=1

# Create domain for cortexa53_2
domain create \
  -name "psu_cortexa53_2" \
  -proc "psu_cortexa53_2" \
  -os "standalone" \
  -arch "64-bit"

domain active psu_cortexa53_2

bsp config stdin "none"
bsp config stdout "none"

bsp config -append extra_compiler_flags \
    -DUSE_AMP=1

domain active standalone_domain

# Configure stdio
bsp config stdin "none"

if { $build_config == "debug"  } {
  bsp config stdout "psu_coresight_0"
} else {
  bsp config stdout "none"
}

# Triggers BSP code generation after config change
bsp regenerate

# Save the config in the platform.spr file and generate BSP code
platform write

file copy -force -- patched_files/xemacps_control.c [glob spad-platform/psu_cortexa53_0/standalone_domain/bsp/psu_cortexa53_0/libsrc/emacps_v*/src/xemacps_control.c]
file copy -force -- patched_files/xemacps_bd.h spad-platform/export/spad-platform/sw/spad-platform/standalone_domain/bspinclude/include/xemacps_bd.h
file copy -force -- patched_files/xemacps_bd.h spad-platform/psu_cortexa53_0/standalone_domain/bsp/psu_cortexa53_0/include/xemacps_bd.h
file delete -- [glob spad-platform/psu_cortexa53_0/standalone_domain/bsp/psu_cortexa53_0/libsrc/emacps_v*/src/xemacps_bd.h]
