proc generate {drv_handle} {
    xdefine_include_file $drv_handle "xparameters.h" "pwm_generator" \
        "NUM_INSTANCES" "DEVICE_ID"  "C_axi_BASEADDR" "C_axi_HIGHADDR" \
        "CHANNEL_COUNT"

    # Adding clock frequency.
    # https://support.xilinx.com/s/article/64980?language=en_US
    set periph_name [get_property IP_NAME [get_cells  $drv_handle]]
    set found [string first $periph_name $drv_handle]
    if {$found != -1} {
        set ip_name [string toupper [string range $drv_handle $found \
                                         [string length $drv_handle]]]
    } else {
        set ip_name [string toupper $drv_handle]
    }
    set clk_pins \
        [get_pins -of_objects [get_cells $drv_handle] -filter TYPE==clk]
    set file_handle [::hsi::utils::open_include_file xparameters.h]
    for {set i 0} {$i < [llength $clk_pins]} {incr i} {
        set clk_freq [get_property CLK_FREQ [lindex $clk_pins $i]]
        set clk_name [string toupper [get_property NAME [lindex $clk_pins $i]]]
        puts $file_handle "\#define XPAR_${ip_name}_${clk_name} $clk_freq"
    }
    close $file_handle
}
