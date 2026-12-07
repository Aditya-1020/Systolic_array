# ARRAY_TILE x ARRAY_TILE pes, hardened as a macro for array_top
HERE := $(abspath $(dir $(lastword $(MAKEFILE_LIST))))
ROOT := $(abspath $(HERE)/../..)
include $(HERE)/../common.mk

export DESIGN_NAME = pe_tile
export VERILOG_FILES := $(addprefix $(ROOT)/,$(shell sed 's/#.*//' $(ROOT)/rtl/pe_tile.f))
export ARRAY_TILE = 4
export VERILOG_DEFINES += -DARRAY_TILE=$(ARRAY_TILE)
export SDC_FILE = $(HERE)/constraint.sdc
export IO_CONSTRAINTS = $(HERE)/io.tcl
# pins 3 tracks apart, 2 free for routing; PIN_LAYERS for io.tcl, ORFS drops IO_PLACER_H/V
export PIN_SPACING_TRACKS = 3
export PIN_LAYERS = $(IO_PLACER_H) $(IO_PLACER_V)
export PLACE_PINS_ARGS = -min_distance $(PIN_SPACING_TRACKS) -min_distance_in_tracks

# sweep 2026-12-07, WC at place (util, die um, wns ps):
#   75 39.4, 78 38.7, 81 38.0  only o_a_sel_right fails (-23), early clock fixes it
#   84 37.4 -0.8 (a_sel inputs), 87 36.7 -77.9, 90 36.2 -160.7
# 81: smallest die before the logic slows, 7% less area than 75
export CORE_UTILIZATION = 81
export PLACE_DENSITY_LB_ADDON = 0.25

# useful skew: their launch regs clock one buffer (~45 ps at WC) early (early_clock, helpers.tcl)
export EARLY_CLOCK_OUTPUTS = o_a_sel_right*

export PDN_TCL = $(HERE)/pdn.tcl
# array_top's M6 straps feed the tile every 4.32 um (68 tracks), pdnsim's supply points
export PDNSIM_STRAP_TRACK_PITCH = 68
# M6 and up are array_top's
export MAX_ROUTING_LAYER = M5

# activity for power and ir drop: sim/run.py systolic_array --waves, 10 ns clock
export ACTIVITY_VCD = $(ROOT)/build/sim/systolic_array/dump.vcd
export ACTIVITY_CLOCK_PS = 10000
