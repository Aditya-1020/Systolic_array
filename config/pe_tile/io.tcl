# pin plan: a left -> right, psum top -> bottom, w bottom -> top. inputs on their edge, each output
# mirrors its input on the far edge so abutting tiles wire straight. position on the edge: 3_2

set block [ord::get_db_block]
set die [$block getDieArea]
set pins {left 0 right 0 top 0 bottom 0}

# a bus's bit suffixes, "" for a 1-bit bus
proc bits {bus} {
  set bits {}
  foreach bterm [[ord::get_db_block] getBTerms] {
    set name [$bterm getName]
    if {$name eq $bus} { lappend bits "" }
    if {[string match "$bus\\\[*" $name]} { lappend bits [string range $name [string length $bus] end] }
  }
  return $bits
}

foreach {in edge out far_edge} {
  i_a_left     left   o_a_right     right
  i_a_sel_left left   o_a_sel_right right
  i_psum_top   top    o_psum_bottom bottom
  i_w_bottom   bottom o_w_top       top
} {
  set ins {}
  set pairs {}
  foreach bit [bits $in] {
    lappend ins $in$bit
    lappend pairs $in$bit $out$bit
  }
  # inputs only, the placer drops it on the mirrored pin
  set_io_pin_constraint -region $edge:* -pin_names $ins
  set_io_pin_constraint -mirrored_pins $pairs
  dict incr pins $edge [llength $ins]
  dict incr pins $far_edge [llength $ins]
}

# clocks and w_sel go to every pe: middle third of the left edge
set height [expr {[$die dy] / double([$block getDbUnitsPerMicron])}]
set_io_pin_constraint -region [format left:%.2f-%.2f [expr {$height / 3}] [expr {2 * $height / 3}]] \
  -pin_names {i_clk_adv i_clk_w0 i_clk_w1 i_w_sel}
dict incr pins left 4

# fail here, not in 3_2, if an edge can't fit its pins PIN_SPACING_TRACKS apart
lassign $::env(PIN_LAYERS) hor_layer ver_layer
foreach {edge layer length} [list top $ver_layer [$die dx] bottom $ver_layer [$die dx] \
                                  left $hor_layer [$die dy] right $hor_layer [$die dy]] {
  set n [dict get $pins $edge]
  set tracks [expr {$length / [[[ord::get_db_tech] findLayer $layer] getPitch]}]
  puts [format "io.tcl: %-6s %3d pins, %.1f %s tracks each" $edge $n [expr {double($tracks) / $n}] $layer]
  if {$n * $::env(PIN_SPACING_TRACKS) > $tracks} {
    error "io.tcl: the $edge edge has $tracks $layer tracks for $n pins $::env(PIN_SPACING_TRACKS) apart.\
      Lower CORE_UTILIZATION or change CORE_ASPECT_RATIO (height / width)."
  }
}
