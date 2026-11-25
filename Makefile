.DEFAULT_GOAL := help

ROOT := $(abspath $(dir $(lastword $(MAKEFILE_LIST))))
BUILD_DIR ?= $(ROOT)/build
SIM_DIR := $(ROOT)/sim
TB_DIR := $(SIM_DIR)/tb

ORFS_FLOW ?= $(HOME)/eda/orfs-nix/OpenROAD-flow-scripts/flow
DESIGN_CONFIG ?= $(ROOT)/config/orfs_config/sys_top/orfs.mk
PLATFORM ?= sky130hd
FLOW_VARIANT ?= baseline
WORK_HOME ?= $(BUILD_DIR)/orfs

ORFS_DESIGN_NICKNAME ?= $(shell sed -nE 's/^[[:space:]]*(export[[:space:]]+)?DESIGN_NICKNAME[[:space:]]*[:+?]?=[[:space:]]*([^[:space:]#]+).*/\2/p' "$(DESIGN_CONFIG)" | head -n 1)

ifeq ($(strip $(ORFS_DESIGN_NICKNAME)),)
$(error Could not determine DESIGN_NICKNAME from $(DESIGN_CONFIG))
endif

ORFS_RESULTS_DIR := $(abspath $(WORK_HOME))/results/$(PLATFORM)/$(ORFS_DESIGN_NICKNAME)/$(FLOW_VARIANT)

ORFS_MAKE = $(MAKE) --no-print-directory -C "$(ORFS_FLOW)" DESIGN_CONFIG="$(abspath $(DESIGN_CONFIG))" PLATFORM="$(PLATFORM)" FLOW_VARIANT="$(FLOW_VARIANT)" WORK_HOME="$(abspath $(WORK_HOME))"

RTL_FILELIST ?= $(ROOT)/files.f
ARRAY_PKG_FILELIST ?= $(ROOT)/array_pkg/files.f
read_filelist = $(shell sed -e 's/[[:space:]]*#.*//' -e '/^[[:space:]]*$$/d' "$(1)")
resolve_source = $(if $(filter /%,$(1)),$(1),$(ROOT)/$(1))
RTL_ENTRIES := $(call read_filelist,$(RTL_FILELIST))
RTL_SOURCES := $(foreach src,$(RTL_ENTRIES),$(call resolve_source,$(src)))
SIM_RTL_SOURCES := $(filter-out $(ROOT)/rtl/macro_blackboxes.sv,$(RTL_SOURCES))
ARRAY_PKG_ENTRIES := $(call read_filelist,$(ARRAY_PKG_FILELIST))
ARRAY_PKG_SOURCES := $(foreach src,$(ARRAY_PKG_ENTRIES),$(call resolve_source,$(src)))
SIM_ARRAY_PKG_SOURCES := $(filter-out $(ROOT)/array_pkg/macro_blackboxes.sv,$(ARRAY_PKG_SOURCES))

SIM ?= verilator
TOPLEVEL_LANG ?= verilog
TOPLEVEL ?= sys_top
MODULE ?= test_$(TOPLEVEL)
JOBS ?= $(shell nproc 2>/dev/null || echo 4)
TRACE ?= 0
PKG ?= rtl

COCOTB_CONFIG := $(shell command -v cocotb-config 2>/dev/null)
VERILATOR := $(shell command -v verilator 2>/dev/null)

ifeq ($(TOPLEVEL),array_top)
PKG := array_pkg
endif

ifdef NETLIST
TOPLEVEL := sys_top
MODULE := test_sys_top
PKG := rtl
GL_TAG ?= gate
VERILOG_SOURCES := $(SIM_DIR)/cells_clkgate_sim.v $(NETLIST) $(CELL_LIBS) $(SIM_DIR)/fakeram_sim.v
SIM_BUILD := $(BUILD_DIR)/sim/gl_$(GL_TAG)
COCOTB_RESULTS_FILE := $(BUILD_DIR)/sim/results_gl_$(GL_TAG).xml
COMPILE_ARGS += --timing -Wno-fatal -DFUNCTIONAL
else ifeq ($(PKG),array_pkg)
VERILOG_SOURCES := $(SIM_ARRAY_PKG_SOURCES) $(SIM_DIR)/openroad_clkgate.sv $(SIM_DIR)/sram_sp_64x64.sv
SIM_BUILD := $(BUILD_DIR)/sim/array_pkg/$(TOPLEVEL)
COCOTB_RESULTS_FILE := $(BUILD_DIR)/sim/array_pkg/results_$(TOPLEVEL).xml
COMPILE_ARGS += --timing -Wno-fatal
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

