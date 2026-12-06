`default_nettype none
module sram_wrap #(
    parameter int DEPTH = array_pkg::p_sram_depth,
    parameter int DATA_W = array_pkg::p_row_w
) (
    input logic i_clk,
    input logic i_ce,
    input logic i_we,
    input logic [$clog2(DEPTH)-1:0] i_addr,
    input logic [DATA_W-1:0] i_wdata,
    output logic [DATA_W-1:0] o_rdata
);

localparam int MW = array_pkg::p_sram_w;

if (DEPTH == 64 && MW == 64 && DATA_W % MW == 0) begin : g_64x64
    for (genvar k = 0; k < DATA_W / MW; k++) begin : g_col
        sram_sp_64x64 u_mem (
            .clk(i_clk),
            .ce_in(i_ce),
            .we_in(i_we),
            .addr_in(i_addr),
            .wd_in(i_wdata[k*MW +: MW]),
            .w_mask_in('1),
            .rd_out(o_rdata[k*MW +: MW])
        );
    end
end else begin : g_unsupported
    $error("sram_wrap: no macro for DEPTH=%0d DATA_W=%0d", DEPTH, DATA_W);
end

endmodule
`default_nettype wire
