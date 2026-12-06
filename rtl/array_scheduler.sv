`default_nettype none
// Job queue and three in-order stages that overlap consecutive jobs:
//   load    N weight rows into the free weight bank (or keep the current bank: reuse_w)
//   issue   M activation rows into the array, one per cycle, tagged with the job's bank
//   retire  requantise rows as they leave the array and write them to r_buf RQ_LAT cycles later
// A job does not read a buffer an older job or a waiting host write still writes, and a new
// weight set waits until every job using that bank has left the array.
module array_scheduler import array_pkg::*; #(
    parameter int RQ_LAT = p_rq_lat
)(
    input logic i_clk,
    input logic i_rstn,
    input logic i_push,
    input job_t i_job,
    output logic o_overflow,
    output logic o_full,
    output logic [p_q_count_w-1:0] o_q_count,
    output logic o_busy,
    output logic o_done,
    output logic [7:0] o_jobs_done,
    input logic i_hw_pend,
    input logic [p_buf_w-1:0] i_hw_pend_buf,
    output logic [p_nbufs-1:0] o_r_pending,
    output logic o_ld_re,
    output logic [p_buf_w-1:0] o_ld_buf,
    output logic [p_row_addr_w-1:0] o_ld_row,
    output logic o_is_re,
    output logic [p_buf_w-1:0] o_is_buf,
    output logic [p_row_addr_w-1:0] o_is_row,
    output logic o_r_we,
    output logic [p_buf_w-1:0] o_r_buf,
    output logic [p_row_addr_w-1:0] o_r_row,
    output logic o_w_load,
    output logic o_w_sel,
    output logic [p_buf_w-1:0] o_w_src,
    output logic o_a_advance,
    output logic o_a_valid,
    output logic o_a_sel,
    output logic [p_buf_w-1:0] o_a_src,
    output logic o_res_capture,
    output rq_t o_rq
);

localparam int D = p_job_queue;
localparam int AW = $clog2(p_job_queue);
localparam int PW = AW + 1;
localparam int N = p_N;
localparam int LAT = p_total_lat;
localparam int BW = p_buf_w;
localparam int RW = p_row_addr_w;
localparam int KW = $clog2(p_N);

// queue; pointers carry a wrap bit
job_t q [D];
logic q_bank [D];
logic [PW-1:0] wp, lp, ip, rp;
logic full;

// write-back: a row is written RQ_LAT cycles after it leaves the array, once requantised
logic [RQ_LAT-1:0] wb_we, wb_last;
logic [RQ_LAT-1:0][BW-1:0] wb_buf;
logic [RQ_LAT-1:0][RW-1:0] wb_row;

// buffer b still written by a job older than pointer upto
function automatic logic writes_pending(input logic [PW-1:0] upto, input logic [BW-1:0] b);
    logic hit;
    hit = 1'b0;
    for (int k = 0; k < RQ_LAT; k++) begin
        if (wb_we[k] && wb_buf[k] == b) begin
            hit = 1'b1;
        end
    end
    for (int e = 0; e < D; e++) begin
        if (PW'(e) < PW'(upto - rp) && q[AW'(rp + PW'(e))].r_buf == b) begin
            hit = 1'b1;
        end
    end
    return hit;
endfunction

assign full = PW'(wp - rp) == PW'(D);
assign o_full = full;
assign o_q_count = p_q_count_w'(PW'(wp - rp));
assign o_overflow = i_push && full;
assign o_busy = (wp != rp) || (|wb_we);

for (genvar e = 0; e < D; e++) begin : g_q
    logic clk_e;
    job_t entry;

    OPENROAD_CLKGATE u_cg (.CK(i_clk), .E(i_push && !full && AW'(wp) == AW'(e)), .GCK(clk_e));

    always_ff @(posedge clk_e) begin
        entry <= i_job;
    end

    assign q[e] = entry;
end

always_comb begin
    for (int b = 0; b < p_nbufs; b++) begin
        o_r_pending[b] = writes_pending(wp, BW'(b));
    end
end

// load
logic ld_active, ld_shift_q, ld_last_q, ld_bank, cur_bank;
logic [BW-1:0] ld_buf;
logic [p_slot_w-1:0] ld_slot;
logic [KW-1:0] ld_k;
logic [PW-1:0] bank_jobs [2];
logic [AW-1:0] ld_i;
logic ld_ready, ld_reuse, ld_start, ld_go;

assign ld_i = AW'(lp);
assign ld_ready = (lp != wp) && !ld_active && !ld_last_q;
assign ld_reuse = ld_ready && q[ld_i].reuse_w;
assign ld_start = ld_ready && !q[ld_i].reuse_w && (bank_jobs[~cur_bank] == '0)
    && !writes_pending(lp, q[ld_i].w_buf)
    && !(i_hw_pend && i_hw_pend_buf == q[ld_i].w_buf);
assign ld_go = ld_active && !(o_is_re && o_is_buf == ld_buf);
assign o_ld_re = ld_go;
assign o_ld_buf = ld_buf;
assign o_ld_row = {ld_slot, ld_k};
assign o_w_load = ld_shift_q;
assign o_w_sel = ld_bank;
assign o_w_src = ld_buf;

always_ff @(posedge i_clk) begin
    if (!i_rstn) begin
        ld_active <= 1'b0;
        ld_shift_q <= 1'b0;
        ld_last_q <= 1'b0;
        ld_bank <= 1'b0;
        cur_bank <= 1'b0;
        ld_buf <= '0;
        ld_slot <= '0;
        ld_k <= '0;
    end else begin
        ld_shift_q <= ld_go;
        ld_last_q <= ld_go && ld_k == KW'(N - 1);
        if (ld_start) begin
            ld_active <= 1'b1;
            ld_bank <= ~cur_bank;
            ld_buf <= q[ld_i].w_buf;
            ld_slot <= q[ld_i].w_slot;
            ld_k <= '0;
        end else if (ld_go) begin
            ld_k <= ld_k + 1'b1;
            if (ld_k == KW'(N - 1)) begin
                ld_active <= 1'b0;
            end
        end
        if (ld_last_q) begin
            cur_bank <= ld_bank;
        end
    end
end

always_ff @(posedge i_clk) begin
    if (ld_start || ld_reuse) begin
        q_bank[ld_i] <= ld_start ? ~cur_bank : cur_bank;
    end
end

// issue
logic is_active, is_bank;
logic [BW-1:0] is_buf;
logic [RW-1:0] is_row, is_rows_m1;
logic [AW-1:0] is_i;
logic is_end, is_start;
logic a_valid_q, a_sel_q;
logic [BW-1:0] a_src_q;

assign is_i = AW'(ip);
assign is_end = is_active && is_row == is_rows_m1;
assign is_start = (!is_active || is_end) && (ip != lp) && !writes_pending(ip, q[is_i].a_buf) && !(i_hw_pend && i_hw_pend_buf == q[is_i].a_buf);
assign o_is_re = is_active;
assign o_is_buf = is_buf;
assign o_is_row = is_row;
assign o_a_valid = a_valid_q;
assign o_a_sel = a_sel_q;
assign o_a_src = a_src_q;

always_ff @(posedge i_clk) begin
    if (!i_rstn) begin
        is_active <= 1'b0;
        is_bank <= 1'b0;
        is_buf <= '0;
        is_row <= '0;
        is_rows_m1 <= '0;
        a_valid_q <= 1'b0;
        a_sel_q <= 1'b0;
        a_src_q <= '0;
    end else begin
        a_valid_q <= is_active;
        a_sel_q <= is_bank;
        a_src_q <= is_buf;
        if (is_start) begin
            is_active <= 1'b1;
            is_bank <= q_bank[is_i];
            is_buf <= q[is_i].a_buf;
            is_row <= '0;
            is_rows_m1 <= q[is_i].rows_m1;
        end else if (is_end) begin
            is_active <= 1'b0;
        end else if (is_active) begin
            is_row <= is_row + 1'b1;
        end
    end
end

// retire; vline[k]: the row k+1 advances deep in the array is real
logic [LAT-1:0] vline;
logic [RW-1:0] rt_row;
logic [AW-1:0] rt_i;
logic rt_last;

assign o_a_advance = a_valid_q || (|vline);
assign o_res_capture = vline[LAT-1];
assign rt_i = AW'(rp);
assign rt_last = o_res_capture && rt_row == q[rt_i].rows_m1;
assign o_rq = q[rt_i].rq;
assign o_r_we = wb_we[RQ_LAT-1];
assign o_r_buf = wb_buf[RQ_LAT-1];
assign o_r_row = wb_row[RQ_LAT-1];
assign o_done = wb_we[RQ_LAT-1] && wb_last[RQ_LAT-1];

always_ff @(posedge i_clk) begin
    if (!i_rstn) begin
        vline <= '0;
        rt_row <= '0;
        wb_we <= '0;
        wb_last <= '0;
        o_jobs_done <= '0;
    end else begin
        if (o_a_advance) begin
            vline <= {vline[LAT-2:0], a_valid_q};
        end
        wb_we[0] <= o_res_capture;
        wb_last[0] <= rt_last;
        for (int k = 1; k < RQ_LAT; k++) begin
            wb_we[k] <= wb_we[k-1];
            wb_last[k] <= wb_last[k-1];
        end
        if (o_res_capture) begin
            rt_row <= rt_last ? '0 : rt_row + 1'b1;
        end
        if (o_done) begin
            o_jobs_done <= o_jobs_done + 1'b1;
        end
    end
end

always_ff @(posedge i_clk) begin
    if (o_res_capture) begin
        wb_buf[0] <= q[rt_i].r_buf;
        wb_row[0] <= rt_row;
    end
    for (int k = 1; k < RQ_LAT; k++) begin
        wb_buf[k] <= wb_buf[k-1];
        wb_row[k] <= wb_row[k-1];
    end
end

// pointers and per-bank job counts
logic inc, dec, inc_bank, dec_bank;

assign inc = ld_start || ld_reuse;
assign inc_bank = ld_start ? ~cur_bank : cur_bank;
assign dec = rt_last;
assign dec_bank = q_bank[rt_i];

always_ff @(posedge i_clk) begin
    if (!i_rstn) begin
        {wp, lp, ip, rp} <= '0;
        bank_jobs[0] <= '0;
        bank_jobs[1] <= '0;
    end else begin
        if (i_push && !full) begin
            wp <= wp + 1'b1;
        end
        if (ld_reuse || ld_last_q) begin
            lp <= lp + 1'b1;
        end
        if (is_start) begin
            ip <= ip + 1'b1;
        end
        if (rt_last) begin
            rp <= rp + 1'b1;
        end
        for (int b = 0; b < 2; b++) begin
            bank_jobs[b] <= bank_jobs[b] + PW'(inc && inc_bank == 1'(b)) - PW'(dec && dec_bank == 1'(b));
        end
    end
end

if (p_buf_rows != p_w_slots * p_N || p_row_addr_w != p_slot_w + KW) begin : g_bad_geometry
    $error("array_scheduler: a buffer must hold a whole number of power-of-two weight slots");
end

`ifndef SYNTHESIS
always_ff @(posedge i_clk) begin
    if (i_rstn) begin
        assert (PW'(wp - rp) <= PW'(D)) else $error("queue overfilled");
        assert (PW'(lp - rp) <= PW'(wp - rp)) else $error("load stage passed the push pointer");
        assert (PW'(ip - rp) <= PW'(lp - rp)) else $error("issue stage passed the load stage");
        assert (!(o_res_capture && rp == ip)) else $error("a result left the array with no job issued");
        assert (!(dec && bank_jobs[dec_bank] == '0)) else $error("weight bank count underflow");
    end
end

logic [1:0] w_loaded_q;
always_ff @(posedge i_clk) begin
    w_loaded_q <= {o_w_load && o_w_sel, o_w_load && !o_w_sel};
end
always_ff @(posedge i_clk) begin
    if (i_rstn && a_valid_q) begin
        assert (!(o_w_load && o_w_sel == a_sel_q) && !w_loaded_q[a_sel_q])
        else $error("a row entered the array within 2 cycles of a load into its bank %0d", a_sel_q);
    end
end
`endif

endmodule
`default_nettype wire
