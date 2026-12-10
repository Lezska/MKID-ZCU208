# Bitstream settings and DRC handling for the write_bitstream step.
# This file is the TCL.PRE hook of write_bitstream (set in create_top_level_prj_zcu208.tcl).
# The original constraints/bitstream.xdc used "get_designs impl_1", which is not supported inside an XDC.

# pps_trig and pps_comp have no pin assignment on ZCU208 yet
set_property SEVERITY {Warning} [get_drc_checks {NSTD-1}]
set_property SEVERITY {Warning} [get_drc_checks {UCIO-1}]

# Compress bitstream and enable temp shutdown (as in constraints/bitstream.xdc)
set_property BITSTREAM.GENERAL.COMPRESS TRUE [current_design]
set_property BITSTREAM.CONFIG.OVERTEMPSHUTDOWN ENABLE [current_design]
