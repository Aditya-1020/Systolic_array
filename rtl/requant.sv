// Requantiser: one row of N accumulators per cycle into N bytes
`default_nettype none
module requant import array_pkg::*; (
    input logic i_clk,
    input logic i_valid,
    input logic [p_N*p_ACC_W-1:0] i_acc,
    input rq_t i_rq,
    output logic [p_row_w-1:0] o_res
);

localparam int N = p_N;
localparam int G = 4;
localparam int DW = p_DW;
localparam int ACC_W = p_ACC_W;
localparam int SW = p_rq_shift_w;
localparam int HM = p_rq_half;
localparam int PW = p_rq_pw;
localparam int XW = p_rq_w;
localparam int TW = DW + 2;

logic v1, v2, v3, v4;
logic clk1, clk2, clk3, clk4, clk5;

always_ff @(posedge i_clk) begin
    v1 <= i_valid;
    v2 <= v1;
    v3 <= v2;
    v4 <= v3;
end

OPENROAD_CLKGATE u_cg1 (.CK(i_clk), .E(i_valid), .GCK(clk1));
OPENROAD_CLKGATE u_cg2 (.CK(i_clk), .E(v1), .GCK(clk2));
OPENROAD_CLKGATE u_cg3 (.CK(i_clk), .E(v2), .GCK(clk3));
OPENROAD_CLKGATE u_cg4 (.CK(i_clk), .E(v3), .GCK(clk4));
OPENROAD_CLKGATE u_cg5 (.CK(i_clk), .E(v4), .GCK(clk5));

for (genvar g = 0; g < N / G; g++) begin : g_grp
    // this group's copy of rq, travelling with its row as far as each field is used
    logic [p_rq_mult_w-1:0] mult1;
    logic [SW-1:0] shift1, shift2, shift3;
    logic signed [DW-1:0] zp1, zp2, zp3, zp4;

    always_ff @(posedge clk1) begin
        mult1 <= i_rq.mult;
        shift1 <= i_rq.shift;
        zp1 <= i_rq.zp;
    end

    always_ff @(posedge clk2) begin
        shift2 <= shift1;
        zp2 <= zp1;
    end

    always_ff @(posedge clk3) begin
        shift3 <= shift2;
        zp3 <= zp2;
    end

    always_ff @(posedge clk4) begin
        zp4 <= zp3;
    end

    for (genvar k = 0; k < G; k++) begin : g_col
        localparam int C = g * G + k;
        logic signed [ACC_W-1:0] acc1;
        logic signed [PW-1:0] lo2, hi2;
        logic signed [XW-1:0] x3;
        logic signed [XW:0] u;
        logic [XW-1:0] t;
        logic [TW-1:0] t4;
        logic r4;
        logic signed [TW:0] y;
        logic [DW-1:0] res5;

        // 1: capture
        always_ff @(posedge clk1) begin
            acc1 <= i_acc[C*ACC_W +: ACC_W];
        end

        // 2: half products, each fits PW bits
        always_ff @(posedge clk2) begin
            lo2 <= PW'(acc1) * $signed({1'b0, mult1[HM-1:0]});
            hi2 <= PW'(acc1) * $signed({1'b0, mult1[2*HM-1:HM]});
        end

        // 3: x = acc * mult, exact in XW bits
        always_ff @(posedge clk3) begin
            x3 <= (XW'(hi2) <<< HM) + XW'(lo2);
        end

        // 4: t = x3 >>> shift3 and, below it, the last bit shifted out (0 when shift3 = 0)
        assign u = $signed({x3, 1'b0}) >>> shift3;
        assign t = u[XW:1];

        always_ff @(posedge clk4) begin
            r4 <= u[0];
            if (t[XW-1:TW-1] == '0 || t[XW-1:TW-1] == '1) begin
                t4 <= t[TW-1:0];
            end else begin
                t4 <= {t[XW-1], {(TW-1){~t[XW-1]}}};
            end
        end

        // 5: + zp + rounding bit, saturated to DW bits
        assign y = (TW+1)'($signed(t4)) + (TW+1)'(zp4) + (TW+1)'(r4);

        always_ff @(posedge clk5) begin
            if (y[TW:DW-1] == '0 || y[TW:DW-1] == '1) begin
                res5 <= y[DW-1:0];
            end else begin
                res5 <= {y[TW], {(DW-1){~y[TW]}}};
            end
        end

        assign o_res[C*DW +: DW] = res5;
    end
end

if (N % G != 0 || 2 * HM != p_rq_mult_w || p_rq_lat != 5) begin : g_bad_config
    $error("requant: needs p_N %% %0d == 0, an even p_rq_mult_w and p_rq_lat == 5", G);
end

endmodule
`default_nettype wire
