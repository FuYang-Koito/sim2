# Definitional proc to organize widgets for parameters.
proc init_gui { IPINST } {
  ipgui::add_param $IPINST -name "Component_Name"
  #Adding Page
  ipgui::add_page $IPINST -name "Page 0"

  ipgui::add_param $IPINST -name "CHANNEL_COUNT"
  ipgui::add_param $IPINST -name "CAPTURE_CHANNEL_COUNT"
  ipgui::add_param $IPINST -name "USE_IO_FF"

}

proc update_PARAM_VALUE.CAPTURE_CHANNEL_COUNT { PARAM_VALUE.CAPTURE_CHANNEL_COUNT } {
	# Procedure called to update CAPTURE_CHANNEL_COUNT when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.CAPTURE_CHANNEL_COUNT { PARAM_VALUE.CAPTURE_CHANNEL_COUNT } {
	# Procedure called to validate CAPTURE_CHANNEL_COUNT
	return true
}

proc update_PARAM_VALUE.CHANNEL_COUNT { PARAM_VALUE.CHANNEL_COUNT } {
	# Procedure called to update CHANNEL_COUNT when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.CHANNEL_COUNT { PARAM_VALUE.CHANNEL_COUNT } {
	# Procedure called to validate CHANNEL_COUNT
	return true
}

proc update_PARAM_VALUE.USE_IO_FF { PARAM_VALUE.USE_IO_FF } {
	# Procedure called to update USE_IO_FF when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.USE_IO_FF { PARAM_VALUE.USE_IO_FF } {
	# Procedure called to validate USE_IO_FF
	return true
}


proc update_MODELPARAM_VALUE.CHANNEL_COUNT { MODELPARAM_VALUE.CHANNEL_COUNT PARAM_VALUE.CHANNEL_COUNT } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.CHANNEL_COUNT}] ${MODELPARAM_VALUE.CHANNEL_COUNT}
}

proc update_MODELPARAM_VALUE.CAPTURE_CHANNEL_COUNT { MODELPARAM_VALUE.CAPTURE_CHANNEL_COUNT PARAM_VALUE.CAPTURE_CHANNEL_COUNT } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.CAPTURE_CHANNEL_COUNT}] ${MODELPARAM_VALUE.CAPTURE_CHANNEL_COUNT}
}

proc update_MODELPARAM_VALUE.USE_IO_FF { MODELPARAM_VALUE.USE_IO_FF PARAM_VALUE.USE_IO_FF } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.USE_IO_FF}] ${MODELPARAM_VALUE.USE_IO_FF}
}

