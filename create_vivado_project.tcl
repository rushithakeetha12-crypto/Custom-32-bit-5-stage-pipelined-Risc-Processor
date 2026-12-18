# Creates the Vivado project for the Nexys A7-100T (xc7a100tcsg324-1).
# Usage (Vivado Tcl console or batch):   cd <this folder> ; source create_vivado_project.tcl
#   or:  vivado -mode batch -source create_vivado_project.tcl
set origin_dir [file normalize [file dirname [info script]]]
set proj_dir   [file join $origin_dir vivado_proj]
create_project simplerisc_pipeline $proj_dir -part xc7a100tcsg324-1 -force
set_property target_language Verilog [current_project]
set_property simulator_language Verilog [current_project]

# ---- design sources (the CPU + board top).  Nothing from single_cycle/ is needed.
add_files -norecurse [glob [file join $origin_dir rtl *.v]]
add_files -norecurse [file join $origin_dir board Nexys_A7_Top.v]
add_files -fileset constrs_1 -norecurse [file join $origin_dir board nexys_a7_100t.xdc]
set_property top Nexys_A7_Top [current_fileset]

# ---- simulation set 1: self-contained CPU regression (71 tests, prints "[TB] ALL 71 TESTS PASSED")
add_files -fileset sim_1 -norecurse [file join $origin_dir tb vivado tb_vivado_all.v]
set_property top tb_vivado_all [get_filesets sim_1]
set_property -name {xsim.simulate.runtime} -value {all} -objects [get_filesets sim_1]

# ---- simulation set 2: board wrapper test (7-segment display decoding, run / pause / step / reset)
create_fileset -simset sim_board
add_files -fileset sim_board -norecurse [file join $origin_dir board tb_board.v]
set_property top tb_board [get_filesets sim_board]
set_property -name {xsim.simulate.runtime} -value {all} -objects [get_filesets sim_board]

update_compile_order -fileset sources_1
puts "Project created in $proj_dir"
puts "  Run Simulation (sim_1)      -> CPU regression, look for: \[TB\] ALL 71 TESTS PASSED"
puts "  Settings > Simulation > sim_board -> board test, look for: \[TB\] PASS tb_board"
puts "  Run Synthesis / Implementation / Generate Bitstream for Nexys_A7_Top"
