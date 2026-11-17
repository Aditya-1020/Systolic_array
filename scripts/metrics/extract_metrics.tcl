# Extract comparable post-route reports from one completed ORFS run.
# Required environment: ODB_FILE, SDC_FILE, LIB_COUNT, LIB_FILE_N, OUT_DIR
# Optional environment: SPEF_FILE

set odb_file  $::env(ODB_FILE)
set sdc_file  $::env(SDC_FILE)
set spef_file $::env(SPEF_FILE)
set lib_count $::env(LIB_COUNT)
set out_dir   $::env(OUT_DIR)

file mkdir $out_dir

for {set i 0} {$i < $lib_count} {incr i} {
    set lib [set ::env(LIB_FILE_$i)]
    read_liberty $lib
}

read_db $odb_file
read_sdc $sdc_file

if {$spef_file ne ""} {
    read_spef $spef_file
}

# Pass the report command and arguments as separate Tcl words.
proc run_report {out_dir filename args} {
    tee -file [file join $out_dir $filename] {*}$args
}

proc append_report {out_dir filename args} {
    tee -file [file join $out_dir $filename] -append {*}$args
}

# Overall worst paths. These can include input-to-register and
# register-to-output paths, depending on the SDC constraints.
run_report $out_dir setup.rpt report_checks \
    -path_delay max -format full_clock_expanded
run_report $out_dir hold.rpt report_checks \
    -path_delay min -format full_clock_expanded

# Whole-design timing summaries. WNS is zero when there are no violations;
# TNS captures the aggregate negative slack.
append_report $out_dir timing_summary.rpt report_worst_slack -max -digits 4
append_report $out_dir timing_summary.rpt report_wns -max -digits 4
append_report $out_dir timing_summary.rpt report_tns -max -digits 4
append_report $out_dir timing_summary.rpt report_worst_slack -min -digits 4
append_report $out_dir timing_summary.rpt report_wns -min -digits 4
append_report $out_dir timing_summary.rpt report_tns -min -digits 4

# Separate path classes. This prevents an IO path from hiding a
# register-to-register datapath path in comparisons.
if {[llength [all_registers]] > 0} {
    run_report $out_dir reg2reg_setup.rpt report_checks \
        -from [all_registers] -to [all_registers] \
        -path_delay max -group_path_count 20 -format full_clock_expanded
    run_report $out_dir reg2reg_hold.rpt report_checks \
        -from [all_registers] -to [all_registers] \
        -path_delay min -group_path_count 20 -format full_clock_expanded
    run_report $out_dir input2reg_setup.rpt report_checks \
        -from [all_inputs -no_clocks] -to [all_registers] \
        -path_delay max -group_path_count 20 -format full_clock_expanded
    run_report $out_dir input2reg_hold.rpt report_checks \
        -from [all_inputs -no_clocks] -to [all_registers] \
        -path_delay min -group_path_count 20 -format full_clock_expanded
    run_report $out_dir reg2output_setup.rpt report_checks \
        -from [all_registers] -to [all_outputs] \
        -path_delay max -group_path_count 20 -format full_clock_expanded
}

# Distribution reports help identify whether timing is broadly healthy,
# rather than relying only on one worst path.
run_report $out_dir setup_histogram.rpt report_timing_histogram -setup -num_bins 20
run_report $out_dir hold_histogram.rpt report_timing_histogram -hold -num_bins 20

# Clock-tree, cell, physical and power reports.
run_report $out_dir clock_latency.rpt report_clock_latency
run_report $out_dir cell_usage.rpt report_cell_usage -verbose
run_report $out_dir buffers.rpt report_buffers
run_report $out_dir design_area.rpt report_design_area
run_report $out_dir power.rpt report_power
run_report $out_dir logic_depth.rpt report_logic_depth_histogram -num_bins 20

# Record actual die/core geometry from the loaded ODB (coordinates are microns).
set area_file [open [file join $out_dir floorplan_geometry.rpt] "w"]
puts $area_file "DIE_AREA_UM [ord::get_die_area]"
puts $area_file "CORE_AREA_UM [ord::get_core_area]"
close $area_file

puts "\nReports generated in $out_dir"
