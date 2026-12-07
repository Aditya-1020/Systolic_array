# project commands, `make` lists them
# verification: sim/run.py (cocotb + verilator), verilator lint, yosys proofs
# pd runs from $ASIC/pd on config/<design>/, results in build/pd

.DEFAULT_GOAL := help
PYTHON ?= python3

ORFS_NIX ?= $(HOME)/eda/orfs-nix
ORFS_FLOW ?= $(ORFS_NIX)/OpenROAD-flow-scripts/flow
# outside the nix shell, yosys runs through it
ORFS_ENV := $(if $(shell command -v openroad 2>/dev/null),,nix develop $(ORFS_NIX) --offline --command)
# make gl: which pd runs to simulate
VARIANT ?= base
TILE_VARIANT ?= base
RESULTS := build/pd/results/asap7

filelist = $(shell sed 's/#.*//' $(1))
RTL := $(call filelist,rtl/files.f)
SIM_MODELS := sim/openroad_clkgate.sv fakeram/asap7/sram_sp_64x64.v
FROZEN = $(sort $(shell find rtl sim formal fakeram/asap7 -type f -not -path '*/__pycache__/*'))

.PHONY: help test lint formal freeze check-freeze gl clean distclean

help:
	@echo 'verify    make test [RUN="pe array_top"] [WAVES=1]   cocotb benches (sim/run.py)'
	@echo '          make lint | formal'
	@echo '          make freeze | check-freeze   record rtl/sim/formal/fakeram | compare with the record'
	@echo '          make gl [VARIANT=base] [TILE_VARIANT=base]   gate-level simulation of the hardened array'
	@echo 'harden    in $$ASIC/pd: make help'

# verification
test:
	@$(PYTHON) sim/run.py $(RUN) $(if $(WAVES),--waves)

lint:
	verilator --lint-only -Wall --timing rtl/lint.vlt --top-module array_top $(RTL) $(SIM_MODELS)

formal:
	@mkdir -p build
	@$(ORFS_ENV) yosys -q -l build/formal.log formal/arith_equiv.ys > /dev/null \
		|| { grep -E "proof|FAIL|ERROR" build/formal.log; echo 'FORMAL: FAIL'; exit 1; }
	@grep -E "Final proof equation|SUCCESS" build/formal.log | sed 's/^/  /'
	@echo 'FORMAL: PASS'

freeze:
	@sha256sum $(FROZEN) > FREEZE.sha256
	@echo "froze $(words $(FROZEN)) files"

check-freeze:
	@mkdir -p build
	@sha256sum $(FROZEN) | diff FREEZE.sha256 - > build/freeze.diff \
		|| { echo "changed since make freeze (< frozen, > now):"; grep '^[<>]' build/freeze.diff; exit 1; }

gl:
	$(PYTHON) sim/run.py --gl $(ORFS_FLOW)/platforms/asap7/verilog/stdcell \
		$(RESULTS)/array_top/$(VARIANT)/6_final.v $(RESULTS)/pe_tile/$(TILE_VARIANT)/6_final.v

# sim and proof outputs, pd runs stay (make clean_all in $ASIC/pd)
clean:
	rm -rf build/sim build/formal.log build/freeze.diff
	find sim -name __pycache__ -type d -prune -exec rm -rf {} +

# everything, pd runs too
distclean:
	rm -rf build
	find sim -name __pycache__ -type d -prune -exec rm -rf {} +
