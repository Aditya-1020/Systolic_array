// Synthesis-only declarations. Simulation uses sim/*.sv behavioral models.
`default_nettype none
(* blackbox *) module sram_sp_64x64 (
    input logic clk,
    input logic ce_in,
    input logic we_in,
    input logic [5:0] addr_in,
    input logic [63:0] wd_in,
    input logic [63:0] w_mask_in,
    output logic [63:0] rd_out
);
endmodule

// (* blackbox *) module OPENROAD_CLKGATE (
//     input logic CK,
//     input logic E,
//     output logic GCK
// );
// endmodule

`default_nettype wire
