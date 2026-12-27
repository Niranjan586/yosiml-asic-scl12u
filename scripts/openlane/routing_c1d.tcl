set pdk_root $::env(PDK_ROOT)
set pdk $::env(PDK)
set design_dir $::env(DESIGN_DIR)
set design_name $::env(DESIGN_NAME)

read_liberty "$pdk_root/$pdk/libs.ref/digital_c1d/lib/c1d_core_typ.lib"
read_lef "$pdk_root/$pdk/libs.ref/digital_c1d/lef/tech_c1d.lef"
read_lef "$design_dir/3_src/core_c1d_fixed.lef"
read_lef "$pdk_root/$pdk/libs.ref/digital_c1d/lef/io_c1d.lef"
read_lef "$pdk_root/$pdk/libs.ref/digital_c1d/lef/corner_c1d.lef"

read_def "$design_dir/runs/RUN/results/cts/${design_name}_plcts.def"

set_thread_count 4

set_global_routing_layer_adjustment metal1 0
set_global_routing_layer_adjustment metal2 0
set_routing_layers -signal metal1-metal2 -clock metal1-metal2

global_route -allow_congestion -verbose

file mkdir "$design_dir/runs/RUN/results/routing"
detailed_route \
    -droute_end_iter 40 \
    -output_drc "$design_dir/runs/RUN/results/routing/drc.rpt" \
    -verbose 1

filler_placement -prefix FILLER [list "FILLER1" "FILLER2" "FILLER3" "FILLER4" "FILLER5"]

write_def "$design_dir/runs/RUN/results/routing/${design_name}_rt.def"
write_verilog -include_pwr_gnd "$design_dir/runs/RUN/results/routing/${design_name}_rt_pwr.v"
write_verilog -remove_cells {FILLER1 FILLER2 FILLER3 FILLER4 FILLER5} "$design_dir/runs/RUN/results/routing/${design_name}_rt_sim.v"
puts "Routing completed."
