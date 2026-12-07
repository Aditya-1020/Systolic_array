# tiles as a grid in the core's top right, all R0, TILE_CHANNEL apart; io.tcl mirrors their pins
# so tile-to-tile wires run straight across a channel. sram pairs along the left and bottom edges

set block [ord::get_db_block]
set dbu [$block getDbUnitsPerMicron]
set core [$block getCoreArea]
set cx0 [expr {double([$core xMin]) / $dbu}]
set cy0 [expr {double([$core yMin]) / $dbu}]
set cx1 [expr {double([$core xMax]) / $dbu}]
set cy1 [expr {double([$core yMax]) / $dbu}]
lassign $::env(MACRO_PLACE_HALO) hx hy

set tiles [dict create]
set srams [dict create]
foreach inst [$block getInsts] {
    set master [$inst getMaster]
    if {![$master isBlock]} { continue }
    set name [$inst getName]
    if {[$master getName] eq "pe_tile"} {
        if {![regexp {g_tr\\?\[(\d+)\\?\].*g_tc\\?\[(\d+)\\?\]} $name -> tr tc]} {
            error "macro_placement: cannot read grid position from $name"
        }
        dict set tiles "$tr,$tc" $inst
    } elseif {[regexp {g_buf\\?\[(\d+)\\?\].*g_col\\?\[([01])\\?\]} $name -> b k]} {
        dict set srams "$b,$k" $inst
    } else {
        error "macro_placement: no place for macro $name"
    }
}

set gx0 [expr {$cx0 + ($cx1 - $cx0) / 3.0}]

if {[dict size $tiles] > 0} {
    set nt [expr {int(round(sqrt([dict size $tiles])))}]
    if {$nt * $nt != [dict size $tiles]} { error "macro_placement: [dict size $tiles] tiles is not a square grid" }

    set master [[lindex [dict values $tiles] 0] getMaster]
    set w  [expr {double([$master getWidth])  / $dbu}]
    set h  [expr {double([$master getHeight]) / $dbu}]
    set ch $::env(TILE_CHANNEL)
    set gw [expr {$nt * $w + ($nt - 1) * $ch}]
    set gh [expr {$nt * $h + ($nt - 1) * $ch}]
    set gx0 [expr {$cx1 - $ch - $gw}]
    set gy0 [expr {$cy1 - $ch - $gh}]
    if {$gx0 < $cx0 || $gy0 < $cy0} {
        error [format "macro_placement: %.1f x %.1f um tile grid does not fit the core; raise the die (lower CORE_UTILIZATION)" $gw $gh]
    }
    puts [format "macro_placement: %dx%d grid of %.2f x %.2f um tiles, channel %.1f um, grid %.1f x %.1f um at (%.2f, %.2f)" \
              $nt $nt $w $h $ch $gw $gh $gx0 $gy0]

    dict for {pos inst} $tiles {
        lassign [split $pos ,] tr tc
        set x [expr {$gx0 + $tc * ($w + $ch)}]
        set y [expr {$gy0 + ($nt - 1 - $tr) * ($h + $ch)}]
        place_macro -macro_name [$inst getName] -location [list $x $y] -orientation R0
    }
}

if {[dict size $srams] > 0} {
    set nb [expr {[dict size $srams] / 2}]
    for {set b 0} {$b < $nb} {incr b} {
        if {![dict exists $srams "$b,0"] || ![dict exists $srams "$b,1"]} {
            error "macro_placement: expected g_col\[0\] and g_col\[1\] SRAMs for g_buf\[0..[expr {$nb - 1}]\]"
        }
    }
    set master [[lindex [dict values $srams] 0] getMaster]
    set mw [expr {double([$master getWidth])  / $dbu}]
    set mh [expr {double([$master getHeight]) / $dbu}]
    # one slot per buffer: left column over the core height, bottom row from the grid's left
    # edge to the core's right; row macros sit at the right of their slot, pins facing the gap
    set col_pitch [expr {($cy1 - $cy0) / $nb}]
    set row_pitch [expr {($cx1 - $hx - $gx0) / $nb}]
    if {$col_pitch < $mh + 2 * $hy || $row_pitch < $mw + 10} {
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
}
