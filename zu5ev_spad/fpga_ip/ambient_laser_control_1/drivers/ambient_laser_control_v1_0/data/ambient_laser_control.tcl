

proc generate {drv_handle} {
	xdefine_include_file $drv_handle "xparameters.h" "ambient_laser_control" "NUM_INSTANCES" "DEVICE_ID"  "C_s_axi_BASEADDR" "C_s_axi_HIGHADDR"
}
