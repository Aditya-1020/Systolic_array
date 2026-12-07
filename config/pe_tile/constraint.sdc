set PERIOD $::env(CLOCK_PERIOD_PS)

create_clock -name clk_adv -period $PERIOD [get_ports i_clk_adv]
create_clock -name clk_w0 -period $PERIOD [get_ports i_clk_w0]
create_clock -name clk_w1 -period $PERIOD [get_ports i_clk_w1]

set_clock_uncertainty -setup [expr {0.05 * $PERIOD}] [all_clocks]
set_clock_uncertainty -hold 20 [all_clocks]
set U [expr {0.05 * $PERIOD}]

# boundary budgets: a tile-to-tile path is cut at the pins, x of the period on the sending side,
# the rest on the receiving side. real slack = sum of both halves, x only moves it between them
# to even out (sta_violators before/after):  x += (input slack - output slack) / (2 * period)
# cts 2026-12-06: psum -38.3 / +263.5 -> 0.28, a -31.3 / +64.8 -> 0.17
# a_sel sums to -19.6, no x closes it: EARLY_CLOCK_OUTPUTS instead, about even at 0.12
foreach {clocks in out x} {
  clk_adv          i_psum_top*   o_psum_bottom* 0.28
  clk_adv          i_a_left*     o_a_right*     0.17
  clk_adv          i_a_sel_left* o_a_sel_right* 0.12
  {clk_w0 clk_w1}  i_w_bottom*   o_w_top*       0.70
  {clk_w0 clk_w1}  i_w_sel       {}             0.30
} {
  foreach clk $clocks {
    set ref [lindex [all_registers -clock $clk -clock_pins] 0]
    set_input_delay -clock $clk -reference_pin $ref -max [expr {$x * $PERIOD}] -add_delay [get_ports $in]
    set_input_delay -clock $clk -reference_pin $ref -min 30 -add_delay [get_ports $in]
    if {$out eq ""} continue
    set_output_delay -clock $clk -reference_pin $ref -max [expr {(1.0 - $x) * $PERIOD - $U}] -add_delay [get_ports $out]
    set_output_delay -clock $clk -reference_pin $ref -min 0 -add_delay [get_ports $out]
  }
}

set_multicycle_path 2 -setup -from [get_clocks {clk_w0 clk_w1}] -to [get_clocks clk_adv]
set_multicycle_path 1 -hold  -from [get_clocks {clk_w0 clk_w1}] -to [get_clocks clk_adv]

# the pins see the next tile: inputs from its port buffer (BUFx2, ~25 ps slew), outputs into its
# input net (1.6 fF at cts, 2 here). no driving cell, the sender's budget already has that delay
set_input_transition 25 [all_inputs -no_clocks]
set_load 2 [all_outputs]
