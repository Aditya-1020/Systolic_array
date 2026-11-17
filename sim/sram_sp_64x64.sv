`default_nettype none
module sram_sp_64x64 (
    input logic clk,
    input logic ce_in,
    input logic we_in,
    input logic [5:0] addr_in,
    input logic [63:0] wd_in,
    input logic [63:0] w_mask_in,
    output logic [63:0] rd_out
);
    // No initialization: unread/unwritten locations must remain X in simulation.
    logic [63:0] mem [0:63];

    always_ff @(posedge clk) begin
        if (ce_in) begin
            if (we_in) begin
                for (int b = 0; b < 64; b++) begin
                    if (w_mask_in[b])
                        mem[addr_in][b] <= wd_in[b];
                end
            end else begin
                rd_out <= mem[addr_in];
            end
        end
    end
endmodule
`default_nettype wire
