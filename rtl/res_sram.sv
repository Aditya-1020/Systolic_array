// Results buffer: 4 lockstep banks + controller
`default_nettype none
module res_sram #(
    parameter int p_N = sys_pkg::p_N,
    parameter int p_ACC_W = sys_pkg::p_ACC_W,
    parameter int p_ROWS = sys_pkg::p_rbuf_depth
)(
    input logic i_clk,
    input logic i_busy, // 1 core, 0 host (ownership)

    input logic i_core_we,
    input logic [$clog2(p_ROWS)-1:0] i_core_row,
    input logic [p_N*p_ACC_W-1:0] i_core_data,

    input logic i_host_re,
    input logic [$clog2(p_ROWS)-1:0] i_host_row,
    input logic [$clog2(p_N)-1:0] i_host_col,
    output logic [31:0] o_host_rdata,
    output logic o_host_rvalid,

    output logic o_host_blocked,
    output logic o_core_blocked
);

localparam int l_BANKS = p_N / 2;
localparam int l_ROW_W = $clog2(p_ROWS);
localparam int l_COL_W = $clog2(p_N);
localparam int l_BSEL_W = l_COL_W - 1;

logic core_acc, host_acc;
assign core_acc = i_core_we & i_busy;
assign host_acc = i_host_re & ~i_busy;
assign o_host_blocked = i_host_re & i_busy;
assign o_core_blocked = i_core_we & ~i_busy;

logic [l_BSEL_W-1:0] host_bank;
assign host_bank = i_host_col[l_COL_W-1:1];

logic [l_ROW_W-1:0] bank_addr;
assign bank_addr = i_busy ? i_core_row : i_host_row;

logic [31:0] col_ext [0:p_N-1]; // sign extention
genvar c;
generate
    for (c = 0; c < p_N; c++) begin : g_sign_ext
        assign col_ext[c] = {{(32-p_ACC_W){i_core_data[c*p_ACC_W + p_ACC_W-1]}}, i_core_data[c*p_ACC_W +: p_ACC_W]};
    end
endgenerate

logic [63:0] bank_rdata [0:l_BANKS-1];

genvar q;
generate
    for (q = 0; q < l_BANKS; q++) begin : g_bank
        logic bank_ce;
        assign bank_ce = core_acc | (host_acc & (int'(host_bank) == q)); // all banks write, read selected bank only
        sram_wrap #(
            .DEPTH  (p_ROWS),
            .DATA_W (64)
        ) u_bank (
            .i_clk   (i_clk),
            .i_ce    (bank_ce),
            .i_we    (core_acc),
            .i_addr  (bank_addr),
            .i_wdata ({col_ext[2*q+1], col_ext[2*q]}),
            .i_wmask ('1),
            .o_rdata (bank_rdata[q])
        );
    end
endgenerate

logic rvalid_q;
logic [l_COL_W-1:0] sel_q;

always_ff @(posedge i_clk) begin
    rvalid_q <= host_acc;
    if (host_acc) begin
        sel_q <= i_host_col;
    end
end

logic [63:0] sel_word;
always_comb begin
    sel_word = bank_rdata[sel_q[l_COL_W-1:1]];
    o_host_rdata = sel_q[0] ? sel_word[63:32] : sel_word[31:0];
end

assign o_host_rvalid = rvalid_q;

`ifndef SYNTHESIS
initial begin
    if (p_N < 4 || (p_N & (p_N-1)) != 0)
        $error("res_sram: p_N must be a power of two >= 4");
    if (p_ACC_W < 1 || p_ACC_W > 32)
        $error("res_sram: p_ACC_W must be 1..32");
    if (p_ROWS != 64)
        $error("res_sram: p_ROWS must be 64");
end

a_no_x_ctrl: assert property (@(posedge i_clk)
    !$isunknown({i_busy, i_core_we, i_host_re}))
    else $error("res_sram: X/Z on i_busy/i_core_we/i_host_re");

a_no_x_core: assert property (@(posedge i_clk)
    i_core_we |-> !$isunknown(i_core_row))
    else $error("res_sram: X/Z on i_core_row during write");

a_no_x_host: assert property (@(posedge i_clk)
    i_host_re |-> !$isunknown({i_host_row, i_host_col}))
    else $error("res_sram: X/Z on host address during read");

a_core_blocked: assert property (@(posedge i_clk) !o_core_blocked)
    else $error("res_sram: core write while host owns buffer (FSM bug)");
`endif

endmodule
`default_nettype wire
