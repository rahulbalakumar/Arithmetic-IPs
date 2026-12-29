# calc.sdc : timing constraints for the DE0-Nano calculator (calc_top)

# 50 MHz on-board oscillator: every register-to-register path must fit in 20 ns
create_clock -name clk50 -period 20.000 [get_ports CLOCK_50]
derive_clock_uncertainty

# The buttons and switches change at random times and are synchronised inside the
# design (reset_sync, btn_pulse, sync2), and the LEDs are watched by a human, so none
# of these pins need timing analysis.
set_false_path -from [get_ports {KEY[*] SW[*]}]
set_false_path -to   [get_ports {LED[*]}]
