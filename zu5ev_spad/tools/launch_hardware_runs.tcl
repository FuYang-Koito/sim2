# This script is for building the hardware.  It is to be sourced by Vivado.  The
# PWD should be a subdirectory inside the project root such as `build`.

proc get_nproc {} {
  global tcl_platform env

  if {$tcl_platform(platform) eq "windows"} {
    set cores $env(NUMBER_OF_PROCESSORS)
  } else {
    set cores [exec nproc]
  }

  return $cores
}

set origin_dir_loc ..
source ../create_project.tcl

set jobs [expr min([expr [get_nproc] / 2], 12)]

puts "> hardware design run using $jobs threads"

set_property STEPS.PHYS_OPT_DESIGN.IS_ENABLED true [get_runs impl_1]

launch_runs -to_step write_bitstream -jobs $jobs impl_1
wait_on_run impl_1

write_hw_platform -fixed -include_bit -force -file ./top_wrapper.xsa