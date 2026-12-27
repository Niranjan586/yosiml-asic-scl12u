# YosiML timing constraints (10 MHz)
create_clock -name core_clk -period 100.0 [get_ports clk]
set_clock_uncertainty 1.0 [get_clocks core_clk]

# UART RX is asynchronous (passes through 2-FF synchronizer)
set_false_path -from [get_ports uart_rx]

# Asynchronous active-low reset
set_false_path -from [get_ports rst_n]

# Output delay & load constraints for signoff
set_output_delay 5.0 -clock core_clk [all_outputs]
set_load 0.05 [all_outputs]
