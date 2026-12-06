// weight stationary mac with 2 w banks
`default_nettype none
module pe import array_pkg::*; (
    input logic i_clk_w0,
    input logic i_clk_w1,
    input logic i_clk_adv,
    input logic i_w_sel,
    input logic [p_DW-1:0] i_w,
    output logic [p_DW-1:0] o_w,
    input logic [p_DW-1:0] i_a,
    input logic i_a_sel,
    input psum_t i_psum,
    output logic [p_DW-1:0] o_a,
    output logic o_a_sel,
    output psum_t o_psum
);

logic [p_DW-1:0] w0, w1;

always_ff @(posedge i_clk_w0) begin
    w0 <= i_w;
end

always_ff @(posedge i_clk_w1) begin
    w1 <= i_w;
end

assign o_w = i_w_sel ? w1 : w0;

always_ff @(posedge i_clk_adv) begin
    o_a <= i_a;
    o_a_sel <= i_a_sel;
    o_psum <= mac(i_a, i_a_sel ? w1 : w0, i_psum);
end

if (p_booth_pp != 4) begin : g_unsupported
    $error("pe: array_pkg::mac needs 4 Booth partial products (p_DW = 7 or 8)");
end

endmodule
`default_nettype wire
