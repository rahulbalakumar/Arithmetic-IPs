# board.sdc : timing constraints for the DE0-Nano self-test (board_top)

# 50 MHz on-board oscillator
create_clock -name clk50 -period 20.000 [get_ports CLOCK_50]
derive_clock_uncertainty

# Push buttons and switches are asynchronous (synchronised in the RTL); LEDs are slow
set_false_path -from [get_ports {KEY[*] SW[*]}]
set_false_path -to   [get_ports {LED[*]}]

# Reference multipliers in mul_check / div_check: their inputs are held stable for at
# least 8 cycles before mc_ref_q* is captured (see test_ctrl), so allow 8 cycles.
set_multicycle_path -setup -end 8 -to [get_registers {*mc_ref_q*}]
set_multicycle_path -hold  -end 7 -to [get_registers {*mc_ref_q*}]
# ...but the capture enable comes from test_ctrl and must stay a normal 1-cycle path
set_multicycle_path -setup -end 1 -from [get_registers {*u_ctrl*}] -to [get_registers {*mc_ref_q*}]
set_multicycle_path -hold  -end 0 -from [get_registers {*u_ctrl*}] -to [get_registers {*mc_ref_q*}]
