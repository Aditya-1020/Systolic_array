ROOT_DIR := $(abspath $(dir $(lastword $(MAKEFILE_LIST)))/../../..)

export DESIGN_NICKNAME = array_pkg
export DESIGN_NAME     = array_top
export PLATFORM        = asap7

# Paths anchored to repo root
PKG_DIR     := $(ROOT_DIR)/array_pkg
FAKERAM_DIR := $(ROOT_DIR)/fakeram/asap7

# RTL files from array_pkg/files.f (strips comments & blank lines)
RTL_FILES := $(shell grep -vE '^\s*(#|$$)' $(PKG_DIR)/files.f)
export VERILOG_FILES := $(addprefix $(ROOT_DIR)/,$(RTL_FILES))

# ASAP7 FakeRAM macro files
export VERILOG_FILES_BLACKBOX := $(FAKERAM_DIR)/sram_sp_64x64.v
export ADDITIONAL_LEFS        := $(FAKERAM_DIR)/sram_sp_64x64.lef
export ADDITIONAL_LIBS        := $(FAKERAM_DIR)/sram_sp_64x64.lib

export SDC_FILE := $(ROOT_DIR)/constraints/array_pkg.sdc

# Synthesis & Placement
export SYNTH_HDL_FRONTEND := slang
export ABC_AREA           := 0
export PLACE_PINS_ARGS    := -min_distance 10 -min_distance_in_tracks

export CORE_UTILIZATION   ?= 65
export CORE_ASPECT_RATIO  ?= 0.90
export CORE_MARGIN        ?= 2

export GPL_TIMING_DRIVEN     := 1
export OPENROAD_HIERARCHICAL := 1
# export MAX_ROUTING_LAYER     := M7
