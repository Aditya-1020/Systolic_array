export DESIGN_NICKNAME = systolic_array
export DESIGN_NAME = sys_top
export PLATFORM = sky130hd

SRC_DIR := $(abspath $(dir $(lastword $(MAKEFILE_LIST)))/../../..)

FAKERAM_PLATFORM := $(if $(filter sky130hd,$(PLATFORM)),sky130,$(PLATFORM))
FAKERAM_DIR := $(SRC_DIR)/fakeram/$(FAKERAM_PLATFORM)

PROJECT_RTL_FILELIST := $(SRC_DIR)/files.f
ifeq ($(wildcard $(PROJECT_RTL_FILELIST)),)
$(error RTL filelist not found: $(PROJECT_RTL_FILELIST))
endif

RTL_NAMES := $(strip $(shell sed -e 's/[[:space:]]*#.*$$//' -e '/^[[:space:]]*$$/d' "$(PROJECT_RTL_FILELIST)"))
ifeq ($(strip $(RTL_NAMES)),)
$(error RTL filelist is empty: $(PROJECT_RTL_FILELIST))
endif

export VERILOG_FILES := $(addprefix $(SRC_DIR)/,$(RTL_NAMES))
_MISSING_RTL := $(filter-out $(wildcard $(VERILOG_FILES)),$(VERILOG_FILES))
ifneq ($(_MISSING_RTL),)
$(error Missing RTL source(s): $(_MISSING_RTL))
endif

export ADDITIONAL_LEFS := $(sort $(wildcard $(FAKERAM_DIR)/*/*.lef))
export ADDITIONAL_LIBS := $(sort $(wildcard $(FAKERAM_DIR)/*/*.lib))
export VERILOG_FILES_BLACKBOX := $(sort $(wildcard $(FAKERAM_DIR)/*/*.bb.v))
ifeq ($(strip $(ADDITIONAL_LEFS)),)
$(error No SRAM LEF files found under $(FAKERAM_DIR))
endif
ifeq ($(strip $(ADDITIONAL_LIBS)),)
$(error No SRAM Liberty files found under $(FAKERAM_DIR))
endif
ifeq ($(strip $(VERILOG_FILES_BLACKBOX)),)
$(error No SRAM black-box Verilog files found under $(FAKERAM_DIR))
endif

# Active project constraint file. Do not point at files under old/.
export SDC_FILE := $(SRC_DIR)/constraints/constraints.sdc
ifeq ($(wildcard $(SDC_FILE)),)
$(error SDC file not found: $(SDC_FILE))
endif

# export IO_CONSTRAINTS = 
export PLACE_PINS_ARGS = -min_distance 10 -min_distance_in_tracks

export SYNTH_HDL_FRONTEND := slang
export ABC_AREA := 0
# export SWAP_ARITH_OPERATORS := 1

# Floorplan.
export CORE_UTILIZATION ?= 65
export CORE_ASPECT_RATIO ?= 0.90
export CORE_MARGIN ?= 2

# Placement.
export GPL_TIMING_DRIVEN := 1

# Hierarchical flow.
export OPENROAD_HIERARCHICAL := 1
