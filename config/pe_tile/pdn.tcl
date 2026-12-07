# M1/M2 rails, 5 VDD/VSS pairs of M5 straps, no ring; array_top's M6 lands on the M5 straps
# place, TC: 3.7 mV worst ir drop, 6.4% of M5 (ORFS default, 12 pairs + ring: 3.0 mV, 15.4%)

set pairs 5

set core_width [ord::dbu_to_microns [[[ord::get_db_block] getCoreArea] dx]]
# whole M5 tracks (0.048 um)
set pitch [expr {floor($core_width / $pairs / 0.048) * 0.048}]
# same gap at both edges, a pair is 0.12 + 0.072 + 0.12 = 0.312 um
set offset [expr {($core_width - ($pairs - 1) * $pitch - 0.312) / 2}]

add_global_connection -net VDD -pin_pattern {^VDD$} -power
add_global_connection -net VSS -pin_pattern {^VSS$} -ground
set_voltage_domain -name CORE -power VDD -ground VSS

define_pdn_grid -name tile -voltage_domains CORE -pins M5
add_pdn_stripe -grid tile -layer M1 -width 0.018 -pitch 0.54 -offset 0 -followpins
add_pdn_stripe -grid tile -layer M2 -width 0.018 -pitch 0.54 -offset 0 -followpins
add_pdn_stripe -grid tile -layer M5 -width 0.12 -spacing 0.072 -pitch $pitch -offset $offset
add_pdn_connect -grid tile -layers {M1 M2}
add_pdn_connect -grid tile -layers {M2 M5}
