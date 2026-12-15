// a * w + psum in carry-save, out inverted: booth rows into 4 csa levels of fa_n cells.
// a full adder is self-dual, so the levels alternate (rows -> ~l2 -> l3 -> ~l4), no inverters between
`default_nettype none
module mac_n import array_pkg::*; (
    input logic signed [p_DW-1:0] i_a,
    input logic signed [p_DW-1:0] i_w,
    input psum_t i_psum,
    output psum_t o_psum_n
);

localparam int W = p_ACC_W;
// bits with three live inputs (p_DW 8): fa_n cells. the rest have a constant input, logic folds them
localparam logic [W-1:0] p_fa [4] = '{20'h007f4, 20'h07fd0, 20'h01ffa, 20'h07ff0};

booth_w_t d;
logic [p_booth_pp-1:0][W-1:0] row;
psum_t l1;
// per level: inputs, sum and carry as the cells give them (carry not shifted)
logic [W-1:0] x [4] /* verilator split_var */;
logic [W-1:0] y [4] /* verilator split_var */;
logic [W-1:0] z [4] /* verilator split_var */;
logic [W-1:0] s [4] /* verilator split_var */;
logic [W-1:0] c [4] /* verilator split_var */;

assign d = booth(i_w);
assign row = booth_rows(i_a, d);
// the last row's +1 goes in with the psum
assign l1 = csa(i_psum.s, i_psum.c, W'(d[p_booth_pp-1].neg) << (2*p_booth_pp-2));

assign {x[0], y[0], z[0]} = {row[0], row[1], row[2]};                        // -> ~l2a
assign {x[1], y[1], z[1]} = {row[3], l1.s, l1.c};                            // -> ~l2b
assign {x[2], y[2], z[2]} = {s[0], c[0][W-2:0], 1'b1, s[1]};                 // complements in -> l3
assign {x[3], y[3], z[3]} = {s[2], c[2][W-2:0], 1'b0, ~c[1][W-2:0], 1'b0};   // -> ~l4
assign o_psum_n = '{c: {c[3][W-2:0], 1'b1}, s: s[3]};

for (genvar l = 0; l < 4; l++) begin : g_lvl
    for (genvar i = 0; i < W; i++) begin : g_bit
        if (p_fa[l][i]) begin : g_fa
            fa_n u_fa (
                .i_a(x[l][i]),
                .i_b(y[l][i]),
                .i_c(z[l][i]),
                .o_co_n(c[l][i]),
                .o_s_n(s[l][i])
            );
        end else begin : g_logic
            assign s[l][i] = ~(x[l][i] ^ y[l][i] ^ z[l][i]);
            assign c[l][i] = ~((x[l][i] & y[l][i]) | (y[l][i] & z[l][i]) | (x[l][i] & z[l][i]));
        end
    end
end

endmodule
`default_nettype wire
