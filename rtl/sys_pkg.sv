`default_nettype none
package sys_pkg;
    localparam int p_N = 8;
    localparam int p_DW = 8;
    localparam int p_ACC_W = 19;

    localparam int p_pe_hop = 6;
    localparam int p_pe_depth = 6;
    localparam int p_total_lat = p_pe_hop * (2*p_N - 1) + (p_pe_depth - p_pe_hop);

    localparam int p_beat_w = 64;
    localparam int p_sram_rd_lat = 1;

    localparam int p_wbuf_depth = 64;
    localparam int p_abuf_depth = 64;
    localparam int p_rbuf_depth = 64;
    localparam int p_res_banks = p_N / 2;
    localparam int p_res_w = 32;

    localparam int p_max_rows = 64;
    localparam int p_wtile_words = p_N;

    localparam int p_apb_addr_w = 16;
    localparam int p_apb_data_w = 32;
    localparam int p_apb_strb_w = p_apb_data_w / 8;

    localparam logic [p_apb_addr_w-1:0] p_csr_base = 16'h0000;
    localparam logic [p_apb_addr_w-1:0] p_wbuf_base = 16'h1000;
    localparam logic [p_apb_addr_w-1:0] p_abuf_base = 16'h2000;
    localparam logic [p_apb_addr_w-1:0] p_rbuf_base = 16'h3000;
endpackage
`default_nettype wire
