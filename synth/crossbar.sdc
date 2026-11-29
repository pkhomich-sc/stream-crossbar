# Clock constraints
create_clock -name clk -period 10.000 [get_ports {clk}]
derive_clock_uncertainty

# Input timing constraints
set_input_delay -clock [get_clocks {clk}] -max 2.000 [remove_from_collection [all_inputs] [get_ports {clk}]]
set_input_delay -clock [get_clocks {clk}] -min 0.000 [remove_from_collection [all_inputs] [get_ports {clk}]]

# Output timing constraints
set_output_delay -clock [get_clocks {clk}] -max 2.000 [all_outputs]
set_output_delay -clock [get_clocks {clk}] -min 0.000 [all_outputs]