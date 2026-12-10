# ZCU208 LEDs 0-5 driven by the 6-bit heartbeat / reset-status vector (bank 64, LVCMOS12)
set_property PACKAGE_PIN AR19 [get_ports {rgbleds_6bits[0]}]
set_property PACKAGE_PIN AT17 [get_ports {rgbleds_6bits[1]}]
set_property PACKAGE_PIN AR17 [get_ports {rgbleds_6bits[2]}]
set_property PACKAGE_PIN AU19 [get_ports {rgbleds_6bits[3]}]
set_property PACKAGE_PIN AU20 [get_ports {rgbleds_6bits[4]}]
set_property PACKAGE_PIN AW21 [get_ports {rgbleds_6bits[5]}]
set_property IOSTANDARD LVCMOS12 [get_ports {rgbleds_6bits[?]}]

set_false_path -to [get_ports {rgbleds_6bits[?]}]
