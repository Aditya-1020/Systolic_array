#!/usr/bin/env bash
# scripts/corners.sh <label> <odb> <sdc> [est|rcx]
set -euo pipefail
: "${ORFS_FLOW:?export ORFS_FLOW first}"
LABEL=$1; ODB=$2; SDC=$3; PARA=${4:-est}
LIBDIR=$ORFS_FLOW/platforms/sky130hd/lib
RDIR=build/reports/sky130hd/pe/corners
OUT=$RDIR/corners.csv
mkdir -p "$RDIR"

HDR="label,corner,setup_wns,setup_tns,hold_wns,hold_tns,slew_viol,cap_viol"

[ -f "$OUT" ] || echo "$HDR" > "$OUT"
grep -v "^$LABEL," "$OUT" > "$OUT.tmp" || true; mv "$OUT.tmp" "$OUT"

for lib in "$LIBDIR"/sky130_fd_sc_hd__*.lib; do
  c=$(basename "$lib" .lib); c=${c#sky130_fd_sc_hd__}
  echo ">> $LABEL / $c"
  LABEL=$LABEL CORNER=$c LIB=$lib ODB=$ODB SDC=$SDC OUT=$OUT PARA=$PARA \
    openroad -exit -no_splash scripts/corner_report.tcl > "$RDIR/${LABEL}_$c.log" 2>&1 \
    || echo "   FAILED, see $RDIR/${LABEL}_$c.log"
done
column -s, -t "$OUT"