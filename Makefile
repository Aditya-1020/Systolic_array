# project commands, `make` lists them
# verification: sim/run.py (cocotb + verilator), verilator lint, yosys proofs
# pd runs from $ASIC/pd on config/<design>/, results in build/pd

.DEFAULT_GOAL := help
PYTHON ?= python3

ORFS_NIX ?= $(HOME)/eda/orfs-nix
PD ?= $(HOME)/workspace/work/asic/pd
ORFS_FLOW ?= $(ORFS_NIX)/OpenROAD-flow-scripts/flow
# outside the nix shell, yosys runs through it (orfs-nix/run: the recorded shell, no nix call)
ORFS_ENV := $(if $(shell command -v openroad 2>/dev/null),,$(ORFS_NIX)/run)
# make gl: array_top's pd run, and its tile from the release (array_top's config names the default)
VARIANT ?= base
TILE_VARIANT ?= $(shell sed -n 's/^export TILE_VARIANT ?= //p' config/array_top/config.mk)

RTL := $(shell sed 's/#.*//' rtl/files.f)
SIM_MODELS := sim/openroad_clkgate.sv fakeram/asap7/sram_sp_64x64.v
# make freeze | check-freeze (pd/mk/freeze.mk), the other targets work without pd.
# config/pe_tile and asap7: the released tile's recipe, locked with the rtl
FREEZE_DIRS = rtl sim formal fakeram/asap7 config/pe_tile config/asap7
-include $(PD)/mk/freeze.mk

.PHONY: help test lint formal gl clean distclean

help:
	@echo 'verify    make test [RUN="pe array_top"] [WAVES=1]   cocotb benches (sim/run.py)'
	@echo '          make lint | formal'
	@echo '          make freeze | check-freeze   hash $(FREEZE_DIRS) | compare with the hashes'
	@echo '          make gl [VARIANT=base] [TILE_VARIANT=$(TILE_VARIANT)] gate-level simulation of the hardened array'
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

gl:
	$(PYTHON) sim/run.py --gl $(ORFS_FLOW)/platforms/asap7/verilog/stdcell \
		build/pd/results/asap7/array_top/$(VARIANT)/6_final.v build/pd/release/pe_tile/$(TILE_VARIANT)/6_final.v

# sim and proof outputs, pd runs stay (make clean_all in $ASIC/pd)
clean:
	rm -rf build/sim build/formal.log
	find sim config -name __pycache__ -type d -prune -exec rm -rf {} +

# everything: pd runs, the qor history and released tiles too
distclean: clean
	rm -rf build
