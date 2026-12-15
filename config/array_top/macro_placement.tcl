# tile grid top right, srams on the left and bottom edges

proc um {dbu} { ord::dbu_to_microns $dbu }
set core [[ord::get_db_block] getCoreArea]
foreach v {xMin yMin xMax yMax} n {cx0 cy0 cx1 cy1} { set $n [um [$core $v]] }
lassign $::env(MACRO_PLACE_HALO) hx hy

set tiles [dict create]
set srams [dict create]
foreach inst [find_macros] {
    set name [$inst getName]
    if {[regexp {g_tr\\?\[(\d+)\\?\].*g_tc\\?\[(\d+)\\?\]} $name -> tr tc]} {
        dict set tiles "$tr,$tc" $inst
    } elseif {[regexp {g_buf\\?\[(\d+)\\?\].*g_col\\?\[([01])\\?\]} $name -> b k]} {
        dict set srams "$b,$k" $inst
    } else {
        error "macro_placement: no place for macro $name"
    }
}

# row 0 on top
set nt [expr {int(round(sqrt([dict size $tiles])))}]
if {$nt * $nt != [dict size $tiles]} { error "macro_placement: [dict size $tiles] tiles is not a square grid" }
set master [[lindex [dict values $tiles] 0] getMaster]
set w [um [$master getWidth]]
set h [um [$master getHeight]]
set ch $::env(TILE_CHANNEL)
if {$ch < 2 * max($hx, $hy)} { error "macro_placement: TILE_CHANNEL $ch um is under two tiles' halos" }
set gw [expr {$nt * $w + ($nt - 1) * $ch}]
set gh [expr {$nt * $h + ($nt - 1) * $ch}]
set gx0 [expr {$cx1 - $ch - $gw}]
set gy0 [expr {$cy1 - $ch - $gh}]
if {$gx0 < $cx0 || $gy0 < $cy0} {
    error [format "macro_placement: %.1f x %.1f um tile grid does not fit the core; raise the die (lower CORE_UTILIZATION)" $gw $gh]
}
dict for {pos inst} $tiles {
    lassign [split $pos ,] tr tc
    set x [expr {$gx0 + $tc * ($w + $ch)}]
    set y [expr {$gy0 + ($nt - 1 - $tr) * ($h + $ch)}]
    place_macro -macro_name [$inst getName] -location [list $x $y] -orientation R0
}
# snapping must keep the grid
set cols [lsort -integer -unique [lmap i [dict values $tiles] { [$i getBBox] xMin }]]
set rows [lsort -integer -unique [lmap i [dict values $tiles] { [$i getBBox] yMin }]]
if {[llength $cols] != $nt || [llength $rows] != $nt} { error "macro_placement: tiles off line after snapping" }
puts [format "macro_placement: %dx%d grid of %.3f x %.3f um tiles at (%.3f, %.3f), channels %.3f x %.3f um" \
          $nt $nt $w $h [um [lindex $cols 0]] [um [lindex $rows 0]] \
          [expr {[um [expr {[lindex $cols 1] - [lindex $cols 0]}]] - $w}] \
          [expr {[um [expr {[lindex $rows 1] - [lindex $rows 0]}]] - $h}]]

set nb [expr {[dict size $srams] / 2}]
for {set b 0} {$b < $nb} {incr b} {
    if {![dict exists $srams "$b,0"] || ![dict exists $srams "$b,1"]} {
        error "macro_placement: expected g_col\[0\] and g_col\[1\] SRAMs for g_buf\[0..[expr {$nb - 1}]\]"
    }
}
set master [[lindex [dict values $srams] 0] getMaster]
set mw [um [$master getWidth]]
set mh [um [$master getHeight]]
# one slot per buffer, pins facing the gap
set col_pitch [expr {($cy1 - $cy0) / $nb}]
set row_pitch [expr {($cx1 - $hx - $gx0) / $nb}]
set pin_gap 10
if {$col_pitch < $mh + 2 * $hy || $row_pitch < $mw + $pin_gap} {
    error [format "macro_placement: %d SRAM pairs do not fit along the core edges; raise the die (lower CORE_UTILIZATION)" $nb]
}
puts [format "macro_placement: %d SRAMs of %.2f x %.2f um, left column pitch %.1f um, bottom row pitch %.1f um (%.1f um in front of the pins)" \
          [expr {2 * $nb}] $mw $mh $col_pitch $row_pitch [expr {$row_pitch - $mw}]]

dict for {pos inst} $srams {
    lassign [split $pos ,] b k
    if {$k == 0} {
        set x [expr {$cx0 + $hx}]
        set y [expr {$cy0 + $b * $col_pitch + ($col_pitch - $mh) / 2}]
        set orient MY
    } else {
        set x [expr {$gx0 + ($b + 1) * $row_pitch - $mw}]
        set y [expr {$cy0 + $hy}]
        set orient R0
    }
    place_macro -macro_name [$inst getName] -location [list $x $y] -orientation $orient
}
