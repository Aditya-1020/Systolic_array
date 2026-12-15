# tiles abut: each port faces its neighbour's

proc opposite {edge} { dict get {left right right left top bottom bottom top} $edge }

# i_x_left <- left neighbour's o_x_right
proc mirror {name} {
  if {![regexp {^([io])_(.+)_(left|right|top|bottom)(\[\d+\])?$} $name -> dir bus edge]} { return "" }
  return [dict get {i o o i} $dir]_${bus}_[opposite $edge]*
}
