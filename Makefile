.DEFAULT_GOAL := help

ROOT := $(abspath $(dir $(lastword $(MAKEFILE_LIST))))
SIM_DIR := $(ROOT)/sim
TB_DIR := $(SIM_DIR)/tb
HELPERS_DIR := $(SIM_DIR)/helpers
BUILD_DIR ?= $(ROOT)/build

ORFS_FLOW ?= $(HOME)/eda/orfs-nix/OpenROAD-flow-Scripts/flow
DESIGN_CONFIG ?= $(ROOT)/config/orfs_config/sys_top/orfs.mk
PLATFORM ?= sky130hd
FLOW_VARIANT ?= base
WORK_HOME ?= $(BUILD_DIR)/orfs
ORFS_MAKE = $(MAKE) --no-print-directory -C "$(ORFS_FLOW)" DESIGN_CONFIG="$(abspath $(DESIGN_CONFIG))" FLOW_VARIANT="$(FLOW_VARIANT)" WORK_HOME="$(abspath $(WORK_HOME))"

ORFS_DESIGN_NICKNAME ?= $(shell sed -nE 's/^[[:space:]]*(export[[:space:]]+)?DESIGN_NICKNAME[[:space:]]*[:+?]?=[[:space:]]*([^[:space:]#]+).*/\2/p' "$(DESIGN_CONFIG)" | head -n 1)
ifeq ($(strip $(ORFS_DESIGN_NICKNAME)),)
$(error Could not determine DESIGN_NICKNAME from $(DESIGN_CONFIG))
endif
ORFS_RESULTS_DIR := $(abspath $(WORK_HOME))/results/$(PLATFORM)/$(ORFS_DESIGN_NICKNAME)/$(FLOW_VARIANT)

RTL_FILELIST ?= $(ROOT)/files.f
read_filelist = $(shell sed -e 's/[[:space:]]*#.*//' -e '/^[[:space:]]*$$/d' "$(1)")
resolve_source = $(if $(filter /%,$(1)),$(1),$(ROOT)/$(1))
RTL_ENTRIES := $(call read_filelist,$(RTL_FILELIST))
RTL_SOURCES := $(foreach src,$(RTL_ENTRIES),$(call resolve_source,$(src)))
SIM_RTL_SOURCES := $(filter-out $(ROOT)/rtl/macro_blackboxes.sv,$(RTL_SOURCES))

SIM ?= verilator
TOPLEVEL_LANG ?= verilog
TOPLEVEL ?= sys_top
MODULE ?= test_$(TOPLEVEL)
JOBS ?= $(shell nproc 2>/dev/null || echo 4)
TRACE ?= 0

COCOTB_CONFIG := $(shell command -v cocotb-config 2>/dev/null)
VERILATOR := $(shell command -v verilator 2>/dev/null)

ifdef NETLIST
TOPLEVEL := sys_top
MODULE := test_sys_top
GL_TAG ?= gate
VERILOG_SOURCES := $(SIM_DIR)/cells_clkgate_sim.v $(NETLIST) $(CELL_LIBS) $(SIM_DIR)/fakeram_sim.v
SIM_BUILD := $(BUILD_DIR)/sim/gl_$(GL_TAG)
COCOTB_RESULTS_FILE := $(BUILD_DIR)/sim/results_gl_$(GL_TAG).xml
COMPILE_ARGS += --timing -Wno-fatal -DFUNCTIONAL
else
VERILOG_SOURCES := $(SIM_RTL_SOURCES) $(SIM_DIR)/openroad_clkgate.sv $(SIM_DIR)/sram_sp_64x64.sv
SIM_BUILD := $(BUILD_DIR)/sim/$(TOPLEVEL)
COCOTB_RESULTS_FILE := $(BUILD_DIR)/sim/results_$(TOPLEVEL).xml
COMPILE_ARGS += --timing -Wno-fatal
endif

COCOTB_TOPLEVEL := $(TOPLEVEL)
COCOTB_TEST_MODULES := $(MODULE)
export PYTHONPATH := $(TB_DIR):$(SIM_DIR)$(if $(PYTHONPATH),:$(PYTHONPATH))
COMPILE_ARGS += -j $(JOBS)

ifeq ($(TRACE),1)
EXTRA_ARGS += --trace
endif

