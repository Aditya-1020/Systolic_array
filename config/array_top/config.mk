# the accelerator, pe_tile hardened as a macro. from pd/:
#   make finish generate_abstract [FLOW_VARIANT=t1]    tile lef and liberty
#   make DESIGN=array_top place [TILE_VARIANT=t1]      array on that tile (default base)
# the tile's liberty is WC only and has no power: time at WC, power leaves out the tiles
HERE := $(abspath $(dir $(lastword $(MAKEFILE_LIST))))
ROOT := $(abspath $(HERE)/../..)
include $(HERE)/../common.mk

export DESIGN_NAME = array_top
FAKERAM := $(ROOT)/fakeram/asap7
export VERILOG_FILES := $(addprefix $(ROOT)/,$(shell sed 's/#.*//' $(ROOT)/rtl/files.f)) $(FAKERAM)/sram_sp_64x64.bb.v
export ARRAY_TILE = 4
# pe_tile is a black box, the macro stands in
export VERILOG_DEFINES += -DPE_TILE_BLACKBOX -DARRAY_TILE=$(ARRAY_TILE)
export SDC_FILE = $(HERE)/constraint.sdc

# tile from pe_tile's TILE_VARIANT run, and the srams
export TILE_VARIANT ?= base
TILE = $(WORK_HOME)/results/asap7/pe_tile/$(TILE_VARIANT)
export ADDITIONAL_LEFS = $(FAKERAM)/sram_sp_64x64.lef $(TILE)/pe_tile.lef
export ADDITIONAL_LIBS = $(FAKERAM)/sram_sp_64x64.lib $(TILE)/pe_tile_typ.lib
export ADDITIONAL_GDS = $(TILE)/6_final.gds

# the macros take most of the core
export CORE_UTILIZATION = 45
export CORE_ASPECT_RATIO = 1
export CORE_MARGIN = 2
export PLACE_PINS_ARGS = -min_distance 10 -min_distance_in_tracks

export MACRO_PLACEMENT_TCL = $(HERE)/macro_placement.tcl
# um between tiles: straight tile-to-tile wires and halos
export TILE_CHANNEL = 6
export MACRO_PLACE_HALO = 2 2
export PDN_TCL = $(HERE)/pdn.tcl

# activity: sim/run.py array_top --waves
export ACTIVITY_VCD = $(ROOT)/build/sim/array_top/dump.vcd
export ACTIVITY_CLOCK_PS = 10000
