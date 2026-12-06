`default_nettype none
// Clock gate for the arithmetic proof only
module OPENROAD_CLKGATE (
    input  logic CK,
    input  logic E,
    output logic GCK
);
logic unused_e;
assign unused_e = E;
assign GCK = CK;
endmodule
`default_nettype wire
