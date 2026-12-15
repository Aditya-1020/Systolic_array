export PLATFORM = asap7
export CORNER = WC
export CORNERS = WC BC
export WC_LIB_FILES = $(WC_NLDM_LIB_FILES) $(ADDITIONAL_LIBS:_$(CORNER).lib=_WC.lib)
export BC_LIB_FILES = $(BC_NLDM_LIB_FILES) $(ADDITIONAL_LIBS:_$(CORNER).lib=_BC.lib)

export ABC_CLOCK_PERIOD_IN_PS = $(CLOCK_PERIOD_PS)

# asap7 drc fixes override platform
ASAP7_FIX := $(abspath $(dir $(lastword $(MAKEFILE_LIST))))/asap7
override export TECH_LEF = $(ASAP7_FIX)/asap7_tech.lef
override export DONT_USE_CELLS = *x1p*_ASAP7* *xp*_ASAP7* SDF* ICG* AND3x1_ASAP7* OR3x1_ASAP7* AOI21x1_ASAP7* OAI21x1_ASAP7* AOI211x1_ASAP7* DFFHQx4_ASAP7*
export ADDER_MAP_FILE = $(ASAP7_FIX)/adders.v
export SYNTH_BLACKBOXES = fa_n

export PRE_FLOORPLAN_TCL = $(ASAP7_FIX)/rows.tcl
# M4 line ends and V1 pairs the router is patched after detailed route
export POST_DETAIL_ROUTE_TCL = $(ASAP7_FIX)/route_fix.tcl
# signoff waives klayout markers
export PD_DRC_WAIVED_CELLS = DFFHQN*_ASAP7_75t_*

export SYNTH_HDL_FRONTEND = slang
export PD_ACTIVITY_CLOCK_PS = 10000
export VERILOG_DEFINES += -DOPENROAD_CLKGATE
# ARRAY_TILE x ARRAY_TILE pes a tile: pe_tile and array_top agree
export ARRAY_TILE = 4
export VERILOG_DEFINES += -DARRAY_TILE=$(ARRAY_TILE)
