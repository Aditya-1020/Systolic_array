# the old name of config.mk: f90, f90m05 and f90m05v1 were built from it, report.py replays it
include $(dir $(lastword $(MAKEFILE_LIST)))config.mk
