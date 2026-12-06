`default_nettype none
module requant import array_pkg::*; (
    input logic i_clk,
    input logic i_valid,
    input logic [p_N*p_ACC_W-1:0] i_acc,
    input rq_t i_rq,
    output logic [p_row_w-1:0] o_res
);

localparam int N = p_N;
localparam int DW = p_DW;
localparam int ACC_W = p_ACC_W;
localparam int XW = p_rq_w;
localparam int TW = DW + 2;

logic v1, v2;
logic [p_rq_shift_w-1:0] shift1;
logic signed [DW-1:0] zp1, zp2;

always_ff @(posedge i_clk) begin
    v1 <= i_valid;
    v2 <= v1;
    if (i_valid) begin
        shift1 <= i_rq.shift;
        zp1 <= i_rq.zp;
    end
    if (v1) begin
        zp2 <= zp1;
    end
end

for (genvar c = 0; c < N; c++) begin : g_col
    logic signed [ACC_W-1:0] acc;
    logic signed [XW-1:0] x1;
    logic signed [XW:0] u;
    logic [XW-1:0] t;
    logic [TW-1:0] t2;
    logic r2;
    logic signed [TW:0] y;
    logic [DW-1:0] res;

    assign acc = i_acc[c*ACC_W +: ACC_W];

    // 1: product
    always_ff @(posedge i_clk) begin
        if (i_valid) begin
            x1 <= XW'(acc) * $signed({1'b0, i_rq.mult});
        end
    end

    // 2: t = x1 >>> shift1 and, below it, the last bit shifted out (0 when shift1 = 0)
    assign u = $signed({x1, 1'b0}) >>> shift1;
    assign t = u[XW:1];

    always_ff @(posedge i_clk) begin
        if (v1) begin
            r2 <= u[0];
            if (t[XW-1:TW-1] == '0 || t[XW-1:TW-1] == '1) begin
                t2 <= t[TW-1:0];
            end else begin
                t2 <= {t[XW-1], {(TW-1){~t[XW-1]}}};
            end
        end
    end

    // 3: + zp + rounding bit, saturated to DW bits
    assign y = (TW+1)'($signed(t2)) + (TW+1)'(zp2) + (TW+1)'(r2);

    always_ff @(posedge i_clk) begin
        if (v2) begin
            if (y[TW:DW-1] == '0 || y[TW:DW-1] == '1) begin
                res <= y[DW-1:0];
            end else begin
                res <= {y[TW], {(DW-1){~y[TW]}}};
            end
        end
    end

    assign o_res[c*DW +: DW] = res;
end

endmodule
`default_nettype wire
