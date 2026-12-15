# keep fa_n's polarity, invert FAx1 outputs only where needed
set fa 0
set ties 0
set feeds [dict create FAx1 0 DFF 0]
foreach inst [[ord::get_db_block] getInsts] {
  set cell [[$inst getMaster] getName]
  if {[string match TIE* $cell]} { incr ties }
  if {![string match FAx1_* $cell]} { continue }
  incr fa
  foreach pin {CON SN} {
    set net [[$inst findITerm $pin] getNet]
    if {$net eq "NULL"} { continue }
    foreach load [$net getITerms] {
      if {![$load isInputSignal] || ![string match INV* [[[$load getInst] getMaster] getName]]} { continue }
      foreach far [[[[$load getInst] findITerm Y] getNet] getITerms] {
        set kind [regexp -inline {^(FAx1|DFF)} [[[$far getInst] getMaster] getName]]
        if {[$far isInputSignal] && $kind ne ""} { dict incr feeds [lindex $kind 1] }
      }
    }
  }
}
set msg "synth.tcl: $fa FAx1, inverted into FAx1 [dict get $feeds FAx1], into flops [dict get $feeds DFF], $ties tie cells"
puts $msg
if {[dict get $feeds DFF] || $ties || [dict get $feeds FAx1] > $fa / 3} { error "$msg: fa_n's polarity is lost (mac_n, adders.v)" }
