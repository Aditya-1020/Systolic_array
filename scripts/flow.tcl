# scripts/flow.tcl: OpenROAD flow, sky130hd, pe macro
#   interactive: openroad -gui scripts/flow.tcl   then: setup; init_design; run_flow
#   batch:       RUN_ALL=1 STOP_AFTER=route openroad -exit scripts/flow.tcl | tee build/logs/flow.log
#   sweeps:      DENSITY=0.65 FLOW_VARIANT=d065 RUN_ALL=1 openroad -exit scripts/flow.tcl

proc env_or {name default} {
  if {[info exists ::env($name)] && $::env($name) ne ""} { return $::env($name) }
  return $default
}
if {![info exists ::env(ORFS_FLOW)]} { error "export ORFS_FLOW=<.../OpenROAD-flow-scripts/flow>" }

# ---------- config (every knob overridable from the shell) ----------
set root [file dirname [file dirname [file normalize [info script]]]]
set ::cfg(design)   pe
set ::cfg(variant)  [env_or FLOW_VARIANT base]
set ::env(FLOW_VARIANT) $::cfg(variant)
set ::cfg(platform) $::env(ORFS_FLOW)/platforms/sky130hd
set ::cfg(result_dir) $root/build/results/sky130hd/pe/$::cfg(variant)
set ::cfg(report_dir) $root/build/reports/sky130hd/pe/$::cfg(variant)
# set ::cfg(netlist)  $::cfg(result_dir)/1_2_yosys.v
set ::cfg(netlist) $root/build/results/sky130hd/pe/[env_or SYNTH_VARIANT base]/1_2_yosys.v
set ::cfg(sdc)      $root/constraints/pe_macro/constraint.sdc
set ::cfg(io_tcl)   $root/constraints/pe_macro/io.tcl
set ::cfg(lib)      $::cfg(platform)/lib/sky130_fd_sc_hd__tt_025C_1v80.lib

set w [env_or FP_DIE_W 140]; set h [env_or FP_DIE_H 60]; set m [env_or FP_CORE_MARGIN 2]
set ::cfg(die)  [list 0 0 $w $h]
set ::cfg(core) [list $m $m [expr {$w-$m}] [expr {$h-$m}]]

set ::cfg(density)      [env_or DENSITY 0.75]
set ::cfg(buffer_ports) [env_or BUFFER_PORTS 1]     ;# A/B: ORFS default is on
set ::cfg(remove_bufs)  [env_or REMOVE_BUFFERS 1]   ;# ORFS removes synthesis buffers before placement
set ::cfg(do_pdn)       [env_or DO_PDN 0]
set ::cfg(setup_margin) [env_or SETUP_MARGIN 0]
set ::cfg(hold_margin)  [env_or HOLD_MARGIN 0]
set ::cfg(cts_cluster)  [env_or CTS_CLUSTER_SIZE ""]  ;# empty = tool default
set ::cfg(cts_diam)     [env_or CTS_CLUSTER_DIAM 50]
set ::cfg(pin_args)     {-min_distance 10 -min_distance_in_tracks}
set ::cfg(routed)       0

