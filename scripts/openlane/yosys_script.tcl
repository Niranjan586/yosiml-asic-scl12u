set pdk_root $::env(PDK_ROOT)
set pdk $::env(PDK)
set lib_file "$pdk_root/$pdk/libs.ref/digital_c1d/lib/c1d_core_typ.lib"
set design_dir $::env(DESIGN_DIR)
set top $::env(DESIGN_TOP_CELL_NAME)
set design_name $::env(DESIGN_NAME)

yosys read_liberty -lib $lib_file
foreach vfile [lsort [glob "$design_dir/1_RTL/*.v"]] {
    yosys read_verilog $vfile
}
yosys hierarchy -check -top $top
yosys synth -top $top -flatten
yosys opt -purge
yosys dfflibmap -liberty $lib_file
yosys abc -liberty $lib_file
yosys setundef -zero
yosys splitnets
yosys opt_clean -purge
yosys check -assert
yosys stat -liberty $lib_file

file mkdir "$design_dir/4A_synthesis_netlist"
file mkdir "$design_dir/runs/RUN/results/synthesis"
yosys write_verilog -noattr -noexpr "$design_dir/4A_synthesis_netlist/${design_name}_sys.v"
yosys write_verilog -noattr -noexpr "$design_dir/runs/RUN/results/synthesis/${design_name}_sys.v"
