
SRC_DIR := $(abspath $(dir $(lastword $(MAKEFILE_LIST)))/../../..)

export DESIGN_NICKNAME = array_pkg
export DESIGN_NAME = array_top
export PLATFORM = sky130hd

FAKERAM_PLATFORM := $(if $(filter sky130hd,$(PLATFORM)),sky130,$(PLATFORM))
FAKERAM_DIR := $(SRC_DIR)/fakeram/$(FAKERAM_PLATFORM)
PROJECT_RTL_FILELIST := $(SRC_DIR)/array_pkg/files.f

RTL_NAMES := $(strip $(shell sed -e 's/[[:space:]]*#.q*$$//' -e '/^[[:space:]]*$$/d' "$(PROJECT_RTL_FILELIST)"))

export VERILOG_FILES := $(addprefix $(SRC_DIR)/,$(RTL_NAMES))
export VERILOG_FILES_BLACKBOX := $(sort $(wildcard $(FAKERAM_DIR)/*/*.bb.v))

export ADDITIONAL_LEFS := $(sort $(wildcard $(FAKERAM_DIR)/*/*.lef))
export ADDITIONAL_LIBS := $(sort $(wildcard $(FAKERAM_DIR)/*/*.lib))

export SDC_FILE := $(SRC_DIR)/constraints/array_pkg.sdc

export PLACE_PINS_ARGS = -min_distance 10 -min_distance_in_tracks

export SYNTH_HDL_FRONTEND := slang
export ABC_AREA := 0

export CORNERS = slow typ fast
export SLOW_LIB_FILES = $(PLATFORM_DIR)/lib/sky130_fd_sc_hd__ss_100C_1v60.lib $(ADDITIONAL_LIBS)
export TYP_LIB_FILES = $(LIB_FILES)
export FAST_LIB_FILES = $(PLATFORM_DIR)/lib/sky130_fd_sc_hd__ff_n40C_1v95.lib $(ADDITIONAL_LIBS)

export CORE_UTILIZATION ?= 65
export CORE_ASPECT_RATIO ?= 0.90
export CORE_MARGIN ?= 2

export GPL_TIMING_DRIVEN := 1
export OPENROAD_HIERARCHICAL := 1

export MAX_ROUTING_LAYER = met4
