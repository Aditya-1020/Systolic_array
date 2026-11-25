
set PCLK_PERIOD 10.000
set CCLK_PERIOD 5.000

create_clock -name pclk -period $PCLK_PERIOD [get_ports i_pclk]
create_clock -name cclk -period $CCLK_PERIOD [get_ports i_cclk]

set_clock_groups -asynchronous \
    -group [get_clocks pclk] \
    -group [get_clocks cclk]

set_false_path -from [get_ports i_rstn]

set_input_delay -clock pclk -max 2.000 [get_ports {
    s_apb_psel
    s_apb_penable
    s_apb_pwrite
    s_apb_paddr*
    s_apb_pwdata*
    s_apb_pstrb*
}]

set_input_delay -clock pclk -min 0.200 [get_ports {
    s_apb_psel
    s_apb_penable
    s_apb_pwrite
    s_apb_paddr*
    s_apb_pwdata*
    s_apb_pstrb*
}]

set_output_delay -clock pclk -max 2.000 [get_ports {
    s_apb_pready
    s_apb_prdata*
    s_apb_pslverr
}]

set_output_delay -clock pclk -min 0.200 [get_ports {
    s_apb_pready
    s_apb_prdata*
    s_apb_pslverr
}]

set_output_delay -clock cclk -max 2.000 [get_ports o_irq]
set_output_delay -clock cclk -min 0.200 [get_ports o_irq]
