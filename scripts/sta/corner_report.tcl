
foreach v {ORFS_FLOW FAKERAM_DIR LABEL CORNER LIB ODB SDC OUT REPORT_DIR PARA} {
    if {![info exists ::env($v)] || $::env($v) eq ""} {
        error "Required environment variable missing: $v"
    }
}

set platform "$::env(ORFS_FLOW)/platforms/sky130hd"
set report_dir "$::env(REPORT_DIR)/$::env(CORNER)"

foreach path [list $::env(LIB) $::env(ODB) $::env(SDC)] {
    if {![file exists $path]} {
        error "Missing input file: $path"
    }
}

if {$::env(PARA) ne "none" && ![file exists "$platform/setRC.tcl"]} {
    error "Missing RC configuration: $platform/setRC.tcl"
}

file mkdir $report_dir

read_liberty $::env(LIB)

set macro_libs [glob -nocomplain "$::env(FAKERAM_DIR)/*/*.lib"]

foreach lib $macro_libs {
    read_liberty $lib
}

read_db $::env(ODB)
read_sdc $::env(SDC)

switch -- $::env(PARA) {
    none {
    }
    placement {
        source "$platform/setRC.tcl"
        estimate_parasitics -placement
    }
    global_route {
        source "$platform/setRC.tcl"
        estimate_parasitics -global_routing
    }
    spef {
        if {![info exists ::env(SPEF)] || ![file exists $::env(SPEF)]} {
            error "Missing SPEF file"
        }
        read_spef $::env(SPEF)
    }
    default {
        error "Unsupported parasitic mode: $::env(PARA)"
    }
}

proc report_header {path title} {
    set fh [open $path w]
    puts $fh "DESIGN: $::env(LABEL)"
    puts $fh "CORNER: $::env(CORNER)"
    puts $fh "REPORT: $title"
    puts $fh "PARASITICS: $::env(PARA)"
    puts $fh "ODB: $::env(ODB)"
    puts $fh "SDC: $::env(SDC)"
    puts $fh ""
    close $fh
}

proc metric {script} {
    if {[catch {uplevel #0 $script} value]} {
        return NA
    }

    if {![string is double -strict $value]} {
        return NA
    }

    set value [expr {double($value)}]

    if {$value != 0 && abs($value) < 1e-6} {
        set value [expr {$value * 1e9}]
    }

    return [format "%.3f" $value]
}

proc wns {mode} {
    set value [metric "sta::worst_slack $mode"]

    if {$value eq "NA"} {
        return NA
    }

    if {$value > 0} {
        return 0.000
    }

    return $value
}

set setup_report "$report_dir/setup.rpt"
set hold_report "$report_dir/hold.rpt"
set electrical_report "$report_dir/electrical.rpt"
set constraints_report "$report_dir/constraints.rpt"
set area_report "$report_dir/area.rpt"

report_header $setup_report "SETUP TIMING"
tee -quiet -file $setup_report -append {report_worst_slack -max}
tee -quiet -file $setup_report -append {report_tns -max}
tee -quiet -file $setup_report -append {report_checks -path_delay max -group_path_count 25 -digits 3}

report_header $hold_report "HOLD TIMING"
tee -quiet -file $hold_report -append {report_worst_slack -min}
tee -quiet -file $hold_report -append {report_tns -min}
tee -quiet -file $hold_report -append {report_checks -path_delay min -group_path_count 25 -digits 3}

report_header $electrical_report "ELECTRICAL VIOLATIONS"
tee -quiet -file $electrical_report -append {report_check_types -max_slew -max_capacitance}

report_header $constraints_report "CONSTRAINT VALIDATION"
tee -quiet -file $constraints_report -append {check_setup -verbose}

report_header $area_report "DESIGN AREA"
tee -quiet -file $area_report -append {report_design_area}

set row [list \
    $::env(LABEL) \
    $::env(CORNER) \
    [wns -max] \
    [metric {sta::total_negative_slack -max}] \
    [wns -min] \
    [metric {sta::total_negative_slack -min}] \
    [metric {sta::max_slew_violation_count}] \
    [metric {sta::max_capacitance_violation_count}]]

set fh [open $::env(OUT) a]
puts $fh [join $row ,]
close $fh
