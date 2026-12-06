// host buffer: independent write/read, 1 buffer row per beat
// byte addr: {buf, row, offset}
// upper bits or nonzero offset drop a write ret=0 on read pulsing addr_err
// channel regs its request on next cycle, writes wait while array uses buffer, reads wait for job and host writes to same buffer
`default_nettype none
module host_port import array_pkg::*; (
    input logic i_clk,
    input logic i_rstn,
    input logic i_wr_valid,
    output logic o_wr_ready,
    input logic [31:0] i_wr_addr,
    input logic [p_row_w-1:0] i_wr_data,
    input logic i_rd_valid,
    output logic o_rd_ready,
    input logic [31:0] i_rd_addr,
    output logic o_rd_resp_valid,
    output logic [p_row_w-1:0] o_rd_resp_data,
    output logic o_addr_err,
    input logic [p_nbufs-1:0] i_wr_block,
    input logic [p_nbufs-1:0] i_rd_block,
    output logic o_wr_en,
    output logic [p_buf_w-1:0] o_wr_buf,
    output logic [p_row_addr_w-1:0] o_wr_row,
    output logic [p_row_w-1:0] o_wr_data,
    output logic o_rd_en,
    output logic [p_buf_w-1:0] o_rd_buf,
    output logic [p_row_addr_w-1:0] o_rd_row,
    input logic [p_nbufs-1:0][p_row_w-1:0] i_rd_data,
    output logic o_wr_pend,
    output logic [p_buf_w-1:0] o_wr_pend_buf
);

localparam int OFF_W = $clog2(p_row_bytes);
localparam int RW = p_row_addr_w;
localparam int BW = p_buf_w;

typedef struct packed {
    logic ok;
    logic [BW-1:0] buf_id;
    logic [RW-1:0] row;
} req_t;

function automatic req_t decode(input logic [31:0] addr);
    decode.ok = addr[31:p_host_addr_w] == '0 && addr[OFF_W-1:0] == '0;
    decode.buf_id = addr[OFF_W + RW +: BW];
    decode.row = addr[OFF_W +: RW];
endfunction

// write channel
logic wr_v, wr_go;
req_t wr_req;
logic [p_row_w-1:0] wr_data;

assign wr_go = wr_v && (!wr_req.ok || !i_wr_block[wr_req.buf_id]);
assign o_wr_ready = !wr_v || wr_go;
assign o_wr_en = wr_go && wr_req.ok;
assign o_wr_buf = wr_req.buf_id;
assign o_wr_row = wr_req.row;
assign o_wr_data = wr_data;
assign o_wr_pend = wr_v && wr_req.ok;
assign o_wr_pend_buf = wr_req.buf_id;

always_ff @(posedge i_clk) begin
    if (!i_rstn) begin
        wr_v <= 1'b0;
    end else if (i_wr_valid && o_wr_ready) begin
        wr_v <= 1'b1;
    end else if (wr_go) begin
        wr_v <= 1'b0;
    end
end

logic clk_wr;
OPENROAD_CLKGATE u_cg_wr (.CK(i_clk), .E(i_wr_valid && o_wr_ready), .GCK(clk_wr));

always_ff @(posedge clk_wr) begin
    wr_req <= decode(i_wr_addr);
    wr_data <= i_wr_data;
end

// read channel: request -> buffer access -> response register
logic rd_v, rd_go, rd1_v, rd1_ok;
req_t rd_req;
logic [BW-1:0] rd1_buf;

assign rd_go = rd_v && (!rd_req.ok || !(i_rd_block[rd_req.buf_id] || (o_wr_en && wr_req.buf_id == rd_req.buf_id)));
assign o_rd_ready = !rd_v || rd_go;
assign o_rd_en = rd_go && rd_req.ok;
assign o_rd_buf = rd_req.buf_id;
assign o_rd_row = rd_req.row;

always_ff @(posedge i_clk) begin
    if (!i_rstn) begin
        rd_v <= 1'b0;
        rd1_v <= 1'b0;
        rd1_ok <= 1'b0;
        rd1_buf <= '0;
        o_rd_resp_valid <= 1'b0;
    end else begin
        if (i_rd_valid && o_rd_ready) begin
            rd_v <= 1'b1;
        end else if (rd_go) begin
            rd_v <= 1'b0;
        end
        rd1_v <= rd_go;
        rd1_ok <= rd_req.ok;
        rd1_buf <= rd_req.buf_id;
        o_rd_resp_valid <= rd1_v;
    end
end

// response data: loads once per read, and during reset
logic clk_rd;
OPENROAD_CLKGATE u_cg_rd (.CK(i_clk), .E(rd1_v || !i_rstn), .GCK(clk_rd));

always_ff @(posedge clk_rd) begin
    if (!i_rstn) begin
        o_rd_resp_data <= '0;
    end else begin
        o_rd_resp_data <= rd1_ok ? i_rd_data[rd1_buf] : '0;
    end
end

always_ff @(posedge i_clk) begin
    if (i_rd_valid && o_rd_ready) begin
        rd_req <= decode(i_rd_addr);
    end
end

assign o_addr_err = (wr_go && !wr_req.ok) || (rd_go && !rd_req.ok);

endmodule
`default_nettype wire
