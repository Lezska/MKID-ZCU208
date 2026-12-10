# BD to source (relative to ${origin_dir}) and project name
set bd_to_src "zcu208/gen3_top_zcu208.tcl"
set _xil_proj_name_ "gen3_top_zcu208_prj"

# Set project origin
set origin_dir "."

# Set IP Repo
set ip_repo "./blocks"

# Create project
 create_project ${_xil_proj_name_} ./${_xil_proj_name_} -part xczu48dr-fsvg1517-2-e

# Set project properties
set obj [current_project]
set_property -name "board_part" -value "xilinx.com:zcu208:part0:2.0" -objects $obj

# Set IP repository paths
set obj [get_filesets sources_1]
set_property "ip_repo_paths" "[file normalize "${ip_repo}"]" $obj

# Rebuild user ip_repo's index before adding any source files
update_ip_catalog -rebuild

# Set 'sources_1' fileset object
set obj [get_filesets sources_1]
 set files [list \
  [file normalize "${origin_dir}/rtl/lfsr_div.v"] \
  [file normalize "${ip_repo}/wb2axip/rtl/sfifo.v"] \
  [file normalize "${ip_repo}/wb2axip/rtl/axis2mm.v"] \
  [file normalize "${ip_repo}/wb2axip/rtl/skidbuffer.v"] \
  [file normalize "${ip_repo}/pps-synchronizer/src/verilog/pps_synch.v"] \
]
add_files -norecurse -fileset $obj $files

# Build block design
source ${origin_dir}/${bd_to_src}

update_compile_order -fileset sources_1

# Add Constraints: ZCU208-specific files plus the board-independent ones
set constrs [list \
 ${origin_dir}/zcu208/mts.xdc \
 ${origin_dir}/zcu208/led.xdc \
 ${origin_dir}/constraints/false_paths.xdc \
 ${origin_dir}/constraints/placement.xdc \
 ${origin_dir}/constraints/synthesis.xdc \
 ${origin_dir}/constraints/clock_net.xdc \
 ${origin_dir}/constraints/debug_hub.xdc \
 ${origin_dir}/constraints/bitstream.xdc \
]
add_files -fileset constrs_1 $constrs

# Generate HDL Wrapper
make_wrapper -files [get_files ${origin_dir}/${_xil_proj_name_}/${_xil_proj_name_}.srcs/sources_1/bd/${design_name}/${design_name}.bd] -top
add_files -norecurse ${origin_dir}/${_xil_proj_name_}/${_xil_proj_name_}.srcs/sources_1/bd/${design_name}/hdl/${design_name}_wrapper.v

set_property top ${design_name}_wrapper [current_fileset]
update_compile_order -fileset sources_1

# Change Synth and Imp Settings for phys-opt (helps axigmem in capture)
set_property strategy Flow_PerfOptimized_high [get_runs synth_1]
set_property STEPS.SYNTH_DESIGN.ARGS.RETIMING true [get_runs synth_1]
set_property strategy Performance_ExtraTimingOpt [get_runs impl_1]
# Directives that closed timing on ZCU208 (the strategy alone left placement at WNS -0.600)
set_property STEPS.OPT_DESIGN.ARGS.DIRECTIVE Explore [get_runs impl_1]
set_property STEPS.PLACE_DESIGN.ARGS.DIRECTIVE ExtraTimingOpt [get_runs impl_1]
set_property STEPS.PHYS_OPT_DESIGN.ARGS.DIRECTIVE AggressiveExplore [get_runs impl_1]
set_property STEPS.POST_ROUTE_PHYS_OPT_DESIGN.IS_ENABLED true [get_runs impl_1]
set_property STEPS.POST_ROUTE_PHYS_OPT_DESIGN.ARGS.DIRECTIVE AggressiveExplore [get_runs impl_1]

# Let write_bitstream proceed although pps_trig / pps_comp have no pin assignment yet
set_property STEPS.WRITE_BITSTREAM.TCL.PRE [file normalize "${origin_dir}/zcu208/board_drc.tcl"] [get_runs impl_1]

# The multi-threaded router crashed on this design; route single-threaded
set_property STEPS.ROUTE_DESIGN.TCL.PRE [file normalize "${origin_dir}/zcu208/route_single_thread.tcl"] [get_runs impl_1]

#Uncomment below to run through bitstream generation
#update_compile_order -fileset sources_1
#launch_runs impl_1 -to_step write_bitstream -jobs 4
#wait_on_run impl_1
