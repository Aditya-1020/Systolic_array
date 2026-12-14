`default_nettype none
module systolic_array import array_pkg::*; (
    input logic i_clk,
    input logic i_w_load,
    input logic i_w_sel,
    input logic [p_row_w-1:0] i_w_data,
    input logic i_a_advance,
    input logic i_a_sel,
    input logic [p_row_w-1:0] i_a_data,
    output logic [p_N*p_ACC_W-1:0] o_c_data
);

localparam int N = p_N;
localparam int T = p_tile;
localparam int NT = p_N / p_tile;
localparam int DW = p_DW;
localparam int ACC_W = p_ACC_W;

logic clk_w0, clk_w1, clk_adv;

OPENROAD_CLKGATE u_cg_w0 (.CK(i_clk), .E(i_w_load & ~i_w_sel), .GCK(clk_w0));
OPENROAD_CLKGATE u_cg_w1 (.CK(i_clk), .E(i_w_load & i_w_sel), .GCK(clk_w1));
OPENROAD_CLKGATE u_cg_adv (.CK(i_clk), .E(i_a_advance), .GCK(clk_adv));

// row r enters r advances late, its a one more: the pes take a_sel an advance ahead of a (pe o_a_sel)
logic [N*DW-1:0] a_skewed;
logic [N-1:0] sel_skewed;

for (genvar r = 0; r < N; r++) begin : g_skew
    delay_line #(.W(1), .DEPTH(r)) u_sel_dly (
        .i_clk(clk_adv),
        .i_d(i_a_sel),
        .o_q(sel_skewed[r])
    );
    delay_line #(.W(DW), .DEPTH(r + 1)) u_a_dly (
        .i_clk(clk_adv),
        .i_d(i_a_data[r*DW +: DW]),
        .o_q(a_skewed[r*DW +: DW])
    );
end

logic [T*DW-1:0] a_out [NT][NT] /* verilator split_var */;
logic [T-1:0] sel_out [NT][NT] /* verilator split_var */;
psum_link_t [T-1:0] p_out [NT][NT] /* verilator split_var */;
logic [T*DW-1:0] w_out [NT][NT] /* verilator split_var */;
psum_link_t [N-1:0] c_bottom;

for (genvar tr = 0; tr < NT; tr++) begin : g_tr
    for (genvar tc = 0; tc < NT; tc++) begin : g_tc
        logic [T*DW-1:0] a_in, w_in;
        logic [T-1:0] sel_in;
        psum_link_t [T-1:0] p_in;

        if (tc == 0) begin : g_a_edge
            assign a_in = a_skewed[tr*T*DW +: T*DW];
            assign sel_in = sel_skewed[tr*T +: T];
        end else begin : g_a
            assign a_in = a_out[tr][tc-1];
            assign sel_in = sel_out[tr][tc-1];
        end

        if (tr == 0) begin : g_p_edge
            assign p_in = '0;
        end else begin : g_p
            assign p_in = p_out[tr-1][tc];
        end

        if (tr == NT - 1) begin : g_w_edge
            assign w_in = i_w_data[tc*T*DW +: T*DW];
        end else begin : g_w
            assign w_in = w_out[tr+1][tc];
        end

        pe_tile u_tile (
            .i_clk_w0(clk_w0),
            .i_clk_w1(clk_w1),
            .i_clk_adv(clk_adv),
            .i_w_sel(i_w_sel),
            .i_a_left(a_in),
            .i_a_sel_left(sel_in),
            .o_a_right(a_out[tr][tc]),
            .o_a_sel_right(sel_out[tr][tc]),
            .i_psum_top(p_in),
            .o_psum_bottom(p_out[tr][tc]),
            .i_w_bottom(w_in),
            .o_w_top(w_out[tr][tc])
        );
    end
end

for (genvar tc = 0; tc < NT; tc++) begin : g_bottom
    assign c_bottom[tc*T +: T] = p_out[NT-1][tc];
end

// column c: s + c, registered, then N-1-c more advances so a row's results line up
for (genvar c = 0; c < N; c++) begin : g_deskew
    delay_line #(.W(ACC_W), .DEPTH(N - c)) u_dly (
        .i_clk(clk_adv),
        .i_d(c_bottom[c].s + {c_bottom[c].c, 2'b00}),
        .o_q(o_c_data[c*ACC_W +: ACC_W])
    );
end

if (N % T != 0) begin : g_bad_tile
    $error("systolic_array: p_N (%0d) must be a multiple of p_tile (%0d)", N, T);
end

endmodule
`default_nettype wire
