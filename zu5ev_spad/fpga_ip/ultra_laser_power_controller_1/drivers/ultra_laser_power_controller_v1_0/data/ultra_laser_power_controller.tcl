

proc generate {drv_handle} {
	xdefine_include_file $drv_handle "xparameters.h" "ultra_laser_power_controller" "NUM_INSTANCES" "DEVICE_ID"  "C_s_axi_BASEADDR" "C_s_axi_HIGHADDR"
}
