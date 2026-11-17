`default_nettype none
module systolic_array #(
    parameter int N = sys_pkg::p_N,
    parameter int DW = sys_pkg::p_DW,
    parameter int ACC_W = sys_pkg::p_ACC_W
) (
    input logic i_clk,
    input logic i_w_load,
    input logic [N*DW-1:0] i_w_data,
    input logic i_a_advance,
    input logic [N*DW-1:0] i_a_data,
    output logic [N*ACC_W-1:0] o_c_data
);
localparam int HOP = sys_pkg::p_pe_hop;
localparam int TOTAL_LAT = sys_pkg::p_total_lat;

logic clk_w, clk_adv;
logic [N*DW-1:0] a_skewed;
logic [N*ACC_W-1:0] c_bottom;

OPENROAD_CLKGATE u_cg_weight (.CK(i_clk), .E(i_w_load), .GCK(clk_w));
OPENROAD_CLKGATE u_cg_advance (.CK(i_clk), .E(i_a_advance), .GCK(clk_adv));

genvar r;
generate
    for (r = 0; r < N; r++) begin : g_input_skew
        localparam int SKEW = HOP * r;
        if (SKEW == 0) begin : g_no_delay
            assign a_skewed[r*DW +: DW] = i_a_data[r*DW +: DW];
        end else begin : g_delay
            logic [DW-1:0] skew_q [0:SKEW-1];
            always_ff @(posedge clk_adv) begin
                skew_q[0] <= i_a_data[r*DW +: DW];
                for (int k = 1; k < SKEW; k++)
                    skew_q[k] <= skew_q[k-1];
            end
            assign a_skewed[r*DW +: DW] = skew_q[SKEW-1];
        end
    end
endgenerate

array #(.N(N), .DW(DW), .ACC_W(ACC_W)) u_array (
    .i_clk_w(clk_w), .i_clk_adv(clk_adv), .i_w_stream(i_w_data),
    .i_a_left(a_skewed), .i_psum_top('0), .o_c_bottom(c_bottom)
);

genvar c;
generate
    for (c = 0; c < N; c++) begin : g_output_deskew
        localparam int DELAY = HOP * (N - 1 - c);
        if (DELAY == 0) begin : g_no_delay
            assign o_c_data[c*ACC_W +: ACC_W] = c_bottom[c*ACC_W +: ACC_W];
        end else begin : g_delay
            logic [ACC_W-1:0] delay_q [0:DELAY-1];
            always_ff @(posedge clk_adv) begin
                delay_q[0] <= c_bottom[c*ACC_W +: ACC_W];
                for (int k = 1; k < DELAY; k++)
                    delay_q[k] <= delay_q[k-1];
            end
            assign o_c_data[c*ACC_W +: ACC_W] = delay_q[DELAY-1];
        end
    end
endgenerate

`ifndef SYNTHESIS
    initial begin
        if (N != sys_pkg::p_N)
            $error("systolic_array: N must match sys_pkg geometry");
        if (DW != 8)
            $error("systolic_array: supplied PE supports DW=8 only");
        if (ACC_W < (2*DW + $clog2(N)))
            $error("systolic_array: ACC_W is too small for signed accumulation");
        if (HOP != sys_pkg::p_pe_depth)
            $error("systolic_array: first implementation expects hop=depth=6");
        if (TOTAL_LAT != HOP*(2*N-1) + (sys_pkg::p_pe_depth-HOP))
            $error("systolic_array: inconsistent total latency");
    end
`endif
endmodule
`default_nettype wire
