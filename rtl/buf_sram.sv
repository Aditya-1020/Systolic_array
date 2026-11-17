`default_nettype none
module buf_sram #(
    parameter int p_DEPTH = 64
) (
    input logic i_clk,
    input logic i_busy,

    input logic i_core_re,
    input logic [$clog2(p_DEPTH)-1:0] i_core_addr,
    output wire [63:0] o_core_rdata,

    input logic i_host_en,
    input logic i_host_we,
    input logic [$clog2(p_DEPTH)-1:0] i_host_addr,
    input logic [63:0] i_host_wdata,
    input logic [63:0] i_host_wmask,
    output wire [63:0] o_host_rdata,
    output logic o_host_rvalid,

    output logic o_host_blocked,
    output logic o_core_blocked
);
localparam int l_AW = $clog2(p_DEPTH);

logic l_core_accept, l_host_accept;
logic l_macro_ce, l_macro_we;
logic [l_AW-1:0] l_macro_addr;
logic [63:0] l_macro_wdata;
logic [63:0] l_macro_wmask;

assign l_core_accept = i_core_re & i_busy;
assign l_host_accept = i_host_en & ~i_busy;
assign o_host_blocked = i_host_en & i_busy;
assign o_core_blocked = i_core_re & ~i_busy;

// core owns macro when busy accept host writes not alowed during it
assign l_macro_addr = i_busy ? i_core_addr : i_host_addr;
assign l_macro_ce = i_busy ? l_core_accept : l_host_accept;
assign l_macro_we = l_host_accept & i_host_we;
assign l_macro_wdata = i_host_wdata;
assign l_macro_wmask = i_host_wmask;

sram_wrap #(.DEPTH(p_DEPTH), .DATA_W(64)) u_sram (
    .i_clk(i_clk), .i_ce(l_macro_ce), .i_we(l_macro_we),
    .i_addr(l_macro_addr), .i_wdata(l_macro_wdata),
    .i_wmask(l_macro_wmask), .o_rdata(o_core_rdata)
);

assign o_host_rdata = o_core_rdata;
always_ff @(posedge i_clk) begin
    o_host_rvalid <= l_host_accept & ~i_host_we;
end

`ifndef SYNTHESIS
initial begin
    if (p_DEPTH != 64)
        $error("buf_sram: only p_DEPTH=64 is supported by sram_sp_64x64");
end
a_no_x_ctrl: assert property (@(posedge i_clk)
    !$isunknown({i_busy, i_core_re, i_host_en, i_host_we}))
    else $error("buf_sram: X/Z on access control");
a_core_ownership: assert property (@(posedge i_clk)
    i_core_re |-> i_busy)
    else $error("buf_sram: core read attempted without ownership");
`endif
endmodule
`default_nettype wire
