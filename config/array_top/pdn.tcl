# M5/M6 ring, M5 straps every 2.16 um, M6 every 4.32 um over the tiles onto their M5 straps
# (pe_tile's PDNSIM_STRAP_TRACK_PITCH models the same feed)

add_global_connection -net {VDD} -inst_pattern {.*} -pin_pattern {^VDD$} -power
add_global_connection -net {VSS} -inst_pattern {.*} -pin_pattern {^VSS$} -ground
set_voltage_domain -name {CORE} -power {VDD} -ground {VSS}

define_pdn_grid -name {top} -voltage_domains {CORE} -pins {M6}
add_pdn_stripe -grid {top} -layer {M1} -width {0.018} -pitch {0.54} -offset {0} -followpins
add_pdn_stripe -grid {top} -layer {M2} -width {0.018} -pitch {0.54} -offset {0} -followpins
add_pdn_ring   -grid {top} -layers {M5 M6} -widths {0.504 0.544} -spacings {0.096} -core_offset {0.504}
add_pdn_stripe -grid {top} -layer {M5} -width {0.12}  -spacing {0.072} -pitch {2.16} -offset {1.50}  -extend_to_core_ring
add_pdn_stripe -grid {top} -layer {M6} -width {0.288} -spacing {0.096} -pitch {4.32} -offset {1.504} -extend_to_core_ring
add_pdn_connect -grid {top} -layers {M1 M2}
add_pdn_connect -grid {top} -layers {M2 M5}
add_pdn_connect -grid {top} -layers {M5 M6}

set halo [list $::env(MACRO_ROWS_HALO_X) $::env(MACRO_ROWS_HALO_Y) $::env(MACRO_ROWS_HALO_X) $::env(MACRO_ROWS_HALO_Y)]
set masters [dict create]
foreach macro [find_macros] { dict set masters [[$macro getMaster] getName] 1 }

if {[dict exists $masters pe_tile]} {
    define_pdn_grid -macro -cells {pe_tile} -halo $halo -voltage_domains {CORE} -name TileGrid
    add_pdn_connect -grid {TileGrid} -layers {M5 M6}
}
if {[dict exists $masters sram_sp_64x64]} {
    define_pdn_grid -macro -cells {sram_sp_64x64} -halo $halo -voltage_domains {CORE} -name SramGrid
    add_pdn_connect -grid {SramGrid} -layers {M4 M5}
}