# read simple "NAME = a b c" variables out of the platform config.mk
proc platform_var {name} {
  set fh [open $::cfg(platform)/config.mk]; set txt [read $fh]; close $fh
  set re {NAME[ \t]*[+:?]?=[ \t]*([^\n]*)}
  regsub NAME $re $name re
  set vals {}
  foreach {all v} [regexp -all -inline $re $txt] {
    regsub {#.*$} $v {} v
    foreach t $v { if {![string match {*$*} $t]} { lappend vals $t } }
  }
  return $vals
}
set ::cfg(dont_use)  [platform_var DONT_USE_CELLS]
set ::cfg(fill_cells) [platform_var FILL_CELLS]
set ::cfg(io_h) [lindex [platform_var IO_PLACER_H] 0]; if {$::cfg(io_h) eq ""} { set ::cfg(io_h) met3 }
set ::cfg(io_v) [lindex [platform_var IO_PLACER_V] 0]; if {$::cfg(io_v) eq ""} { set ::cfg(io_v) met2 }
set ::cfg(rcx) [lindex [glob -nocomplain $::cfg(platform)/rcx*.rules] 0]

# ---------- env vars ORFS would export (sourced scripts read these) ----------
set ::env(DESIGN_NAME)     $::cfg(design)
set ::env(PLATFORM)        sky130hd
set ::env(PLATFORM_DIR)    $::cfg(platform)
set ::env(RESULTS_DIR)     $::cfg(result_dir)
set ::env(DIE_AREA)        [join $::cfg(die)  " "]
set ::env(CORE_AREA)       [join $::cfg(core) " "]
set ::env(PLACE_DENSITY)   $::cfg(density)
set ::env(PLACE_PINS_ARGS) [join $::cfg(pin_args) " "]
set ::env(IO_CONSTRAINTS)  $::cfg(io_tcl)
set ::env(SDC_FILE)        $::cfg(sdc)
set ::env(TAP_CELL_NAME)   sky130_fd_sc_hd__tapvpwrvgnd_1
if {$::cfg(rcx) ne ""} { set ::env(RCX_RULES) $::cfg(rcx) }

# ---------- preflight: missing files and env vars in every script we source ----------
proc check_env {file} {
  if {![file exists $file]} { puts "WARNING: missing $file"; return }
  set fh [open $file]; set txt [read $fh]; close $fh
  set vars {}
  foreach {m v} [regexp -all -inline {env\((\w+)\)} $txt] { lappend vars $v }
  foreach v [lsort -unique $vars] {
    if {![info exists ::env($v)]} { puts "WARNING: [file tail $file] uses env($v), not set" }
  }
}
foreach k {netlist sdc io_tcl lib} {
  if {![file exists $::cfg($k)]} { puts "WARNING: missing $k: $::cfg($k)" }
}
foreach f [list $::cfg(io_tcl) $::cfg(platform)/setRC.tcl $::cfg(platform)/make_tracks.tcl \
                $::cfg(platform)/tapcell.tcl $::cfg(platform)/pdn.tcl] { check_env $f }
if {[llength $::cfg(dont_use)] == 0} { puts "WARNING: DONT_USE_CELLS not found in config.mk" }

# ---------- reporting ----------
proc rpt_to {file script} {
  file mkdir [file dirname $file]
  if {[llength [info commands sta::redirect_file_begin]]} {
    sta::redirect_file_begin $file
    set rc [catch {uplevel 1 $script} msg]
    sta::redirect_file_end
    if {$rc} { return -code error $msg }
  } else {
    puts "WARNING: no redirect command, reports go to console only"
    uplevel 1 $script
  }
}
proc _num {v} { if {$v != 0 && abs($v) < 1e-6} { set v [expr {$v*1e9}] }; return [format %.3f $v] }
proc slack_wns {mm} { if {[catch {sta::worst_slack -$mm} v]} { return NA }; return [_num $v] }
proc slack_tns {mm} { if {[catch {sta::total_negative_slack -$mm} v]} { return NA }; return [_num $v] }

proc stage_report {tag} {
  set d $::cfg(report_dir)
  rpt_to $d/${tag}_timing.rpt {
    report_checks -path_delay max -group_path_count 2 -format full_clock_expanded -digits 3
    report_checks -path_delay min -group_path_count 2 -format full_clock_expanded -digits 3
    report_clock_skew
    report_worst_slack -max
    report_worst_slack -min
    report_check_types -max_slew -max_capacitance -max_fanout -violators
  }
  rpt_to $d/${tag}_area.rpt { report_design_area; report_cell_usage }
  if {$tag in {cts route fill final}} { rpt_to $d/${tag}_power.rpt { report_power } }

  set area NA; set util NA
  if {[file exists $d/${tag}_area.rpt]} {
    set fh [open $d/${tag}_area.rpt]; set t [read $fh]; close $fh
    regexp {Design area ([0-9.]+) u\^2 ([0-9.]+)% utilization} $t -> area util
  }
  set f $d/stages.csv
  set new [expr {![file exists $f]}]
  set fh [open $f a]
  if {$new} { puts $fh "stage,setup_wns,setup_tns,hold_wns,hold_tns,area_um2,util_pct" }
  puts $fh "$tag,[slack_wns max],[slack_tns max],[slack_wns min],[slack_tns min],$area,$util"
  close $fh
}

proc checkpoint {dir name} {
  file mkdir $dir
  write_db  $dir/$name.odb
  write_sdc $dir/$name.sdc
}

# ---------- stages ----------
proc setup {} {
  read_lef     $::cfg(platform)/lef/sky130_fd_sc_hd.tlef
  read_lef     $::cfg(platform)/lef/sky130_fd_sc_hd_merged.lef
  read_liberty $::cfg(lib)
  if {[llength $::cfg(dont_use)]} { set_dont_use $::cfg(dont_use) }
}

proc init_design {} {
  read_verilog $::cfg(netlist)
  link_design  $::cfg(design)
  read_sdc     $::cfg(sdc)
}

proc step_floorplan {} {
  initialize_floorplan -die_area $::cfg(die) -core_area $::cfg(core) -site unithd
  source $::cfg(platform)/make_tracks.tcl
  source $::cfg(platform)/setRC.tcl
  if {[file exists $::cfg(platform)/tapcell.tcl]} {
    source $::cfg(platform)/tapcell.tcl
  } else {
    tapcell -distance 14 -tapcell_master $::env(TAP_CELL_NAME)
  }
  if {$::cfg(do_pdn)} { source $::cfg(platform)/pdn.tcl; pdngen }
  checkpoint $::cfg(result_dir)/floorplan 2_floorplan
  stage_report floorplan
}

proc step_place {} {
  if {$::cfg(remove_bufs)} { remove_buffers }
  global_placement -skip_io -density $::cfg(density)
  source $::cfg(io_tcl)
  place_pins -hor_layers $::cfg(io_h) -ver_layers $::cfg(io_v) {*}$::cfg(pin_args)
  if {$::cfg(buffer_ports)} { buffer_ports }
  global_placement -density $::cfg(density) -timing_driven -routability_driven
  estimate_parasitics -placement
  repair_design
  detailed_placement
  optimize_mirroring
  check_placement -verbose
  checkpoint $::cfg(result_dir)/place 3_place
  stage_report place
}

proc step_cts {} {
  set args [list -root_buf sky130_fd_sc_hd__clkbuf_16 -buf_list sky130_fd_sc_hd__clkbuf_8]
  if {$::cfg(cts_cluster) ne ""} {
    lappend args -sink_clustering_enable -sink_clustering_size $::cfg(cts_cluster) \
                 -sink_clustering_max_diameter $::cfg(cts_diam)
  }
  clock_tree_synthesis {*}$args
  set_propagated_clock [all_clocks]
  estimate_parasitics -placement
  repair_timing -setup -hold -setup_margin $::cfg(setup_margin) -hold_margin $::cfg(hold_margin)
  detailed_placement
  check_placement -verbose
  checkpoint $::cfg(result_dir)/cts 4_cts
  stage_report cts
}

proc step_route {} {
  set d $::cfg(result_dir)/route
  file mkdir $d
  set_routing_layers -signal met1-met5 -clock met1-met5
  global_route -guide_file $d/route.guide -congestion_iterations 30 -verbose
  estimate_parasitics -global_routing
  # TODO: ORFS repairs again here. Port scripts/global_route.tcl lines ~90-125
  detailed_route -output_drc $d/drc.rpt -verbose 1
  set ::cfg(routed) 1
  check_antennas -report_file $::cfg(report_dir)/antennas.rpt
  checkpoint $d 5_route
  stage_report route
}

proc step_fill {} {
  if {[llength $::cfg(fill_cells)] == 0} { puts "WARNING: no FILL_CELLS, skipping fill"; return }
  filler_placement $::cfg(fill_cells)
  checkpoint $::cfg(result_dir)/fill 6_fill
}

# final numbers the same way ORFS gets them: RCX extraction on the routed db
proc step_final_timing {} {
  if {$::cfg(routed) && $::cfg(rcx) ne ""} {
    extract_parasitics -ext_model_file $::cfg(rcx)
    write_spef $::cfg(report_dir)/final.spef
    read_spef  $::cfg(report_dir)/final.spef
  } else {
    estimate_parasitics -placement
  }
  stage_report final
}

proc run_flow {{stop_after ""}} {
  foreach s {floorplan place cts route fill} {
    set t0 [clock seconds]
    step_$s
    puts "== $s done in [expr {[clock seconds]-$t0}] s"
    if {$s eq $stop_after} break
  }
  step_final_timing
}

# resume from a checkpoint in a fresh session
proc load_stage {odb sdc} {
  read_db      $odb
  read_liberty $::cfg(lib)
  read_sdc     $sdc
  source $::cfg(platform)/setRC.tcl
  estimate_parasitics -placement
}

if {[info exists ::env(RUN_ALL)]} {
  setup; init_design
  run_flow [env_or STOP_AFTER ""]
}

proc prev_ckpt {s} {
  switch $s {
    floorplan { return "" }
    place { return $::cfg(result_dir)/floorplan/2_floorplan }
    cts   { return $::cfg(result_dir)/place/3_place }
    route { return $::cfg(result_dir)/cts/4_cts }
    fill  { return $::cfg(result_dir)/route/5_route }
  }
}
`
proc run_stage {s} {
  set p [prev_ckpt $s]
  if {$p eq ""} { setup; init_design } else { load_stage $p.odb $p.sdc }
  if {$s eq "fill"} { set ::cfg(routed) 1 }
  step_$s
}

if {[info exists ::env(STAGE)]} { run_stage $::env(STAGE) }

# need to let Make handle dependency graph: one rule per checkpoint
# R := build/results/sky130hd/pe/$(VARIANT)
# $(R)/floorplan/2_floorplan.odb: $(R)/../base/1_2_yosys.v scripts/flow.tcl
# 	STAGE=floorplan openroad -exit scripts/flow.tcl
# $(R)/place/3_place.odb: $(R)/floorplan/2_floorplan.odb scripts/flow.tcl
# 	STAGE=place openroad -exit scripts/flow.tcl
# Editing flow.tcl reruns everything downstream. Different variants have separate directories, so make -j4 over a sweep just works.
# 3. Record run metadata. Write a run.json per variant with git SHA, openroad -version, and the resolved config. Without it, a number from last week isn’t traceable.
# 4. Emit metrics as JSON. Your stages.csv is a start. ORFS already writes JSON per stage (logs/.../*.json), and a small script that diffs two runs’ JSON replaces eyeballing logs.
#5. Pin tools and add CI. Your nix flake already pins versions. Add a small nightly run on a tiny design to catch regressions when you update OpenROAD.
