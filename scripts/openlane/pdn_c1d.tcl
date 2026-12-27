set pdk_root $::env(PDK_ROOT)
set pdk $::env(PDK)
set design_dir $::env(DESIGN_DIR)
set design_name $::env(DESIGN_NAME)

read_liberty "$pdk_root/$pdk/libs.ref/digital_c1d/lib/c1d_core_typ.lib"
read_lef "$pdk_root/$pdk/libs.ref/digital_c1d/lef/tech_c1d.lef"
read_lef "$design_dir/3_src/core_c1d_fixed.lef"
read_lef "$pdk_root/$pdk/libs.ref/digital_c1d/lef/io_c1d.lef"
read_lef "$pdk_root/$pdk/libs.ref/digital_c1d/lef/corner_c1d.lef"

read_def "$design_dir/runs/RUN/results/floorplan/${design_name}.def"

add_global_connection -net VDD -pin_pattern VDD -power
add_global_connection -net VSS -pin_pattern VSS -ground
global_connect

set_voltage_domain -name CORE -power VDD -ground VSS
define_pdn_grid -name "Core_1" -voltage_domain CORE -pins "metal2"
set_pdnsim_net_voltage -net VDD -voltage 5.0
set_pdnsim_net_voltage -net VSS -voltage 0.0

add_pdn_stripe -grid "Core_1" -layer metal1 -width 9.0 -followpins -extend_to_core_ring
add_pdn_connect -grid "Core_1" -layers {"metal1" "metal2"}

add_pdn_ring -grid "Core_1" \
    -layer {"metal1" "metal2"} \
    -widths "16 16" \
    -spacings "4 4" \
    -core_offsets "8 8"

pdngen

make_tracks metal1 -x_offset 0.0 -x_pitch 4.0 -y_offset 0.0 -y_pitch 4.0
make_tracks metal2 -x_offset 2.1 -x_pitch 4.2 -y_offset 0.0 -y_pitch 4.2

# Align core IO pins on exact M1/M2 routing tracks opposite their frame5mmx5mm pad terminals
place_pin -pin_name clk           -layer metal1 -location {4.0 916.0}       -pin_size {2.4 2.4}
place_pin -pin_name rst_n         -layer metal1 -location {4.0 1968.0}      -pin_size {2.4 2.4}
place_pin -pin_name uart_rx       -layer metal1 -location {4.0 2668.0}      -pin_size {2.4 2.4}
place_pin -pin_name uart_tx       -layer metal1 -location {4384.0 2328.0}   -pin_size {2.4 2.4}
place_pin -pin_name {result_code[2]} -layer metal2 -location {930.3 1.25}   -pin_size {2.5 2.5}
place_pin -pin_name {result_code[1]} -layer metal2 -location {1980.3 1.25}  -pin_size {2.5 2.5}
place_pin -pin_name result_valid  -layer metal2 -location {2677.5 1.25}   -pin_size {2.5 2.5}
place_pin -pin_name {result_code[0]} -layer metal2 -location {3727.5 1.25}  -pin_size {2.5 2.5}
place_pin -pin_name packet_error  -layer metal2 -location {1980.3 4388.95} -pin_size {2.5 2.5}
place_pin -pin_name framing_error -layer metal2 -location {2677.5 4388.95} -pin_size {2.5 2.5}

write_def "$design_dir/runs/RUN/results/floorplan/${design_name}_pdn.def"
puts "PDN saved."
