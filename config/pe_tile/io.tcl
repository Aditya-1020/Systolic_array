# pins mirrored on opposite edges so tiles abut

# edge: buses pe by pe, mirrors opposite
set plan {
  left {i_a_left i_a_sel_left}
  top  {i_psum_top o_w_top}
}
# unmirrored ports (clocks, w_sel) mid-edge
set loose left

source $::env(PD_DESIGN_TCL)

# signal ports only
proc signals {} {
  lmap bterm [[ord::get_db_block] getBTerms] {
    if {[$bterm getSigType] in {POWER GROUND}} continue
    set bterm
  }
}

# bus bits in index order
proc bits {bus} {
  set block [ord::get_db_block]
  set bits {}
  for {set i 0} {[$block findBTerm "$bus\[$i\]"] ne "NULL"} {incr i} { lappend bits "$bus\[$i\]" }
  return $bits
}

# slots {bit mirror}: bit j of n at (j + 1/2) / n of a pe
proc slots {buses tiles} {
  set slots {}
  for {set pe 0} {$pe < $tiles} {incr pe} {
    set mine {}
    foreach bus $buses {
      set far [string trimright [mirror $bus] *]
      set bits [bits $bus]
      set n [expr {[llength $bits] / $tiles}]
      set j 0
      foreach bit [lrange $bits [expr {$pe * $n}] [expr {($pe + 1) * $n - 1}]] {
        lappend mine [list [expr {($j + 0.5) / $n}] $bit [string map [list $bus $far] $bit]]
        incr j
      }
    }
    # stable sort keeps bus order
    foreach slot [lsort -real -index 0 $mine] { lappend slots [lrange $slot 1 end] }
  }
  return $slots
}

# unmirrored ports, one pin a slot
proc loose {} {
  lmap bterm [signals] {
    if {[mirror [$bterm getName]] ne ""} continue
    list [$bterm getName]
  }
}

# edge length for n pins g tracks apart
proc edge_for {origin step n g} { ord::dbu_to_microns [expr {2 * $origin + $n * $g * $step}] }

# n spots along an edge, widest track spacing that fits
proc spread {edge layer n} {
  set axis [dict get {left Y right Y top X bottom X} $edge]
  set grid [[ord::get_db_block] findTrackGrid [[ord::get_db_tech] findLayer $layer]]
  lassign [$grid getGridPattern$axis 0] origin t step
  set g [expr {($t - 1) / $n}]
  set min $::env(PIN_SPACING_TRACKS)
  puts [format "io.tcl: %-6s %3d pins every %2d %s tracks (%.3f um); %d tracks needs %.2f um" $edge $n $g \
    $layer [ord::dbu_to_microns [expr {$g * $step}]] [expr {$g + 1}] [edge_for $origin $step $n [expr {$g + 1}]]]
  if {$g < $min} {
    error [format "io.tcl: %d pins %d %s tracks apart (PIN_SPACING_TRACKS) need a %.2f um %s edge,\
      lengthen it in DIE_AREA and CORE_AREA" $n $min $layer [edge_for $origin $step $n $min] $edge]
  }
  set k0 [expr {($t - 1 - ($n - 1) * $g) / 2}]
  set at {}
  for {set i 0} {$i < $n} {incr i} {
    set k [expr {$k0 + $i * $g}]
    # y runs up
    if {$axis eq "Y"} { set k [expr {$t - 1 - $k}] }
    lappend at [ord::dbu_to_microns [expr {$origin + $k * $step}]]
  }
  return $at
}

# xy of a spot on an edge
proc on_edge {edge pos} {
  set die [[ord::get_db_block] getDieArea]
  set w [ord::dbu_to_microns [$die dx]]
  set h [ord::dbu_to_microns [$die dy]]
  dict get [list left "0 $pos" right "$w $pos" top "$pos $h" bottom "$pos 0"] $edge
}

# slots along an edge, mirror opposite
proc place {slots edge layer} {
  set far [opposite $edge]
  foreach slot $slots pos [spread $edge $layer [llength $slots]] {
    foreach pin $slot side [list $edge $far] {
      if {$pin eq ""} continue
      place_pin -pin_name $pin -layer $layer -location [on_edge $side $pos] -force_to_die_boundary
    }
  }
}

lassign $::env(PIN_LAYERS) hor_layer ver_layer
dict for {edge buses} $plan {
  set slots [slots $buses $::env(ARRAY_TILE)]
  if {$edge eq $loose} { set slots [linsert $slots [expr {[llength $slots] / 2}] {*}[loose]] }
  place $slots $edge [expr {$edge in {left right} ? $hor_layer : $ver_layer}]
}

# every port needs a slot
foreach bterm [signals] {
  if {[$bterm getFirstPinPlacementStatus] eq "NONE"} {
    error "io.tcl: [$bterm getName] has no slot, add its bus to the plan"
  }
}