METRICS_RUN_DIR ?= $(firstword $(wildcard $(abspath $(WORK_HOME))/results/$(PLATFORM)/*/$(FLOW_VARIANT)))
METRICS_DESIGN ?= $(notdir $(patsubst %/,%,$(dir $(METRICS_RUN_DIR))))
METRICS_OUTPUT_DIR ?= $(abspath $(WORK_HOME))/reports/$(PLATFORM)/$(METRICS_DESIGN)/$(FLOW_VARIANT)/metrics
METRICS_LIBS ?= $(ORFS_FLOW)/platforms/sky130hd/lib/sky130_fd_sc_hd__tt_025C_1v80.lib
METRICS_LIB_ARGS = $(foreach lib,$(METRICS_LIBS),--lib "$(lib)")

AUTOTUNER_DIR ?= $(abspath $(ORFS_FLOW)/../tools/AutoTuner)
AUTOTUNER_PYTHON ?= $(AUTOTUNER_DIR)/autotuner_env/bin/python
AUTOTUNER_DESIGN ?= pe
AUTOTUNER_PLATFORM ?= sky130hd
AUTOTUNER_CONFIG ?= $(ROOT)/config/orfs_config/$(AUTOTUNER_DESIGN)/autotuner.json
AUTOTUNER_VARIABLES ?= $(ROOT)/config/orfs_config/$(AUTOTUNER_DESIGN)/autotuner.yaml
AUTOTUNER_DESIGN_CONFIG ?= $(ROOT)/config/orfs_config/$(AUTOTUNER_DESIGN)/orfs.mk
AUTOTUNER_WORK_HOME ?= $(BUILD_DIR)/autotuner/$(AUTOTUNER_DESIGN)
AUTOTUNER_EXPERIMENT ?= $(AUTOTUNER_DESIGN)_experiment
AUTOTUNER_JOBS ?= 1
AUTOTUNER_THREADS ?= 4
AUTOTUNER_STOP_STAGE ?= place
AUTOTUNER_EXTRA_ARGS ?=

TEST_TOPS := apb_cdc buf_sram res_sram host_mem_bridge ctrl_fsm pe systolic_array sys_top

.PHONY: help check-sim-tools check-lint-tools check-rtl-sources check-sources check-orfs
.PHONY: test test-all lint lint-all clean clean-orfs
.PHONY: synth floorplan place cts grt route finish all gui
.PHONY: gui-synth gui-floorplan gui-place gui-cts gui-grt gui-route gui-final
.PHONY: metrics-gather check-autotuner autotuner-run autotuner-sweep autotuner-tune

help:
	@printf '%s\n' \
		'make test [TOPLEVEL=sys_top] [MODULE=test_sys_top]' \
		'make test-all' \
		'make test-pe | test-systolic_array | test-sys_top' \
		'make lint [TOPLEVEL=sys_top]' \
		'make clean' \
		'make synth|floorplan|place|cts|grt|route|finish|all' \
		'make gui GUI_STAGE=<orfs_stage>' \
		'make gui-synth|gui-floorplan|gui-place|gui-cts|gui-grt|gui-route|gui-final' \
		'make metrics-gather' \
		'make autotuner-sweep|autotuner-tune AUTOTUNER_DESIGN=pe'

check-rtl-sources:
	@test -f "$(RTL_FILELIST)" || { echo "RTL filelist not found: $(RTL_FILELIST)"; exit 1; }
	@test -n "$(strip $(RTL_SOURCES))" || { echo "RTL filelist is empty: $(RTL_FILELIST)"; exit 1; }
	@for src in $(RTL_SOURCES); do \
		test -f "$$src" || { echo "RTL source file not found: $$src"; exit 1; }; \
	done

check-sources: check-rtl-sources
	@for src in $(SIM_DIR)/openroad_clkgate.sv $(SIM_DIR)/sram_sp_64x64.sv; do \
		test -f "$$src" || { echo "Simulation source file not found: $$src"; exit 1; }; \
	done

check-sim-tools: check-sources
	@test -n "$(COCOTB_CONFIG)" || { echo 'cocotb-config not found; activate the project venv and install cocotb'; exit 1; }
	@test -n "$(VERILATOR)" || { echo 'verilator not found in PATH'; exit 1; }

check-lint-tools: check-sources
	@test -n "$(VERILATOR)" || { echo 'verilator not found in PATH'; exit 1; }

COCOTB_GOALS := sim test test-all test-% make-% regression

ifneq ($(filter $(COCOTB_GOALS),$(MAKECMDGOALS)),)
ifneq ($(strip $(COCOTB_CONFIG)),)
COCOTB_MAKEFILES := $(shell "$(COCOTB_CONFIG)" --makefiles)
include $(COCOTB_MAKEFILES)/Makefile.sim
else
.PHONY: sim
sim: check-sim-tools
endif
endif

TEST_TOPS := apb_cdc buf_sram ctrl_fsm host_mem_bridge pe res_sram systolic_array sys_top

test: check-sim-tools sim

test-all: check-sim-tools
	JOBS=$(JOBS) TEST_TOPS="$(TEST_TOPS)" ./scripts/run_all_tests.sh

test-%: check-sim-tools
	$(MAKE) --no-print-directory test TOPLEVEL=$* MODULE=test_$*

make-%: test-%

lint: check-lint-tools
	verilator --lint-only --timing -Wno-fatal --top-module $(TOPLEVEL) $(VERILOG_SOURCES)

lint-all: check-lint-tools
	@set -eu; for top in $(TEST_TOPS); do \
		echo "== $$top =="; \
		verilator --lint-only --timing -Wno-fatal --top-module $$top $(SIM_RTL_SOURCES) $(SIM_DIR)/openroad_clkgate.sv $(SIM_DIR)/sram_sp_64x64.sv; \
	done

check-orfs: check-rtl-sources
	@test -f "$(ORFS_FLOW)/Makefile" || { echo "ORFS Makefile not found: $(ORFS_FLOW)/Makefile"; exit 1; }
	@test -f "$(DESIGN_CONFIG)" || { echo "Design config not found: $(DESIGN_CONFIG)"; exit 1; }

synth floorplan place cts grt route finish all: check-orfs
	@mkdir -p "$(ORFS_RESULTS_DIR)"
	$(ORFS_MAKE) $@

gui: check-orfs
	@test -n "$(GUI_STAGE)" || { echo 'Set GUI_STAGE to an ORFS stage, e.g. GUI_STAGE=3_1_place_gp_skip_io'; exit 2; }
	$(ORFS_MAKE) gui_$(GUI_STAGE)

gui-synth gui-floorplan gui-place gui-cts gui-grt gui-route gui-final: check-orfs
	$(ORFS_MAKE) gui_$(patsubst gui-%,%,$@)

metrics-gather: check-orfs
	@test -n "$(METRICS_RUN_DIR)" -a -d "$(METRICS_RUN_DIR)" || { \
		echo "No ORFS run directory found under $(abspath $(WORK_HOME))/results/$(PLATFORM)"; \
		echo 'Set METRICS_RUN_DIR explicitly when the run is stored elsewhere'; exit 1; }
	@echo "Metrics source: $(METRICS_RUN_DIR)"
	@echo "Metrics design: $(METRICS_DESIGN)"
	@python "$(ROOT)/scripts/extract_metrics.py" --run-dir "$(METRICS_RUN_DIR)" $(METRICS_LIB_ARGS) --output "$(METRICS_OUTPUT_DIR)"

check-autotuner:
	@test -f "$(ORFS_FLOW)/Makefile" || { echo "ORFS Makefile not found: $(ORFS_FLOW)/Makefile"; exit 1; }
	@test -x "$(AUTOTUNER_PYTHON)" || { echo "AutoTuner Python not found: $(AUTOTUNER_PYTHON)"; exit 1; }
	@test -f "$(AUTOTUNER_CONFIG)" || { echo "AutoTuner JSON not found: $(AUTOTUNER_CONFIG)"; exit 1; }
	@test -f "$(AUTOTUNER_VARIABLES)" || { echo "AutoTuner YAML not found: $(AUTOTUNER_VARIABLES)"; exit 1; }
	@test -f "$(AUTOTUNER_DESIGN_CONFIG)" || { echo "ORFS design config not found: $(AUTOTUNER_DESIGN_CONFIG)"; exit 1; }
	@"$(AUTOTUNER_PYTHON)" -c 'import autotuner.distributed'

autotuner-run: check-autotuner
	@test -n "$(AUTOTUNER_MODE)" || { echo 'Use autotuner-sweep or autotuner-tune'; exit 2; }
	cd "$(AUTOTUNER_DIR)" && "$(AUTOTUNER_PYTHON)" -m autotuner.distributed \
		--design "$(AUTOTUNER_DESIGN)" \
		--platform "$(AUTOTUNER_PLATFORM)" \
		--config "$(AUTOTUNER_CONFIG)" \
		--design-config "$(AUTOTUNER_DESIGN_CONFIG)" \
		--variables-file "$(AUTOTUNER_VARIABLES)" \
		--work-dir "$(AUTOTUNER_WORK_HOME)" \
		--experiment "$(AUTOTUNER_EXPERIMENT)" \
		--jobs "$(AUTOTUNER_JOBS)" \
		--openroad_threads "$(AUTOTUNER_THREADS)" \
		--stop_stage "$(AUTOTUNER_STOP_STAGE)" \
		$(AUTOTUNER_MODE) $(AUTOTUNER_EXTRA_ARGS)

autotuner-sweep: AUTOTUNER_MODE := sweep
autotuner-sweep: autotuner-run

autotuner-tune: AUTOTUNER_MODE := tune
autotuner-tune: autotuner-run

clean::
	@rm -rf "$(BUILD_DIR)/sim" "$(BUILD_DIR)/test-logs"
	@find "$(SIM_DIR)" -type d -name __pycache__ -prune -print0 | xargs -0 -r -P 4 rm -rf

clean-orfs: check-orfs
	$(ORFS_MAKE) clean_all