TEST_TOPS := apb_cdc buf_sram ctrl_fsm host_mem_bridge pe res_sram systolic_array sys_top
ARRAY_PKG_TOPS := array_top
COCOTB_GOALS := sim test $(addprefix test-,$(TEST_TOPS)) $(addprefix make-,$(TEST_TOPS))

.PHONY: help check-sim-tools check-lint-tools check-rtl-sources check-array-pkg-sources check-sources check-orfs
.PHONY: test test-all test-array-pkg lint lint-all clean clean-orfs
.PHONY: synth floorplan place cts grt route finish all gui
.PHONY: gui-synth gui-floorplan gui-place gui-cts gui-grt gui-route gui-final
.PHONY: metrics-gather check-autotuner autotuner-run autotuner-sweep autotuner-tune
.PHONY: sta sta-check

help:
	@printf '%s\n' \
		'make test [TOPLEVEL=sys_top] [MODULE=test_sys_top]' \
		'make test-all' \
		'make test-pe | test-systolic_array | test-sys_top' \
		'make test-array-pkg | test-array_top' \
		'make lint [TOPLEVEL=sys_top]' \
		'make clean' \
		'make synth|floorplan|place|cts|grt|route|finish|all' \
		'make gui GUI_STAGE=<orfs_stage>' \
		'make gui-synth|gui-floorplan|gui-place|gui-cts|gui-grt|gui-route|gui-final' \
		'make sta [STA_STAGE=synth|place|grt|route] [STA_CORNERS="slow typ fast"]' \
		'make metrics-gather' \
		'make autotuner-sweep|autotuner-tune AUTOTUNER_DESIGN=pe'

check-rtl-sources:
	@test -f "$(RTL_FILELIST)" || { echo "RTL filelist not found: $(RTL_FILELIST)"; exit 1; }
	@test -n "$(strip $(RTL_SOURCES))" || { echo "RTL filelist is empty: $(RTL_FILELIST)"; exit 1; }
	@for src in $(RTL_SOURCES); do \
		test -f "$$src" || { echo "RTL source file not found: $$src"; exit 1; }; \
	done

check-array-pkg-sources:
	@test -f "$(ARRAY_PKG_FILELIST)" || { echo "array_pkg filelist not found: $(ARRAY_PKG_FILELIST)"; exit 1; }
	@test -n "$(strip $(ARRAY_PKG_SOURCES))" || { echo "array_pkg filelist is empty: $(ARRAY_PKG_FILELIST)"; exit 1; }
	@for src in $(ARRAY_PKG_SOURCES); do \
		test -f "$$src" || { echo "array_pkg source file not found: $$src"; exit 1; }; \
	done

ifeq ($(PKG),array_pkg)
check-sources: check-array-pkg-sources
else
check-sources: check-rtl-sources
endif
	@for src in $(SIM_DIR)/openroad_clkgate.sv $(SIM_DIR)/sram_sp_64x64.sv; do \
		test -f "$$src" || { echo "Simulation source file not found: $$src"; exit 1; }; \
	done

check-sim-tools: check-sources
	@test -n "$(COCOTB_CONFIG)" || { echo 'cocotb-config not found; activate the project venv and install cocotb'; exit 1; }
	@test -n "$(VERILATOR)" || { echo 'verilator not found in PATH'; exit 1; }

check-lint-tools: check-sources
	@test -n "$(VERILATOR)" || { echo 'verilator not found in PATH'; exit 1; }

ifneq ($(strip $(filter $(COCOTB_GOALS),$(MAKECMDGOALS))),)
ifneq ($(strip $(COCOTB_CONFIG)),)
COCOTB_MAKEFILES := $(shell "$(COCOTB_CONFIG)" --makefiles)
include $(COCOTB_MAKEFILES)/Makefile.sim
else
.PHONY: sim
sim: check-sim-tools
endif
endif

