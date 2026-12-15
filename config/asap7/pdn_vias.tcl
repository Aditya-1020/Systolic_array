# swap pdngen vias for flush-cut PD_VIA* (AUX.2)

proc via_of {box} {
  set via [$box getTechVia]
  expr {$via eq "NULL" ? [$box getBlockVia] : $via}
}

# via box per layer
proc extent {via {layer ""}} {
  foreach box [$via getBoxes] {
    if {$layer ne "" && [[$box getTechLayer] getName] ne $layer} { continue }
    lappend x0 [$box xMin]; lappend y0 [$box yMin]; lappend x1 [$box xMax]; lappend y1 [$box yMax]
  }
  list [tcl::mathfunc::min {*}$x0] [tcl::mathfunc::min {*}$y0] [tcl::mathfunc::max {*}$x1] [tcl::mathfunc::max {*}$y1]
}

# cuts not flush with the metal above
proc off_edge {via} {
  set flush {V1 any V2 any V3 y V4 x}
  set boxes [$via getBoxes]
  set bad {}
  foreach cut $boxes {
    set layer [[$cut getTechLayer] getName]
    if {![dict exists $flush $layer]} { continue }
    set metal M[expr {[string range $layer 1 end] + 1}]
    set ok 0
    foreach pad $boxes {
      if {[[$pad getTechLayer] getName] ne $metal} { continue }
      set x [expr {[$cut xMin] == [$pad xMin] || [$cut xMax] == [$pad xMax]}]
      set y [expr {[$cut yMin] == [$pad yMin] || [$cut yMax] == [$pad yMax]}]
      set ok [dict get [list any [expr {$x || $y}] x $x y $y] [dict get $flush $layer]]
      if {$ok} { break }
    }
    if {!$ok} { lappend bad "$layer cut at [$cut xMin] [$cut yMin] not flush with $metal" }
  }
  return $bad
}

set spares {}
foreach via [[ord::get_db_tech] getVias] {
  if {[string match PD_* [$via getName]] && [off_edge $via] eq ""} { lappend spares $via }
}

# swap, one spare per via
set swaps [dict create]
set todo {}
set swapped {}
set bad {}
foreach net [[ord::get_db_block] getNets] {
  foreach swire [$net getSWires] {
    foreach box [$swire getWires] {
      if {![$box isVia]} { continue }
      set via [via_of $box]
      set name [$via getName]
      if {![dict exists $swaps $name]} {
        set spare ""
        set off [off_edge $via]
        if {$off ne ""} {
          set top [[$via getTopLayer] getName]
          foreach s $spares {
            if {[[$s getBottomLayer] getName] eq [[$via getBottomLayer] getName]
                && [[$s getTopLayer] getName] eq $top && [extent $s $top] eq [extent $via $top]} {
              set spare $s
            }
          }
          if {$spare eq ""} { foreach line $off { lappend bad "$name: $line" } }
        }
        dict set swaps $name $spare
        if {$spare ne ""} { lappend swapped "$name -> [$spare getName]" }
      }
      set spare [dict get $swaps $name]
      if {$spare ne ""} { lappend todo [list $swire $box $via $spare] }
    }
  }
}
foreach item $todo {
  lassign $item swire box via spare
  lassign [extent $via] x0 y0
  set type [$box getWireShapeType]
  set x [expr {[$box xMin] - $x0}]
  set y [expr {[$box yMin] - $y0}]
  odb::dbSBox_destroy $box
  odb::dbSBox_create $swire $spare $x $y $type
}

# every crossing needs a via
set open {}
foreach net [[ord::get_db_block] getNets] {
  set rails {}
  set straps {}
  set stacks [dict create]
  foreach swire [$net getSWires] {
    foreach box [$swire getWires] {
      if {[$box isVia]} {
        if {[[[via_of $box] getTopLayer] getName] eq "M5"} { dict set stacks "[$box xMin] [$box yMin]" 1 }
      } else {
        switch [[$box getTechLayer] getName] { M2 { lappend rails $box } M5 { lappend straps $box } }
      }
    }
  }
  if {$rails ne "" && $straps eq ""} {
    lappend open "[$net getName]: M2 rails but no M5 straps (pdngen drops straps no via reaches: PDN-0110 above)"
  }
  # crossings by strap and rail
  set crossings [dict create]
  foreach strap $straps {
    foreach rail $rails {
      if {[$rail xMin] < [$strap xMax] && [$strap xMin] < [$rail xMax] &&
          [$rail yMin] < [$strap yMax] && [$strap yMin] < [$rail yMax]} {
        dict set crossings "[$strap xMin] [$rail yMin]" 1
      }
    }
  }
  if {[dict size $stacks] < [dict size $crossings]} {
    lappend open "[$net getName]: [dict size $crossings] rail/strap crossings, [dict size $stacks] vias up to M5"
  }
}
if {$bad ne ""} {
  error "power-grid vias the asap7 deck rejects, no PD_VIA* in asap7_tech.lef has their top pad:\n \
    [join $bad "\n  "]"
}
if {$open ne ""} { error "power grid not connected:\n  [join $open "\n  "]" }
puts "pdn_vias: [llength $todo] vias swapped ([join $swapped {, }]); every cut flush, every rail/strap crossing has a via"
