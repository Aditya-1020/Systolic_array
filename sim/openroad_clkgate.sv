`default_nettype none
module OPENROAD_CLKGATE (
    input logic CK,
    input logic E,
    output logic GCK
);
    logic e_latched;
    always_latch begin
        if (!CK)
            e_latched <= E;
    end
    assign GCK = CK & e_latched;
endmodule
`default_nettype wire
