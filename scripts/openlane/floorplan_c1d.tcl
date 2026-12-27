set pdk_root $::env(PDK_ROOT)
set pdk $::env(PDK)
set design_dir $::env(DESIGN_DIR)
set design_name $::env(DESIGN_NAME)
set top $::env(DESIGN_TOP_CELL_NAME)

read_liberty "$pdk_root/$pdk/libs.ref/digital_c1d/lib/c1d_core_typ.lib"
read_lef "$pdk_root/$pdk/libs.ref/digital_c1d/lef/tech_c1d.lef"
read_lef "$design_dir/3_src/core_c1d_fixed.lef"
read_lef "$pdk_root/$pdk/libs.ref/digital_c1d/lef/io_c1d.lef"
read_lef "$pdk_root/$pdk/libs.ref/digital_c1d/lef/corner_c1d.lef"

read_verilog "$design_dir/4A_synthesis_netlist/${design_name}_sys.v"
link_design $top
read_sdc "$design_dir/3_src/yosiml.sdc"

initialize_floorplan -site CORE -die_area "$::env(DIE_AREA)" -core_area "$::env(CORE_AREA)"

# Remove alternating rows so adjacent rows have 48.7um spacing (prevents C1D Pdiff/Ndiff/Poly row-boundary DRC violations)
set block [[ord::get_db_block] getRows]
set count 0
foreach row $block {
    if { [expr {$count % 2}] != 0 } {
        odb::dbRow_destroy $row
    }
    incr count
}
puts "Custom Row Modification: Removed alternating rows to prevent C1D row-boundary DRC overlaps."

file mkdir "$design_dir/runs/RUN/results/floorplan"
write_def "$design_dir/runs/RUN/results/floorplan/${design_name}.def"
puts "Floorplan saved."
