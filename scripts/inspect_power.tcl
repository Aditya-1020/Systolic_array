
# scripts/inspect_power.tcl

if {![info exists ::env(RESULT_DIR)]} {
    error "Set RESULT_DIR"
}

if {![info exists ::env(PLATFORM_DIR)]} {
    error "Set PLATFORM_DIR"
}

set RESULT_DIR $::env(RESULT_DIR)
set PLATFORM_DIR $::env(PLATFORM_DIR)

set ODB     "$RESULT_DIR/6_final.odb"
set SDC     "$RESULT_DIR/6_final.sdc"
set SPEF    "$RESULT_DIR/6_final.spef"

set LIBERTY "$::env(PLATFORM_DIR)/libs.ref/sky130_fd_sc_hd/lib/sky130_fd_sc_hd__tt_025C_1v80.lib"

# Load design
read_liberty $LIBERTY
read_db $ODB
read_sdc $SDC
read_spef $SPEF

# Reports
puts "\n========== PARASITIC ANNOTATION =========="
report_parasitic_annotation -report_unannotated

puts "\n========== DESIGN AREA =========="
report_design_area_metrics

puts "\n========== TIMING =========="
report_checks -path_delay max \
    -group_path_count 10 \
    -fields {slew capacitance fanout}

puts "\n========== POWER =========="
report_power

puts "\n========== CLOCK SKEW =========="
report_clock_skew

# Clock definitions
puts "\n========== CLOCKS =========="
report_clocks

# Net inspection
puts "\n========== HIGH FANOUT NETS =========="
report_net_fanout -threshold 8

# Worst timing paths
puts "\n========== WORST PATHS =========="
report_checks \
    -path_delay max \
    -group_path_count 30 \
    -fields {slew capacitance fanout input_pin net}

# Minimum timing paths
puts "\n========== HOLD PATHS =========="
report_checks \
    -path_delay min \
    -group_path_count 10 \
    -fields {slew capacitance fanout}


puts "\nInspection complete."
