set pdk_root $::env(PDK_ROOT)
set pdk $::env(PDK)
set design_dir $::env(DESIGN_DIR)
set design_name $::env(DESIGN_NAME)

read_lef "$pdk_root/$pdk/libs.ref/digital_c1d/lef/tech_c1d.lef"
read_lef "$design_dir/3_src/core_c1d_fixed.lef"
read_lef "$pdk_root/$pdk/libs.ref/digital_c1d/lef/io_c1d.lef"
read_lef "$pdk_root/$pdk/libs.ref/digital_c1d/lef/corner_c1d.lef"

read_def "$design_dir/runs/RUN/results/routing/${design_name}_rt.def"

define_process_corner -ext_model_index 0 "$pdk_root/$pdk/libs.tech/openrcx/scl_c1d.rcx.lib"
extract_parasitics -ext_model_file "$pdk_root/$pdk/libs.tech/openrcx/scl_c1d.rcx.lib"

file mkdir "$design_dir/runs/RUN/results/spef"
write_spef "$design_dir/runs/RUN/results/spef/${design_name}_rt.spef"
puts "RCX SPEF saved."
