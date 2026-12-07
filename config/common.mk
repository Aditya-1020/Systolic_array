# shared by every design here, read after pd/flow.mk and before the platform's config,
# so it overrides both (all variables: ORFS flow/scripts/variables.yaml)

export PLATFORM = asap7
# slow corner (SS, 0.63 V, 100 C): synth and every repair close there, check hold at BC too
export CORNER = WC

export CLOCK_PERIOD_PS = 900
# the sdcs use $PERIOD, ORFS can't read it from them
export ABC_CLOCK_PERIOD_IN_PS = $(CLOCK_PERIOD_PS)

export SYNTH_HDL_FRONTEND = slang
# OPENROAD_CLKGATE -> ICGx1, otherwise a wire
export VERILOG_DEFINES += -DOPENROAD_CLKGATE
