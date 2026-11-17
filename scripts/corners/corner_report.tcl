# one lib corner per openroad run; called by corners.sh
foreach v {ORFS_FLOW LABEL CORNER LIB ODB SDC OUT PARA} {
  if {![info exists ::env($v)]} { error "env $v not set, use scripts/corners.sh" }
}
set platform $::env(ORFS_FLOW)/platforms/sky130hd

# some builds return seconds, some ns: normalise to ns
proc _num {v} { if {$v != 0 && abs($v) < 1e-6} { set v [expr {$v*1e9}] }; return [format %.3f $v] }
proc val {script} { if {[catch {uplevel #0 $script} v]} { return NA }; return $v }

read_db      $::env(ODB)
read_liberty $::env(LIB)
read_sdc     $::env(SDC)
source $platform/setRC.tcl

set rcx [glob -nocomplain $platform/rcx*.rules]
set tag $::env(LABEL)_$::env(CORNER)
set rdir [file dirname $::env(OUT)]
if {$::env(PARA) eq "rcx" && [llength $rcx]} {      ;# use for routed databases
  extract_parasitics -ext_model_file [lindex $rcx 0]
  write_spef $rdir/$tag.spef
  read_spef  $rdir/$tag.spef
} else {
  estimate_parasitics -placement
}

report_checks -path_delay max -group_path_count 1 -digits 3
report_checks -path_delay min -group_path_count 1 -digits 3
report_worst_slack -max
report_worst_slack -min
report_power

set row [list $::env(LABEL) $::env(CORNER) \
  [val {_num [sta::worst_slack -max]}] [val {_num [sta::total_negative_slack -max]}] \
  [val {_num [sta::worst_slack -min]}] [val {_num [sta::total_negative_slack -min]}] \
  [val {sta::max_slew_violation_count}] [val {sta::max_capacitance_violation_count}]]

set fh [open $::env(OUT) a]; puts $fh [join $row ,]; close $fh