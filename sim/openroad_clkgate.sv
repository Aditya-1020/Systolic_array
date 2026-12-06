`default_nettype none
// Behavioural model of the ORFS clock-gate cell (latch-based ICG).
// Synthesis maps OPENROAD_CLKGATE to the platform ICG via the platform's cells_clkgate.v.
module OPENROAD_CLKGATE (
    input  logic CK,
    input  logic E,
    output logic GCK
);
logic en_latched;
always_latch
    if (!CK) en_latched = E;   // transparent while CK is low
assign GCK = CK & en_latched;
endmodule
`default_nettype wire
