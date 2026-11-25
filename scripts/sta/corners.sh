
#!/usr/bin/env bash
set -euo pipefail

: "${ORFS_FLOW:?ORFS_FLOW is not set}"

if [[ $# -lt 4 ]]; then
    echo "Usage: $0 <label> <odb> <sdc> <none|placement|global_route|spef> [spef]"
    exit 1
fi

LABEL=$1
ODB=$(realpath "$2")
SDC=$(realpath "$3")
PARA=$4
SPEF=${5:-}

ROOT=$(git rev-parse --show-toplevel)
LIBDIR="$ORFS_FLOW/platforms/sky130hd/lib"
TCL="$ROOT/scripts/sta/corner_report.tcl"
RDIR="${STA_REPORT_DIR:-$ROOT/build/sta-reports/sky130hd/corners}/$LABEL"
OUT="$RDIR/summary.csv"
FAKERAM_DIR=${FAKERAM_DIR:-"$ROOT/fakeram/sky130"}
CORNERS=${CORNERS:-"slow typ fast"}

[[ -f "$ODB" ]] || { echo "Missing ODB: $ODB"; exit 1; }
[[ -f "$SDC" ]] || { echo "Missing SDC: $SDC"; exit 1; }
[[ -f "$TCL" ]] || { echo "Missing Tcl: $TCL"; exit 1; }
[[ -d "$FAKERAM_DIR" ]] || { echo "Missing Fakeram directory: $FAKERAM_DIR"; exit 1; }

case "$PARA" in
    none|placement|global_route)
        ;;
    spef)
        [[ -n "$SPEF" && -f "$SPEF" ]] || { echo "Missing SPEF: $SPEF"; exit 1; }
        SPEF=$(realpath "$SPEF")
        ;;
    *)
        echo "Unsupported parasitic mode: $PARA"
        exit 1
        ;;
esac

declare -A LIBS=(
    [slow]="$LIBDIR/sky130_fd_sc_hd__ss_100C_1v60.lib"
    [typ]="$LIBDIR/sky130_fd_sc_hd__tt_025C_1v80.lib"
    [fast]="$LIBDIR/sky130_fd_sc_hd__ff_n40C_1v95.lib"
)

mkdir -p "$RDIR"
echo "label,corner,setup_wns,setup_tns,hold_wns,hold_tns,slew_viol,cap_viol" > "$OUT"

FAILED=()
echo "Reports stored in: $RDIR"

for CORNER in $CORNERS; do
    LIB=${LIBS[$CORNER]:-}

    if [[ -z "$LIB" || ! -f "$LIB" ]]; then
        echo "Invalid or missing library for corner: $CORNER"
        FAILED+=("$CORNER")
        continue
    fi

    echo ">> $LABEL / $CORNER"

    if LABEL="$LABEL" \
       CORNER="$CORNER" \
       LIB="$LIB" \
       ODB="$ODB" \
       SDC="$SDC" \
       OUT="$OUT" \
       REPORT_DIR="$RDIR" \
       PARA="$PARA" \
       SPEF="$SPEF" \
       FAKERAM_DIR="$FAKERAM_DIR" \
       ORFS_FLOW="$ORFS_FLOW" \
       openroad -exit -no_splash "$TCL" \
       > "$RDIR/${LABEL}_${CORNER}.log" 2>&1; then
        echo "   PASS"
    else
        echo "   FAILED: $RDIR/${LABEL}_${CORNER}.log"
        FAILED+=("$CORNER")
    fi
done

echo
column -s, -t "$OUT" 2>/dev/null || cat "$OUT"

if ((${#FAILED[@]})); then
    echo
    echo "Failed corners: ${FAILED[*]}"
    exit 1
fi
