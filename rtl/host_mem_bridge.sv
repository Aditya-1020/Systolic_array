`default_nettype none
module host_mem_bridge (
    input logic i_clk,
    input logic i_rstn,
    input logic i_busy,

    input logic s_apb_psel,
    input logic s_apb_penable,
    input logic s_apb_pwrite,
    input logic [15:0] s_apb_paddr,
    input logic [31:0] s_apb_pwdata,
    input logic [3:0] s_apb_pstrb,
    output logic s_apb_pready,
    output logic [31:0] s_apb_prdata,
    output logic s_apb_pslverr,

    output logic o_w_host_en,
    output logic o_w_host_we,
    output logic [5:0] o_w_host_addr,
    output logic [63:0] o_w_host_wdata,
    output logic [63:0] o_w_host_wmask,
    input logic [63:0] i_w_host_rdata,
    input logic i_w_host_rvalid,

    output logic o_a_host_en,
    output logic o_a_host_we,
    output logic [5:0] o_a_host_addr,
    output logic [63:0] o_a_host_wdata,
    output logic [63:0] o_a_host_wmask,
    input logic [63:0] i_a_host_rdata,
    input logic i_a_host_rvalid,

    output logic o_r_host_re,
    output logic [5:0] o_r_host_row,
    output logic [2:0] o_r_host_col,
    input logic [31:0] i_r_host_rdata,
    input logic i_r_host_rvalid,

    output logic o_wbuf_wr,
    output logic o_abuf_wr
);
typedef enum logic [1:0] {S_IDLE, S_A1, S_A2} state_t;
state_t state_q;

// Setup-phase request snapshot. These registers intentionally have no reset.
logic [1:0] region_q;
logic [15:0] addr_q;
logic write_q;
logic [31:0] wdata_q;
logic [3:0] strb_q;

logic req_bad_addr;
logic req_reject;
logic req_write;
logic req_read;
logic [63:0] selected_buf_rdata;
logic selected_buf_rvalid;
logic [31:0] half_rdata;

assign req_write = (state_q == S_A1) && write_q;
assign req_read  = (state_q == S_A1) && !write_q;

always_comb begin
    req_bad_addr = 1'b0;
    case (region_q)
        2'd1, 2'd2: req_bad_addr = |addr_q[11:9];
        2'd3: req_bad_addr = addr_q[11];
        default: req_bad_addr = 1'b1;
    endcase
end

assign req_reject = i_busy || req_bad_addr || (region_q == 2'd3 && write_q);

always_comb begin
    o_w_host_en = 1'b0;
    o_w_host_we = 1'b0;
    o_w_host_addr = addr_q[8:3];
    o_w_host_wdata = {wdata_q, wdata_q};
    o_w_host_wmask = '0;

    o_a_host_en = 1'b0;
    o_a_host_we = 1'b0;
    o_a_host_addr = addr_q[8:3];
    o_a_host_wdata = {wdata_q, wdata_q};
    o_a_host_wmask = '0;

    o_r_host_re = 1'b0;
    o_r_host_row = addr_q[10:5];
    o_r_host_col = addr_q[4:2];

    o_wbuf_wr = 1'b0;
    o_abuf_wr = 1'b0;

    if ((state_q == S_A1) && !req_reject) begin
        if (region_q == 2'd1) begin
            o_w_host_en = write_q ? (|strb_q) : 1'b1;
            o_w_host_we = write_q;
            for (int b = 0; b < 4; b++)
                o_w_host_wmask[(addr_q[2] ? 32 : 0) + 8*b +: 8] = {8{strb_q[b]}};
            o_wbuf_wr = write_q && (|strb_q);
        end else if (region_q == 2'd2) begin
            o_a_host_en = write_q ? (|strb_q) : 1'b1;
            o_a_host_we = write_q;
            for (int b = 0; b < 4; b++)
                o_a_host_wmask[(addr_q[2] ? 32 : 0) + 8*b +: 8] = {8{strb_q[b]}};
            o_abuf_wr = write_q && (|strb_q);
        end else if (region_q == 2'd3) begin
            o_r_host_re = 1'b1;
        end
    end
end

always_comb begin
    selected_buf_rdata = '0;
    selected_buf_rvalid = 1'b0;
    if (region_q == 2'd1) begin
        selected_buf_rdata = i_w_host_rdata;
        selected_buf_rvalid = i_w_host_rvalid;
    end else if (region_q == 2'd2) begin
        selected_buf_rdata = i_a_host_rdata;
        selected_buf_rvalid = i_a_host_rvalid;
    end
    half_rdata = addr_q[2] ? selected_buf_rdata[63:32] : selected_buf_rdata[31:0];
end

always_comb begin
    s_apb_pready = 1'b0;
    s_apb_prdata = '0;
    s_apb_pslverr = 1'b0;
    case (state_q)
        S_A1: begin
            if (req_reject || write_q) begin
                s_apb_pready = 1'b1;
                s_apb_pslverr = req_reject;
            end
        end
        S_A2: begin
            s_apb_pready = 1'b1;
            if (region_q == 2'd3)
                s_apb_prdata = i_r_host_rdata;
            else
                s_apb_prdata = half_rdata;
            s_apb_pslverr = 1'b0;
        end
        default: begin
            s_apb_pready = 1'b0;
            s_apb_prdata = '0;
            s_apb_pslverr = 1'b0;
        end
    endcase
end

always_ff @(posedge i_clk or negedge i_rstn) begin
    if (!i_rstn) begin
        state_q <= S_IDLE;
    end else begin
    case (state_q)
        S_IDLE: begin
            if (s_apb_psel && !s_apb_penable) begin
                region_q <= s_apb_paddr[13:12];
                addr_q <= s_apb_paddr;
                write_q <= s_apb_pwrite;
                wdata_q <= s_apb_pwdata;
                strb_q <= s_apb_pstrb;
                state_q <= S_A1;
            end
        end
        S_A1: begin
            if (req_reject || write_q)
                state_q <= S_IDLE;
            else
                state_q <= S_A2;
        end
        S_A2: state_q <= S_IDLE;
        default: state_q <= S_IDLE;
    endcase
    end
end

`ifndef SYNTHESIS
    a_a2_has_read_data: assert property (@(posedge i_clk)
        (state_q == S_A2) |-> (region_q == 2'd3 ? i_r_host_rvalid : selected_buf_rvalid))
        else $error("host_mem_bridge: host SRAM read was not valid in A2");
`endif
endmodule
`default_nettype wire
