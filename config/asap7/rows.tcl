# even rows: both core edges face cell bottoms (GATE.S.1)
rename ::initialize_floorplan ::pd_initialize_floorplan
proc ::initialize_floorplan {args} {
  puts "rows.tcl: initialize_floorplan -row_parity EVEN"
  ::pd_initialize_floorplan {*}$args -row_parity EVEN
}
