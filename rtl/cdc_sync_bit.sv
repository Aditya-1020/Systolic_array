// 2FF level synchronizer
`default_nettype none
module cdc_sync_bit #(
    parameter logic RESET_VAL = 1'b0
)(
    input logic clk,
    input logic rstn,
    input logic i_async,
    output logic o_sync
);
(* ASYNC_REG = "TRUE", keep = "true", dont_touch = "true" *) logic [1:0] sync_q;
always_ff @(posedge clk) begin
    if (!rstn) begin
        sync_q <= {2{RESET_VAL}};
    end else begin
        sync_q <= {sync_q[0], i_async};
    end
end
assign o_sync = sync_q[1];
endmodule
`default_nettype wire
