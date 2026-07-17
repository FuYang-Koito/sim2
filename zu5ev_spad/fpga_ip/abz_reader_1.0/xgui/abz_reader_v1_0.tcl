# Definitional proc to organize widgets for parameters.
proc init_gui { IPINST } {
  ipgui::add_param $IPINST -name "Component_Name"
  #Adding Page
  ipgui::add_page $IPINST -name "Page 0"

  ipgui::add_param $IPINST -name "MODULO_OUTPUT_ENABLED"

}

proc update_PARAM_VALUE.MODULO_OUTPUT_ENABLED { PARAM_VALUE.MODULO_OUTPUT_ENABLED } {
	# Procedure called to update MODULO_OUTPUT_ENABLED when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.MODULO_OUTPUT_ENABLED { PARAM_VALUE.MODULO_OUTPUT_ENABLED } {
	# Procedure called to validate MODULO_OUTPUT_ENABLED
	return true
}


proc update_MODELPARAM_VALUE.MODULO_OUTPUT_ENABLED { MODELPARAM_VALUE.MODULO_OUTPUT_ENABLED PARAM_VALUE.MODULO_OUTPUT_ENABLED } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.MODULO_OUTPUT_ENABLED}] ${MODELPARAM_VALUE.MODULO_OUTPUT_ENABLED}
}