test: check-sim-tools sim

test-all: check-sim-tools
	JOBS=$(JOBS) TEST_TOPS="$(TEST_TOPS)" ./scripts/run_all_tests.sh

test-array-pkg:
	$(MAKE) --no-print-directory test TOPLEVEL=array_top MODULE=test_array_top PKG=array_pkg

test-array_top: test-array-pkg

test-%: check-sim-tools
	@case "$*" in array_top|array-pkg) $(MAKE) --no-print-directory test-array-pkg ;; \
	*) $(MAKE) --no-print-directory test TOPLEVEL=$* MODULE=test_$* ;; esac

make-%: test-%

lint: check-lint-tools
	verilator --lint-only --timing -Wno-fatal --top-module $(TOPLEVEL) $(VERILOG_SOURCES)

lint-all: check-lint-tools
	@set -eu; for top in $(TEST_TOPS); do \
		echo "== $$top =="; \
		verilator --lint-only --timing -Wno-fatal --top-module $$top $(SIM_RTL_SOURCES) $(SIM_DIR)/openroad_clkgate.sv $(SIM_DIR)/sram_sp_64x64.sv; \
	done
	@set -eu; for top in $(ARRAY_PKG_TOPS); do \
		echo "== array_pkg/$$top =="; \
		verilator --lint-only --timing -Wno-fatal --top-module $$top $(SIM_ARRAY_PKG_SOURCES) $(SIM_DIR)/openroad_clkgate.sv $(SIM_DIR)/sram_sp_64x64.sv; \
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

METRICS_RUN_DIR ?= $(ORFS_RESULTS_DIR)
METRICS_DESIGN ?= $(ORFS_DESIGN_NICKNAME)
METRICS_OUTPUT_DIR ?= $(abspath $(WORK_HOME))/reports/$(PLATFORM)/$(METRICS_DESIGN)/$(FLOW_VARIANT)/metrics
METRICS_LIBS ?= $(ORFS_FLOW)/platforms/$(PLATFORM)/lib/sky130_fd_sc_hd__tt_025C_1v80.lib
METRICS_LIB_ARGS = $(foreach lib,$(METRICS_LIBS),--lib "$(lib)")

metrics-gather: check-orfs
	@test -d "$(METRICS_RUN_DIR)" || { echo "Missing ORFS results directory: $(METRICS_RUN_DIR)"; exit 1; }
	@echo "Metrics source: $(METRICS_RUN_DIR)"
	@echo "Metrics design: $(METRICS_DESIGN)"
	@python "$(ROOT)/scripts/metrics/extract_metrics.py" --run-dir "$(METRICS_RUN_DIR)" $(METRICS_LIB_ARGS) --output "$(METRICS_OUTPUT_DIR)"

AUTOTUNER_DIR ?= $(abspath $(ORFS_FLOW)/../tools/AutoTuner)
AUTOTUNER_PYTHON ?= $(AUTOTUNER_DIR)/autotuner_env/bin/python
AUTOTUNER_DESIGN ?= pe
AUTOTUNER_PLATFORM ?= $(PLATFORM)
AUTOTUNER_CONFIG ?= $(ROOT)/config/orfs_config/$(AUTOTUNER_DESIGN)/autotuner.json
AUTOTUNER_VARIABLES ?= $(ROOT)/config/orfs_config/$(AUTOTUNER_DESIGN)/autotuner.yaml
AUTOTUNER_DESIGN_CONFIG ?= $(ROOT)/config/orfs_config/$(AUTOTUNER_DESIGN)/orfs.mk
AUTOTUNER_WORK_HOME ?= $(BUILD_DIR)/autotuner/$(AUTOTUNER_DESIGN)
AUTOTUNER_EXPERIMENT ?= $(AUTOTUNER_DESIGN)_experiment
AUTOTUNER_JOBS ?= 1
AUTOTUNER_THREADS ?= 4
AUTOTUNER_STOP_STAGE ?= place
AUTOTUNER_EXTRA_ARGS ?=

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

STA_STAGE ?= synth
STA_LABEL ?= $(STA_STAGE)
STA_CORNERS ?= slow typ fast

