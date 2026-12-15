# 4x4 pe_tile macros, 16 srams, std cells
HERE := $(abspath $(dir $(lastword $(MAKEFILE_LIST))))
ROOT := $(abspath $(HERE)/../..)
include $(HERE)/../common.mk

export DESIGN_NAME = array_top
FAKERAM := $(ROOT)/fakeram/asap7
export VERILOG_FILES := $(addprefix $(ROOT)/,$(shell sed 's/#.*//' $(ROOT)/rtl/files.f)) $(FAKERAM)/sram_sp_64x64.bb.v
# pe_tile as a black box
export VERILOG_DEFINES += -DPE_TILE_BLACKBOX
export SDC_FILE = $(HERE)/constraint.sdc

# one clock, requant's multiply sets it (1700 failed grt by 24 ps)
export CLOCK_PERIOD_PS = 1800
# bc hold sat at 0 after grt
export HOLD_SLACK_MARGIN = 10

# released pe_tile, p740-c714's recipe at 740 ps
export TILE_VARIANT ?= final_pe_tile
TILE = $(WORK_HOME)/release/pe_tile/$(TILE_VARIANT)
export ADDITIONAL_LEFS = $(FAKERAM)/sram_sp_64x64.lef $(TILE)/pe_tile.lef
# tile lib: timing only, no power
export ADDITIONAL_LIBS = $(FAKERAM)/sram_sp_64x64.lib $(TILE)/pe_tile_$(CORNER).lib
export ADDITIONAL_GDS = $(TILE)/6_final.gds
# fakeram is lef only
export GDS_ALLOW_EMPTY = sram_sp_64x64

# left sram column just fits
export CORE_UTILIZATION = 55
export CORE_ASPECT_RATIO = 1
export CORE_MARGIN = 2
export MACRO_PLACEMENT_TCL = $(HERE)/macro_placement.tcl
# um between tiles
export TILE_CHANNEL = 6
# um around macros
export MACRO_PLACE_HALO = 2 2
export MACRO_ROWS_HALO_X = $(word 1,$(MACRO_PLACE_HALO))
export MACRO_ROWS_HALO_Y = $(word 2,$(MACRO_PLACE_HALO))
export PLACE_PINS_ARGS = -min_distance 10 -min_distance_in_tracks

export PDN_TCL = $(HERE)/pdn.tcl
# from sim/run.py array_top --waves
export PD_ACTIVITY_VCD = $(ROOT)/build/sim/array_top/dump.vcd
export PD_ACTIVITY_SCOPE = array_top

# 16 threads ran out of ram
export NUM_CORES = 8
