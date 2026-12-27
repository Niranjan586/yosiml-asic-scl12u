set pdk_root $::env(PDK_ROOT)
set pdk $::env(PDK)
set design_dir $::env(DESIGN_DIR)
set design_name $::env(DESIGN_NAME)
set top $::env(DESIGN_TOP_CELL_NAME)

read_lef "$pdk_root/$pdk/libs.ref/digital_c1d/lef/tech_c1d.lef"
read_lef "$design_dir/3_src/core_c1d_fixed.lef"
read_lef "$pdk_root/$pdk/libs.ref/digital_c1d/lef/io_c1d.lef"
read_lef "$pdk_root/$pdk/libs.ref/digital_c1d/lef/corner_c1d.lef"

read_liberty "$pdk_root/$pdk/libs.ref/digital_c1d/lib/c1d_core_typ.lib"
read_verilog "$design_dir/runs/RUN/results/routing/${design_name}_rt_sim.v"
link_design $top

read_spef "$design_dir/runs/RUN/results/spef/${design_name}_rt.spef"
read_sdc "$design_dir/3_src/yosiml.sdc"
set_propagated_clock [all_clocks]

file mkdir "$design_dir/runs/RUN/results/sta"
file mkdir "$design_dir/7_PPA_Reports"

report_checks -path_delay min_max -format full_clock_expanded > "$design_dir/runs/RUN/results/sta/timing_report.txt"
report_tns > "$design_dir/runs/RUN/results/sta/tns_report.txt"
report_wns > "$design_dir/runs/RUN/results/sta/wns_report.txt"
report_power > "$design_dir/runs/RUN/results/sta/power_report.txt"
report_design_area

file copy -force "$design_dir/runs/RUN/results/sta/timing_report.txt" "$design_dir/7_PPA_Reports/postlayout_timing_typ.txt"
file copy -force "$design_dir/runs/RUN/results/sta/power_report.txt"  "$design_dir/7_PPA_Reports/postlayout_power_typ.txt"

write_sdf "$design_dir/runs/RUN/results/sta/${design_name}_rt.sdf"
puts "Post-layout STA and SDF completed."