STA_SYNTH_ODB ?= $(ORFS_RESULTS_DIR)/1_synth.odb
STA_SYNTH_SDC ?= $(ORFS_RESULTS_DIR)/1_synth.sdc
STA_PLACE_ODB ?= $(ORFS_RESULTS_DIR)/3_place.odb
STA_PLACE_SDC ?= $(ORFS_RESULTS_DIR)/3_place.sdc
STA_GRT_ODB ?= $(ORFS_RESULTS_DIR)/5_1_grt.odb
STA_GRT_SDC ?= $(ORFS_RESULTS_DIR)/5_1_grt.sdc
STA_ROUTE_ODB ?= $(ORFS_RESULTS_DIR)/6_final.odb
STA_ROUTE_SDC ?= $(ORFS_RESULTS_DIR)/6_final.sdc
STA_ROUTE_SPEF ?= $(ORFS_RESULTS_DIR)/6_final.spef

STA_ODB_synth := $(STA_SYNTH_ODB)
STA_SDC_synth := $(STA_SYNTH_SDC)
STA_ODB_place := $(STA_PLACE_ODB)
STA_SDC_place := $(STA_PLACE_SDC)
STA_ODB_grt := $(STA_GRT_ODB)
STA_SDC_grt := $(STA_GRT_SDC)
STA_ODB_route := $(STA_ROUTE_ODB)
STA_SDC_route := $(STA_ROUTE_SDC)

STA_ODB ?= $(STA_ODB_$(STA_STAGE))
STA_SDC ?= $(STA_SDC_$(STA_STAGE))
STA_PARA_synth := none
STA_PARA_place := placement
STA_PARA_grt := global_route
STA_PARA_route := spef
STA_PARA ?= $(STA_PARA_$(STA_STAGE))
STA_FAKERAM_DIR ?= $(ROOT)/fakeram/$(if $(filter sky130hd,$(PLATFORM)),sky130,$(PLATFORM))
STA_SCRIPT := $(ROOT)/scripts/sta/corners.sh

STA_REPORT_DIR ?= $(BUILD_DIR)/sta-reports/$(PLATFORM)/corners

sta-check:
	@case "$(STA_STAGE)" in synth|place|grt|route) ;; *) echo "Invalid STA_STAGE: $(STA_STAGE)"; exit 1 ;; esac
	@test -n "$(STA_ODB)" || { echo "No ODB configured for $(STA_STAGE)"; exit 1; }
	@test -n "$(STA_SDC)" || { echo "No SDC configured for $(STA_STAGE)"; exit 1; }
	@test -f "$(STA_ODB)" || { echo "Missing ODB: $(STA_ODB)"; exit 1; }
	@test -f "$(STA_SDC)" || { echo "Missing SDC: $(STA_SDC)"; exit 1; }
	@test -f "$(STA_SCRIPT)" || { echo "STA runner not found: $(STA_SCRIPT)"; exit 1; }
	@test -f "$(ORFS_FLOW)/Makefile" || { echo "ORFS Makefile not found: $(ORFS_FLOW)/Makefile"; exit 1; }
	@case "$(STA_PARA)" in none|placement|global_route|spef) ;; *) echo "Invalid STA_PARA: $(STA_PARA)"; exit 1 ;; esac
	@if [ "$(STA_PARA)" = spef ]; then test -f "$(STA_ROUTE_SPEF)" || { echo "Missing SPEF: $(STA_ROUTE_SPEF)"; exit 1; }; fi

sta: sta-check
	@STA_REPORT_DIR="$(STA_REPORT_DIR)" \
	ORFS_FLOW="$(ORFS_FLOW)" \
	FAKERAM_DIR="$(STA_FAKERAM_DIR)" \
	CORNERS="$(STA_CORNERS)" \
	bash "$(STA_SCRIPT)" "$(STA_LABEL)" "$(STA_ODB)" "$(STA_SDC)" "$(STA_PARA)" \
	$(if $(filter spef,$(STA_PARA)),"$(STA_ROUTE_SPEF)")

clean::
	@rm -rf "$(BUILD_DIR)/sim" "$(BUILD_DIR)/test-logs"
	@find "$(SIM_DIR)" -type d -name __pycache__ -prune -print0 | xargs -0 -r -P 4 rm -rf

clean-orfs: check-orfs
	$(ORFS_MAKE) clean_all
