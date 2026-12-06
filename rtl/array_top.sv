/// accelerator top apb4 csr, queue, scheduler, buffers, requant
// jobs name w, a and result so double buffering configured in sw
// array > host for buffers
`default_nettype none
module array_top import array_pkg::*; (
    input logic i_clk,
    input logic i_rstn,
    input logic i_psel,
    input logic i_penable,
    input logic i_pwrite,
    input logic [p_apb_addr_w-1:0] i_paddr,
    input logic [p_apb_data_w-1:0] i_pwdata,
    input logic [p_apb_data_w/8-1:0] i_pstrb,
    output logic o_pready,
    output logic [p_apb_data_w-1:0] o_prdata,
    output logic o_pslverr,
    input logic i_wr_valid,
    output logic o_wr_ready,
    input logic [31:0] i_wr_addr,
    input logic [p_row_w-1:0] i_wr_data,
    input logic i_rd_valid,
    output logic o_rd_ready,
    input logic [31:0] i_rd_addr,
    output logic o_rd_resp_valid,
    output logic [p_row_w-1:0] o_rd_resp_data,
    output logic o_irq
);

localparam int N = p_N;
localparam int ACC_W = p_ACC_W;
localparam int NB = p_nbufs;
localparam int BW = p_buf_w;
localparam int RW = p_row_addr_w;
localparam int RQ_LAT = p_rq_lat; // cycles from a row leaving the array to its requantised bytes

logic rstn;

reset_sync u_reset_sync (
    .i_clk(i_clk), .i_arstn(i_rstn), .o_rstn_sync(rstn)
);

// CSRs
accelerator_pkg::accelerator__in_t hwif_in;
accelerator_pkg::accelerator__out_t hwif_out;

accelerator u_csr (
    .clk(i_clk),
    .rst(~rstn),
    .s_apb_psel(i_psel),
    .s_apb_penable(i_penable),
    .s_apb_pwrite(i_pwrite),
    .s_apb_pprot('0),
    .s_apb_paddr(i_paddr),
    .s_apb_pwdata(i_pwdata),
    .s_apb_pstrb(i_pstrb),
    .s_apb_pready(o_pready),
    .s_apb_prdata(o_prdata),
    .s_apb_pslverr(o_pslverr),
    .hwif_in(hwif_in),
    .hwif_out(hwif_out)
);

logic push_q;
job_t job;

always_ff @(posedge i_clk) begin
    push_q <= rstn && hwif_out.job.rows_m1.swmod;
end

assign job.rows_m1 = hwif_out.job.rows_m1.value;
assign job.a_buf = hwif_out.job.a_buf.value;
assign job.r_buf = hwif_out.job.r_buf.value;
assign job.w_buf = hwif_out.job.w_buf.value;
assign job.w_slot = hwif_out.job.w_slot.value;
assign job.reuse_w = hwif_out.job.reuse_w.value;
assign job.rq.mult = hwif_out.rq.mult.value;
assign job.rq.shift = hwif_out.rq.shift.value;
assign job.rq.zp = hwif_out.rq.zp.value;

// scheduler
logic overflow, full, busy, done;
logic [p_q_count_w-1:0] q_count;
logic [7:0] jobs_done;
logic hw_pend;
logic [BW-1:0] hw_pend_buf;
logic [NB-1:0] r_pending;
logic ld_re, is_re, r_we;
logic [BW-1:0] ld_buf, is_buf, r_buf;
logic [RW-1:0] ld_row, is_row, r_row;
logic w_load, w_sel, a_advance, a_valid, a_sel, res_capture;
logic [BW-1:0] w_src, a_src;
rq_t rq;

array_scheduler #(.RQ_LAT(RQ_LAT)) u_scheduler (
    .i_clk(i_clk),
    .i_rstn(rstn),
    .i_push(push_q),
    .i_job(job),
    .o_overflow(overflow),
    .o_full(full),
    .o_q_count(q_count),
    .o_busy(busy),
    .o_done(done),
    .o_jobs_done(jobs_done),
    .i_hw_pend(hw_pend),
    .i_hw_pend_buf(hw_pend_buf),
    .o_r_pending(r_pending),
    .o_ld_re(ld_re),
    .o_ld_buf(ld_buf),
    .o_ld_row(ld_row),
    .o_is_re(is_re),
    .o_is_buf(is_buf),
    .o_is_row(is_row),
    .o_r_we(r_we),
    .o_r_buf(r_buf),
    .o_r_row(r_row),
    .o_w_load(w_load),
    .o_w_sel(w_sel),
    .o_w_src(w_src),
    .o_a_advance(a_advance),
    .o_a_valid(a_valid),
    .o_a_sel(a_sel),
    .o_a_src(a_src),
    .o_res_capture(res_capture),
    .o_rq(rq)
);

logic addr_err;

assign hwif_in.status.busy.next = busy;
assign hwif_in.status.full.next = full;
assign hwif_in.status.queued.next = q_count;
assign hwif_in.status.jobs_done.next = jobs_done;
assign hwif_in.events.done.hwset = done;
assign hwif_in.events.addr_err.hwset = addr_err;
assign hwif_in.events.overflow.hwset = overflow;
assign o_irq = hwif_out.ctrl.irq_en.value
    & (hwif_out.events.done.value | hwif_out.events.addr_err.value | hwif_out.events.overflow.value);

// host port
logic [NB-1:0] arr_use;
logic [NB-1:0][p_row_w-1:0] rdata;
logic h_wr_en, h_rd_en;
logic [BW-1:0] h_wr_buf, h_rd_buf;
logic [RW-1:0] h_wr_row, h_rd_row;
logic [p_row_w-1:0] h_wr_data;

host_port u_host (
    .i_clk(i_clk),
    .i_rstn(rstn),
    .i_wr_valid(i_wr_valid),
    .o_wr_ready(o_wr_ready),
    .i_wr_addr(i_wr_addr),
    .i_wr_data(i_wr_data),
    .i_rd_valid(i_rd_valid),
    .o_rd_ready(o_rd_ready),
    .i_rd_addr(i_rd_addr),
    .o_rd_resp_valid(o_rd_resp_valid),
    .o_rd_resp_data(o_rd_resp_data),
    .o_addr_err(addr_err),
    .i_wr_block(arr_use),
    .i_rd_block(arr_use | r_pending),
    .o_wr_en(h_wr_en),
    .o_wr_buf(h_wr_buf),
    .o_wr_row(h_wr_row),
    .o_wr_data(h_wr_data),
    .o_rd_en(h_rd_en),
    .o_rd_buf(h_rd_buf),
    .o_rd_row(h_rd_row),
    .i_rd_data(rdata),
    .o_wr_pend(hw_pend),
    .o_wr_pend_buf(hw_pend_buf)
);

// requantisation; the scheduler writes each row back RQ_LAT cycles after res_capture
logic [N*ACC_W-1:0] c_data;
logic [p_row_w-1:0] res;

requant u_requant (
    .i_clk(i_clk),
    .i_valid(res_capture),
    .i_acc(c_data),
    .i_rq(rq),
    .o_res(res)
);

// buffers: one request per buffer per cycle
for (genvar b = 0; b < NB; b++) begin : g_buf
    logic use_ld, use_is, use_r, use_hw, use_hr;
    logic [RW-1:0] addr;

    assign use_ld = ld_re && ld_buf == BW'(b);
    assign use_is = is_re && is_buf == BW'(b);
    assign use_r = r_we && r_buf == BW'(b);
    assign use_hw = h_wr_en && h_wr_buf == BW'(b);
    assign use_hr = h_rd_en && h_rd_buf == BW'(b);
    assign arr_use[b] = use_ld | use_is | use_r;
    assign addr = use_ld ? ld_row : use_is ? is_row : use_r ? r_row : use_hw ? h_wr_row : h_rd_row;

    sram_wrap u_sram (
        .i_clk(i_clk),
        .i_ce(arr_use[b] | use_hw | use_hr),
        .i_we(use_r | use_hw),
        .i_addr(addr),
        .i_wdata(use_r ? res : h_wr_data),
        .o_rdata(rdata[b])
    );

`ifndef SYNTHESIS
    always_ff @(posedge i_clk) begin
        if (rstn) begin
            assert ($onehot0({use_ld, use_is, use_r, use_hw, use_hr}))
            else $error("buffer %0d: more than one request in a cycle", b);
        end
    end
`endif
end

// array
systolic_array u_array (
    .i_clk(i_clk),
    .i_w_load(w_load),
    .i_w_sel(w_sel),
    .i_w_data(rdata[w_src]),
    .i_a_advance(a_advance),
    .i_a_sel(a_sel),
    .i_a_data(a_valid ? rdata[a_src] : '0),
    .o_c_data(c_data)
);

endmodule
`default_nettype wire
