// Pulse synchronizer
`default_nettype none
module cdc_pulse_sync (
    input logic i_src_clk,
    input logic i_src_rstn,
    input logic i_pulse,
    input logic i_dst_clk,
    input logic i_dst_rstn,
    output logic o_pulse
);
(* keep = "true", dont_touch = "true" *) logic toggle_q;
always_ff @(posedge i_src_clk or negedge i_src_rstn) begin
    if (!i_src_rstn) begin
        toggle_q <= 1'b0;
    end else if (i_pulse) begin
        toggle_q <= ~toggle_q;
    end
end

(* ASYNC_REG = "TRUE", keep = "true", dont_touch = "true" *) logic [2:0] sync_q;
logic [2:0] valid_q;

always_ff @(posedge i_dst_clk or negedge i_dst_rstn) begin
    if (!i_dst_rstn) begin
        sync_q <= '0;
        valid_q <= '0;
        o_pulse <= '0;
    end else begin
        sync_q <= {sync_q[1:0], toggle_q};
        valid_q <= {valid_q[1:0], 1'b1};
        o_pulse <= ((sync_q[2] ^ sync_q[1]) & valid_q[2]);
    end
end
endmodule
`default_nettype wire
