set PERIOD $::env(CLOCK_PERIOD_PS)

# one clock, the tiles' clocks come off it through gates
create_clock -name clk -period $PERIOD [get_ports i_clk]
# 5% setup jitter, hold on the same edge
set U [expr {0.05 * $PERIOD}]
set_clock_uncertainty -setup $U [all_clocks]
set_clock_uncertainty -hold 20 [all_clocks]

# i/o: 40% of the period outside
foreach pin [all_registers -clock clk -clock_pins -edge_triggered] {
  if {[string match DFF* [get_property [get_cells -of_objects $pin] ref_name]]} { set ref $pin; break }
}
set_input_delay -clock clk -reference_pin $ref -max [expr {0.40 * $PERIOD}] [all_inputs -no_clocks]
set_input_delay -clock clk -reference_pin $ref -min [expr {0.10 * $PERIOD}] [all_inputs -no_clocks]
set_output_delay -clock clk -reference_pin $ref -max [expr {0.40 * $PERIOD}] [all_outputs]
set_output_delay -clock clk -reference_pin $ref -min 0 [all_outputs]
set_driving_cell -lib_cell BUFx4_ASAP7_75t_R -pin Y [all_inputs -no_clocks]
set_load 30 [all_outputs]

# async reset
set_false_path -from [get_ports i_rstn]

# w_sel settles 2 cycles before the tiles use it
set ld_bank [get_cells u_scheduler.ld_bank*]
set_multicycle_path 2 -setup -from $ld_bank
set_multicycle_path 1 -hold  -from $ld_bank
