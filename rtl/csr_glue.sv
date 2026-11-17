`default_nettype none
module csr_glue (
    input logic i_clk,
    input logic i_rstn,

    input sys_csr_pkg::sys_csr__out_t i_hwif_out,
    output sys_csr_pkg::sys_csr__in_t o_hwif_in,

    input logic i_busy,
    input logic i_done,
    input logic i_err,
    input logic i_job_accept,
    input logic i_job_done,
    input logic i_cnt_cycle,
    input logic i_cnt_active,
    input logic [1:0] i_cnt_sram_rd,
    input logic i_cnt_sram_wr,

    input logic i_apb_psel,
    input logic i_apb_penable,
    input logic i_apb_pwrite,
    input logic [15:0] i_apb_paddr,
    input logic [31:0] i_apb_pwdata,
    input logic [3:0] i_apb_pstrb,
    input logic i_apb_pready,

    output logic o_irq
);
logic done_shadow_q;
logic err_shadow_q;
logic irq_q;
logic status_w1c;
logic clr_done;
logic clr_err;
logic done_next;
logic err_next;

assign status_w1c = i_apb_psel && i_apb_penable && i_apb_pwrite && i_apb_pready && (i_apb_paddr[15:2] == 14'h2) && i_apb_pstrb[0];
assign clr_done = status_w1c && i_apb_pwdata[1];
assign clr_err = status_w1c && i_apb_pwdata[2];
assign done_next = i_done ? 1'b1 : (clr_done ? 1'b0 : done_shadow_q);
assign err_next = i_err ? 1'b1 : (clr_err ? 1'b0 : err_shadow_q);

always_ff @(posedge i_clk or negedge i_rstn) begin
    if (!i_rstn) begin
        done_shadow_q <= 1'b0;
        err_shadow_q <= 1'b0;
        irq_q <= 1'b0;
    end else begin
        done_shadow_q <= done_next;
        err_shadow_q <= err_next;
        irq_q <= i_hwif_out.CTRL.IRQ_EN.value && (done_next || err_next);
    end
end
assign o_irq = irq_q;

always_comb begin
    o_hwif_in = '{default: '0};

    o_hwif_in.STATUS.BUSY.next = i_busy;
    o_hwif_in.STATUS.DONE.next = i_done;
    o_hwif_in.STATUS.DONE.we = i_done;
    o_hwif_in.STATUS.ERR.next = i_err;
    o_hwif_in.STATUS.ERR.we = i_err;

    o_hwif_in.PERF.CYCLE_COUNT.COUNT.next = i_hwif_out.PERF.CYCLE_COUNT.COUNT.value;
    o_hwif_in.PERF.CYCLE_COUNT.COUNT.hwclr = i_job_accept;
    o_hwif_in.PERF.CYCLE_COUNT.COUNT.incr = i_cnt_cycle;

    o_hwif_in.PERF.ACTIVE_CYCLES.COUNT.next = i_hwif_out.PERF.ACTIVE_CYCLES.COUNT.value;
    o_hwif_in.PERF.ACTIVE_CYCLES.COUNT.hwclr = i_job_accept;
    o_hwif_in.PERF.ACTIVE_CYCLES.COUNT.incr = i_cnt_active;

    o_hwif_in.PERF.STALL_CYCLES.COUNT.next = i_hwif_out.PERF.STALL_CYCLES.COUNT.value;
    o_hwif_in.PERF.STALL_CYCLES.COUNT.hwclr = i_job_accept;
    o_hwif_in.PERF.STALL_CYCLES.COUNT.incr = 1'b0;

    o_hwif_in.PERF.JOB_COUNT.COUNT.next = i_hwif_out.PERF.JOB_COUNT.COUNT.value;
    o_hwif_in.PERF.JOB_COUNT.COUNT.incr = i_job_done;

    o_hwif_in.PERF.SRAM_READS.COUNT.next = i_hwif_out.PERF.SRAM_READS.COUNT.value;
    o_hwif_in.PERF.SRAM_READS.COUNT.hwclr = i_job_accept;
    o_hwif_in.PERF.SRAM_READS.COUNT.incr = |i_cnt_sram_rd;
    o_hwif_in.PERF.SRAM_READS.COUNT.incrvalue = i_cnt_sram_rd;

    o_hwif_in.PERF.SRAM_WRITES.COUNT.next = i_hwif_out.PERF.SRAM_WRITES.COUNT.value;
    o_hwif_in.PERF.SRAM_WRITES.COUNT.hwclr = i_job_accept;
    o_hwif_in.PERF.SRAM_WRITES.COUNT.incr = i_cnt_sram_wr;
    o_hwif_in.PERF.SRAM_WRITES.COUNT.incrvalue = {1'b0, i_cnt_sram_wr};
end
endmodule
`default_nettype wire
