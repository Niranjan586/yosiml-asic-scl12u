run_yosys_script $::env(DESIGN_DIR)/3_src/yosys_script.tcl
run_openroad_script $::env(DESIGN_DIR)/3_src/floorplan_c1d.tcl
run_openroad_script $::env(DESIGN_DIR)/3_src/pdn_c1d.tcl
run_openroad_script $::env(DESIGN_DIR)/3_src/placement_c1d.tcl
run_openroad_script $::env(DESIGN_DIR)/3_src/cts_c1d.tcl
run_openroad_script $::env(DESIGN_DIR)/3_src/routing_c1d.tcl
run_openroad_script $::env(DESIGN_DIR)/3_src/rcx_c1d.tcl
run_openroad_script $::env(DESIGN_DIR)/3_src/run_sta.tcl
