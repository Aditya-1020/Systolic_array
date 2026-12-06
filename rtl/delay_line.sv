// DEPTH-stage shift register, a wire when DEPTH == 0
`default_nettype none
module delay_line #(
    parameter int W = 8,
    parameter int DEPTH = 1
) (
    input logic i_clk,
    input logic [W-1:0] i_d,
    output logic [W-1:0] o_q
);

if (DEPTH == 0) begin : g_wire
    logic unused_clk;
    assign unused_clk = i_clk;
    assign o_q = i_d;
end else begin : g_regs
    logic [W-1:0] q [DEPTH];
    always_ff @(posedge i_clk) begin
        q[0] <= i_d;
        for (int k = 1; k < DEPTH; k++) begin
            q[k] <= q[k-1];
        end
    end
    assign o_q = q[DEPTH-1];
end

endmodule
`default_nettype wire
