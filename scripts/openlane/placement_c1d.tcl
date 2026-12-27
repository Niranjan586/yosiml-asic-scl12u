set pdk_root $::env(PDK_ROOT)
set pdk $::env(PDK)
set design_dir $::env(DESIGN_DIR)
set design_name $::env(DESIGN_NAME)

read_liberty "$pdk_root/$pdk/libs.ref/digital_c1d/lib/c1d_core_typ.lib"
read_lef "$pdk_root/$pdk/libs.ref/digital_c1d/lef/tech_c1d.lef"
read_lef "$design_dir/3_src/core_c1d_fixed.lef"
read_lef "$pdk_root/$pdk/libs.ref/digital_c1d/lef/io_c1d.lef"
read_lef "$pdk_root/$pdk/libs.ref/digital_c1d/lef/corner_c1d.lef"

read_def "$design_dir/runs/RUN/results/floorplan/${design_name}_pdn.def"

set_thread_count 4
global_placement -density $::env(PL_TARGET_DENSITY) -routability_driven
detailed_placement
source "$design_dir/3_src/snap_4200.tcl"
snap_cells_4200 4200
check_placement -verbose

file mkdir "$design_dir/runs/RUN/results/placement"
write_def "$design_dir/runs/RUN/results/placement/${design_name}_pl.def"
write_db  "$design_dir/runs/RUN/results/placement/${design_name}_plcts.odb"
puts "Placement saved."
