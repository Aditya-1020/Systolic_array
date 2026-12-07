# array_top timing constraints
set PERIOD $::env(CLOCK_PERIOD_PS)
set DRIVE_CELL BUFx4_ASAP7_75t_R

create_clock -name clk -period $PERIOD [get_ports i_clk]

# setup: 5% of period for jitter
set_clock_uncertainty -setup [expr {0.05 * $PERIOD}] [get_clocks clk]

# hold compares launch and capture on the same edge, jitter cancels
set_clock_uncertainty -hold 20 [get_clocks clk]

foreach pin [all_registers -clock clk -clock_pins -edge_triggered] {
  if {[string match DFF* [get_property [get_cells -of_objects $pin] ref_name]]} {
    set REF $pin
    break
  }
}
set EXT_MAX [expr {0.40 * $PERIOD}]
set EXT_MIN [expr {0.10 * $PERIOD}]

set_input_delay -clock clk -reference_pin $REF -max $EXT_MAX [all_inputs -no_clocks]
set_input_delay -clock clk -reference_pin $REF -min $EXT_MIN [all_inputs -no_clocks]
set_output_delay -clock clk -reference_pin $REF -max $EXT_MAX [all_outputs]
set_output_delay -clock clk -reference_pin $REF -min 0 [all_outputs]

## async reset
set_false_path -from [get_ports i_rstn]

set_driving_cell -lib_cell $DRIVE_CELL -pin Y [all_inputs -no_clocks]
set_load 30 [all_outputs]
