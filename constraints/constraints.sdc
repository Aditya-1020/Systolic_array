
set PCLK_PERIOD 10.000
set CCLK_PERIOD 5.000

create_clock -name pclk -period $PCLK_PERIOD [get_ports i_pclk]
create_clock -name cclk -period $CCLK_PERIOD [get_ports i_cclk]

set_clock_groups -asynchronous -group [get_clocks pclk] -group [get_clocks cclk]

set_false_path -from [get_ports i_rstn]
