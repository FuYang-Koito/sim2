

proc generate {drv_handle} {
	xdefine_include_file $drv_handle "xparameters.h" "embedded_data_regsiters" "NUM_INSTANCES" "DEVICE_ID"  "C_s_axil_BASEADDR" "C_s_axil_HIGHADDR"
}
