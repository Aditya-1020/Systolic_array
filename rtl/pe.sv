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

logic [p_DW-1:0] w0, w1, w;
psum_t mac_psum_n, psum_n;

always_ff @(posedge i_clk_w0) begin
    w0 <= i_w;
end

always_ff @(posedge i_clk_w1) begin
    w1 <= i_w;
end

assign o_w = i_w_sel ? w1 : w0;
assign w = o_a_sel ? w1 : w0;

mac_n u_mac (
    .i_a(i_a),
    .i_w(w),
    .i_psum(i_psum),
    .o_psum_n(mac_psum_n)
);

always_ff @(posedge i_clk_adv) begin
    o_a <= i_a;
    o_a_sel <= i_a_sel;
    psum_n <= mac_psum_n;
end

// held as the adders give it, inverted: asap7's flops hand it back true on QN
assign o_psum = ~psum_n;

if (p_booth_pp != 4) begin : g_unsupported
    $error("pe: mac_n needs 4 Booth partial products (p_DW = 7 or 8)");
end

endmodule
`default_nettype wire
