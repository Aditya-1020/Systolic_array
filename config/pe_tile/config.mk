# 4x4 pes as a macro for array_top, locked (make check-freeze)
HERE := $(abspath $(dir $(lastword $(MAKEFILE_LIST))))
ROOT := $(abspath $(HERE)/../..)
include $(HERE)/../common.mk

export DESIGN_NAME = pe_tile
export VERILOG_FILES := $(addprefix $(ROOT)/,$(shell sed 's/#.*//' $(ROOT)/rtl/pe_tile.f))
export SDC_FILE = $(HERE)/constraint.sdc
export PD_BASELINE = p740-c714

# keeps fa_n's polarity
export POST_SYNTH_TCL = $(HERE)/synth.tcl
# base on rvt, variants reuse its netlist with lvt
ifeq ($(or $(FLOW_VARIANT),base),base)
export ASAP7_USE_VT = RVT
else
export ASAP7_USE_VT = RVT LVT
BASE_NETLIST := $(WORK_HOME)/results/$(PLATFORM)/$(DESIGN_NAME)/base/1_2_yosys.v
export SYNTH_NETLIST_FILES = $(BASE_NETLIST)
# resynth base when rtl changes
$(BASE_NETLIST): $(VERILOG_FILES) $(ADDER_MAP_FILE)
	flock $(WORK_HOME)/.pe_tile_base_synth.lock env -i HOME=$(HOME) PATH=/usr/bin:/bin make --no-print-directory \
	  -f $(PD)/Makefile synth DESIGN_CONFIG=$(HERE)/config.mk PROJECT=$(PROJECT) WORK_HOME=$(WORK_HOME) FLOW_VARIANT=base
endif

# base at 800 makes the shared netlist, the tile closes at 740
ifeq ($(or $(FLOW_VARIANT),base),base)
export CLOCK_PERIOD_PS = 800
else
export CLOCK_PERIOD_PS = 740
endif

# die from cell area and util
export CELL_AREA ?= 1021
# 92: die 1210 -> 1186 um2
export TARGET_UTIL ?= 92
export TARGET_ASPECT ?= 0.6617
export DIE_MARGIN ?= 0.5
ifeq ($(CORE_UTILIZATION),)
fp := $(shell awk -v a=$(CELL_AREA) -v u=$(TARGET_UTIL) -v k=$(TARGET_ASPECT) -v m=$(DIE_MARGIN) 'BEGIN { \
  core = a * 100 / u * 1e6; M = int(m * 1000 + 0.5); \
  x = int((M + 53) / 54) * 54; y = int((M + 269) / 270) * 270; \
  r = 2 * int(sqrt(core * k) / 540 + 0.5); n = int(core / (r * 270) / 54); \
  if (n * 54 * r * 270 < core) n++; \
  print x / 1000, y / 1000, (x + 54 * n) / 1000, (y + 270 * r) / 1000, (2 * x + 54 * n) / 1000, (2 * y + 270 * r) / 1000 }')
export CORE_AREA = $(wordlist 1,4,$(fp))
export DIE_AREA = 0 0 $(wordlist 5,6,$(fp))
else
export CORE_ASPECT_RATIO ?= 0.67
export CORE_MARGIN ?= $(DIE_MARGIN)
endif
export PLACE_DENSITY_LB_ADDON = 0.25

export IO_CONSTRAINTS = $(HERE)/io.tcl
export PIN_SPACING_TRACKS = 3
# orfs unsets these before floorplan
export PIN_LAYERS = $(IO_PLACER_H) $(IO_PLACER_V)
# neighbour ports for sta
export PD_DESIGN_TCL = $(HERE)/pd.tcl

export PDN_TCL = $(HERE)/pdn.tcl
# deck-clean pdn vias
export POST_PDN_TCL = $(ASAP7_FIX)/pdn_vias.tcl
# array_top's m6 pitch
export PD_IR_STRAP_PITCH = 68
# from sim/run.py systolic_array --waves
export PD_ACTIVITY_VCD = $(ROOT)/build/sim/systolic_array/dump.vcd
export PD_ACTIVITY_SCOPE = systolic_array/g_tr[3]/g_tc[0]/u_tile

# m6 up is array_top's
export MAX_ROUTING_LAYER = M5
