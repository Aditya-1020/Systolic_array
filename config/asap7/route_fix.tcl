# patch drc the router can't see (m4, v1)
set here [file dirname [file normalize [info script]]]
set def [file join $::env(OBJECTS_DIR) route_fix.def]
set lefs [concat $::env(TECH_LEF) $::env(SC_LEF) [env_value ADDITIONAL_LEFS]]

# add a rect to a routed net
proc wire_patch {layer name x0 y0 x1 y1} {
  set block [ord::get_db_block]
  set net [$block findNet $name]
  if {$net eq "NULL"} { set net [$block findNet [string map {\\ {}} $name]] }
  if {$net eq "NULL" || [$net getWire] eq "NULL"} { error "route_fix: no routed net $name" }
  set y [expr {($y0 + $y1) / 2}]
  set encoder [odb::new_dbWireEncoder]
  odb::dbWireEncoder_append $encoder [$net getWire]
  odb::dbWireEncoder_newPath $encoder [[ord::get_db_tech] findLayer $layer] ROUTED
  odb::dbWireEncoder_addPoint $encoder $x0 $y
  odb::dbWireEncoder_addRect $encoder 0 [expr {$y0 - $y}] [expr {$x1 - $x0}] [expr {$y1 - $y}]
  odb::dbWireEncoder_end $encoder
  odb::delete_dbWireEncoder $encoder
}

# one def for both fixers
write_def $def
foreach fix {m4_fix v1_fix} {
  set patches [file join $::env(OBJECTS_DIR) $fix.tcl]
  puts [exec python3 $here/$fix.py $def {*}$lefs --tcl $patches 2>@1]
  source $patches
}
file delete $def
