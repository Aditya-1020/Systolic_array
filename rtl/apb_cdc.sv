`default_nettype none
module apb_cdc (
    input logic i_pclk,
    input logic i_prstn,
    input logic s_apb_psel,
    input logic s_apb_penable,
    input logic s_apb_pwrite,
    input logic [15:0] s_apb_paddr,
    input logic [31:0] s_apb_pwdata,
    input logic [3:0] s_apb_pstrb,
    output logic s_apb_pready,
    output logic [31:0] s_apb_prdata,
    output logic s_apb_pslverr,

    input logic i_cclk,
    input logic i_crstn,
    output logic m_apb_psel,
    output logic m_apb_penable,
    output logic m_apb_pwrite,
    output logic [15:0] m_apb_paddr,
    output logic [31:0] m_apb_pwdata,
    output logic [3:0] m_apb_pstrb,
    input logic m_apb_pready,
    input logic [31:0] m_apb_prdata,
    input logic m_apb_pslverr
);
typedef enum logic [1:0] {P_IDLE, P_WAIT_READY, P_WAIT_ACK, P_RESP} pstate_t;
typedef enum logic [1:0] {C_IDLE, C_SETUP, C_ACCESS} cstate_t;
pstate_t pstate_q;
cstate_t cstate_q;

// request payload stable in pclk until awk (req pulse synced asynchornously)
logic [15:0] p_req_addr_q;
logic p_req_write_q;
logic [31:0] p_req_wdata_q;
logic [3:0] p_req_strb_q;
logic req_pulse_q;
logic req_pulse_sync;

// resp payload stable in cwclk until pclk captures on awk
logic [31:0] c_rsp_data_q;
logic c_rsp_err_q;
logic [31:0] p_rsp_data_q;
logic p_rsp_err_q;
logic ack_pulse_q;
logic ack_pulse_sync;

logic [3:0] cclk_ready_shift_q;
logic cclk_ready;
logic cclk_ready_p;

logic [15:0] m_req_addr_q;
logic m_req_write_q;
logic [31:0] m_req_wdata_q;
logic [3:0] m_req_strb_q;

always_ff @(posedge i_cclk or negedge i_crstn) begin
    if (!i_crstn) begin
        cclk_ready_shift_q <= '0;
    end else begin
        cclk_ready_shift_q <= {cclk_ready_shift_q[2:0], 1'b1};
    end
end
assign cclk_ready = cclk_ready_shift_q[3];

cdc_sync_bit u_ready_sync (.clk(i_pclk), .rstn(i_prstn), .i_async(cclk_ready), .o_sync(cclk_ready_p));

cdc_pulse_sync u_req_sync (
    .i_src_clk(i_pclk), .i_src_rstn(i_prstn), .i_pulse(req_pulse_q),
    .i_dst_clk(i_cclk), .i_dst_rstn(i_crstn), .o_pulse(req_pulse_sync)
);
cdc_pulse_sync u_ack_sync (
    .i_src_clk(i_cclk), .i_src_rstn(i_crstn), .i_pulse(ack_pulse_q),
    .i_dst_clk(i_pclk), .i_dst_rstn(i_prstn), .o_pulse(ack_pulse_sync)
);

always_ff @(posedge i_pclk or negedge i_prstn) begin
    if (!i_prstn) begin
        pstate_q <= P_IDLE;
        req_pulse_q <= 1'b0;
    end else begin
        req_pulse_q <= 1'b0;
        case (pstate_q)
            P_IDLE: begin
                if (s_apb_psel && !s_apb_penable) begin
                    p_req_addr_q <= s_apb_paddr;
                    p_req_write_q <= s_apb_pwrite;
                    p_req_wdata_q <= s_apb_pwdata;
                    p_req_strb_q <= s_apb_pstrb;
                    pstate_q <= P_WAIT_READY;
                end
            end
            P_WAIT_READY: begin
                if (cclk_ready_p) begin
                    req_pulse_q <= 1'b1;
                    pstate_q <= P_WAIT_ACK;
                end
            end
            P_WAIT_ACK: begin
                if (ack_pulse_sync) begin
                    p_rsp_data_q <= c_rsp_data_q;
                    p_rsp_err_q <= c_rsp_err_q;
                    pstate_q <= P_RESP;
                end
            end
            P_RESP: pstate_q <= P_IDLE;
            default: pstate_q <= P_IDLE;
        endcase
    end
end

assign s_apb_pready = (pstate_q == P_RESP);
assign s_apb_prdata = p_rsp_data_q;
// assign s_apb_prdata = (pstate_q == P_RESP) ? p_rsp_data_q : '0;
assign s_apb_pslverr = s_apb_pready && p_rsp_err_q;

always_ff @(posedge i_cclk or negedge i_crstn) begin
    if (!i_crstn) begin
        cstate_q <= C_IDLE;
        ack_pulse_q <= 1'b0;
    end else begin
        ack_pulse_q <= 1'b0;
        case (cstate_q)
            C_IDLE: begin
                if (req_pulse_sync) begin
                    m_req_addr_q <= p_req_addr_q;
                    m_req_write_q <= p_req_write_q;
                    m_req_wdata_q <= p_req_wdata_q;
                    m_req_strb_q <= p_req_strb_q;
                    cstate_q <= C_SETUP;
                end
            end
            C_SETUP: cstate_q <= C_ACCESS;
            C_ACCESS: begin
                if (m_apb_pready) begin
                    c_rsp_data_q <= m_apb_prdata;
                    c_rsp_err_q <= m_apb_pslverr;
                    ack_pulse_q <= 1'b1;
                    cstate_q <= C_IDLE;
                end
            end
            default: cstate_q <= C_IDLE;
        endcase
    end
end

assign m_apb_psel = (cstate_q == C_SETUP) || (cstate_q == C_ACCESS);
assign m_apb_penable = (cstate_q == C_ACCESS);
assign m_apb_pwrite = m_req_write_q;
assign m_apb_paddr = m_req_addr_q;
assign m_apb_pwdata = m_req_wdata_q;
assign m_apb_pstrb = m_req_strb_q;

`ifndef SYNTHESIS
    a_one_pclk_transaction: assert property (@(posedge i_pclk)
        (pstate_q inside {P_WAIT_READY, P_WAIT_ACK, P_RESP}) |-> !((s_apb_psel && !s_apb_penable)))
        else $error("apb_cdc: a second APB setup arrived while one transfer was outstanding");
    a_ready_before_request: assert property (@(posedge i_pclk)
        req_pulse_q |-> cclk_ready_p)
        else $error("apb_cdc: launched request before cclk reset-release guard");
`endif
endmodule
`default_nettype wire
