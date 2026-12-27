set pdk_root $::env(PDK_ROOT)
set pdk $::env(PDK)
set design_dir $::env(DESIGN_DIR)
set design_name $::env(DESIGN_NAME)

read_liberty "$pdk_root/$pdk/libs.ref/digital_c1d/lib/c1d_core_typ.lib"
read_lef "$pdk_root/$pdk/libs.ref/digital_c1d/lef/tech_c1d.lef"
read_lef "$design_dir/3_src/core_c1d_fixed.lef"
read_lef "$pdk_root/$pdk/libs.ref/digital_c1d/lef/io_c1d.lef"
read_lef "$pdk_root/$pdk/libs.ref/digital_c1d/lef/corner_c1d.lef"

read_db "$design_dir/runs/RUN/results/placement/${design_name}_plcts.odb"

set_cmd_units -time ns -capacitance pF -resistance kOhm -voltage V -current mA
create_clock -name core_clk -period $::env(CLOCK_PERIOD) [get_ports clk]
set_propagated_clock [all_clocks]

clock_tree_synthesis -root_buf INVR02 -buf_list "INVR01 INVR02 INVR03 INVR04" -sink_clustering_enable
repair_clock_nets
detailed_placement
source "$design_dir/3_src/snap_4200.tcl"
snap_cells_4200 4200
place_fillers_1um
check_placement -verbose

file mkdir "$design_dir/runs/RUN/results/cts"
write_db  "$design_dir/runs/RUN/results/cts/${design_name}_plcts.odb"
write_def "$design_dir/runs/RUN/results/cts/${design_name}_plcts.def"
puts "CTS and filler placement saved."
