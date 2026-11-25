#!/usr/bin/env bash
set -euo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
cd "$ROOT"

PLATFORM=${PLATFORM:-sky130hd}

case "$PLATFORM" in
    sky130hd)
        SKY130_LIB="$PDK_ROOT/sky130A/libs.ref/sky130_fd_sc_hd/verilog/sky130_fd_sc_hd.v"
        ;;
    *)
        echo "ERROR: Unsupported platform: $PLATFORM"
        exit 1
        ;;
esac

if [[ ! -f "$SKY130_LIB" ]]; then
    echo "ERROR: Standard-cell Verilog library not found: $SKY130_LIB"
    exit 1
fi


NETLIST=${1:?Usage: run_netlist_test.sh <netlist.v>}

if [[ ! -f "$NETLIST" ]]; then
    echo "ERROR: Netlist not found: $NETLIST"
    exit 1
fi

NETLIST=$(realpath "$NETLIST")

SIM=verilator
TOPLEVEL=sys_top
TEST_MODULE=test_sys_top

BUILD_DIR=${BUILD_DIR:-build/sim/netlist_sys_top}
LOG_DIR=build/test-logs
LOG="$LOG_DIR/netlist_sys_top.log"
RESULTS="$ROOT/build/sim/results_netlist_sys_top.xml"

mkdir -p "$BUILD_DIR" "$LOG_DIR"

if ! command -v cocotb-config >/dev/null 2>&1; then
    echo "ERROR: cocotb-config not found. Activate your virtual environment."
    exit 1
fi

COCOTB_MAKEFILES=$(cocotb-config --makefiles)

if [[ ! -f "$COCOTB_MAKEFILES/Makefile.sim" ]]; then
    echo "ERROR: Cocotb Makefile.sim not found"
    exit 1
fi

SOURCES=("$NETLIST" "$SKY130_LIB")

if [[ -n "${GATE_LEVEL_MODELS:-}" ]]; then
    read -r -a models <<< "$GATE_LEVEL_MODELS"

    for model in "${models[@]}"; do
        [[ -f "$model" ]] || {
            echo "ERROR: Model not found: $model"
            exit 1
        }
        SOURCES+=("$(realpath "$model")")
    done
fi

export PYTHONPATH="$ROOT/sim/tb${PYTHONPATH:+:$PYTHONPATH}"

echo "NETLIST: $NETLIST"
echo "TOPLEVEL: $TOPLEVEL"
echo "TEST: $TEST_MODULE"
echo "BUILD: $BUILD_DIR"

if make --no-print-directory \
    -f "$COCOTB_MAKEFILES/Makefile.sim" \
    SIM="$SIM" \
    TOPLEVEL_LANG=verilog \
    TOPLEVEL="$TOPLEVEL" \
    COCOTB_TOPLEVEL="$TOPLEVEL" \
    COCOTB_TEST_MODULES="$TEST_MODULE" \
    VERILOG_SOURCES="${SOURCES[*]}" \
    SIM_BUILD="$BUILD_DIR" \
    COCOTB_RESULTS_FILE="$RESULTS" \
    EXTRA_ARGS="--timing -Wno-fatal --public-flat-rw" \
    > "$LOG" 2>&1; then

    echo
    echo "========== NETLIST SIMULATION =========="
    grep -E 'TESTS=|TEST .* (PASS|FAIL|SKIP)|TESTS=' "$LOG" || true
    echo "RESULT: PASS"
    echo "LOG: $LOG"
else
    echo
    echo "========== NETLIST SIMULATION =========="
    echo "RESULT: FAIL"
    echo "LOG: $LOG"
    echo
    tail -n 60 "$LOG"
    exit 1
fi
