# Constrain MTS Clock Pins
# CLK104 -> ZCU208 bank 87 (HD I/O: LVDS_25 input only, max 250 MHz)
set_property PACKAGE_PIN B8 [get_ports {PL_CLK_clk_p[0]}]
set_property PACKAGE_PIN B10 [get_ports {PL_SYSREF_clk_p[0]}]

set_property IOSTANDARD LVDS_25 [get_ports {PL_CLK_clk_p[0]}]
set_property IOSTANDARD LVDS_25 [get_ports {PL_CLK_clk_n[0]}]
set_property IOSTANDARD LVDS_25 [get_ports {PL_SYSREF_clk_p[0]}]
set_property IOSTANDARD LVDS_25 [get_ports {PL_SYSREF_clk_n[0]}]

# Constrain PL SYSREF and Refclks
create_clock -period 8.138 -name PL_CLK_clk [get_ports PL_CLK_clk_p]

set_input_delay -clock [get_clocks PL_CLK_clk] -min -add_delay 8.068 [get_ports PL_SYSREF_clk_p]
set_input_delay -clock [get_clocks PL_CLK_clk] -max -add_delay 8.123 [get_ports PL_SYSREF_clk_p]

set_max_delay -from [get_pins {gen3_top_i/Clocktree/SynchronizeSYSREF/inst/xsingle/syncstages_ff_reg[1]/C}] 1.0
set_max_delay -from [get_pins {gen3_top_i/Clocktree/SynchronizeSYSREF/inst/xsingle/src_ff_reg/C}] 1.0
set_max_delay -from [get_ports {pps_trig}] 1.0
set_max_delay -from [get_ports {pps_comp}] 1.0

set_property CLOCK_DEDICATED_ROUTE ANY_CMT_COLUMN [get_nets {gen3_top_i/Clocktree/BUFG_PL_CLK/BUFG_O[0]}]
