
set design_nickname "systolic_array"
set flow_variant "baseline"
set top_module "sys_top"

set project_dir "$::env(ASIC)/systolic_array"
set orfs_dir $::env(ORFS_FLOW)
set platform "sky130hd"
set platform_dir "$orfs_dir/platforms/$platform"

if {[info exists ::env(ORFS_BUILD_DIR)]} {
    set build_dir $::env(ORFS_BUILD_DIR)
} else {
    set build_dir "$project_dir/build/orfs"
}

set results_dir "$build_dir/results/$platform/$design_nickname/$flow_variant"
set netlist "$results_dir/1_2_yosys.v"
set sdc "$results_dir/1_2_yosys.sdc"

set tech_lef "$platform_dir/lef/sky130_fd_sc_hd.tlef"
set cell_lef "$platform_dir/lef/sky130_fd_sc_hd_merged.lef"

set stdcell_libs [list \
    "$platform_dir/lib/sky130_fd_sc_hd__tt_025C_1v80.lib" \
]

set macro_lefs [list \
    "$project_dir/fakeram/sky130/sram_sp_64x64/sram_sp_64x64.lef" \
]

set macro_libs [list \
    "$project_dir/fakeram/sky130/sram_sp_64x64/sram_sp_64x64.lib" \
]

set num_parts 4
set balance 1.05
set seed 42
set timing_aware true
set top_n 1000
set guardband false
set extra_delay 1.0e-9

set partition_dir "$project_dir/build/partition"
file mkdir $partition_dir

set prefix "${top_module}_${num_parts}part"
set solution_file "$partition_dir/${prefix}.part"
set partitioned_v "$partition_dir/${prefix}_partitioned.v"
set timing_report "$partition_dir/${prefix}_timing.rpt"
set area_report "$partition_dir/${prefix}_area.rpt"

proc require_file {path description} {
    if {![file exists $path]} {
        error "Missing $description: $path"
    }
}

foreach path [list $tech_lef $cell_lef $netlist $sdc] {
    require_file $path "Required input"
}

foreach path $stdcell_libs {
    require_file $path "Standard-cell Liberty"
}

foreach path $macro_lefs {
    require_file $path "Macro LEF"
}

foreach path $macro_libs {
    require_file $path "Macro Liberty"
}

if {$num_parts < 2 || $balance <= 0} {
    error "Invalid partition configuration"
}

read_lef $tech_lef
read_lef $cell_lef

foreach lef $macro_lefs {
    read_lef $lef
}

foreach lib $stdcell_libs {
    read_liberty $lib
}

foreach lib $macro_libs {
    read_liberty $lib
}

read_verilog $netlist
link_design $top_module
read_sdc $sdc

check_setup -verbose
report_design_area

set partition_args [list \
    -num_parts $num_parts \
    -balance_constraint $balance \
    -seed $seed \
    -timing_aware_flag $timing_aware \
    -top_n $top_n \
    -guardband_flag $guardband \
    -solution_file $solution_file \
]

if {$extra_delay > 0} {
    lappend partition_args -extra_delay $extra_delay
}

triton_part_design {*}$partition_args

write_partition_verilog \
    -port_prefix partition_ \
    -module_suffix _part \
    $partitioned_v

report_checks \
    -path_delay max \
    -format full_clock_expanded \
    > $timing_report

report_design_area > $area_report

puts "\nTritonPart completed"
puts "Solution: $solution_file"
puts "Netlist: $partitioned_v"
puts "Timing: $timing_report"
puts "Area: $area_report"

exit
