`default_nettype none
module ctrl_fsm (
    input logic i_clk,
    input logic i_rstn,

    input logic i_start,
    input logic i_w_load,
    input logic [15:0] i_waddr,
    input logic [15:0] i_aaddr,
    input logic [15:0] i_caddr,
    input logic [15:0] i_rows,

    input logic i_wbuf_wr,
    input logic i_abuf_wr,

    output logic o_busy,
    output logic o_w_re,
    output logic [5:0] o_w_addr,
    output logic o_a_re,
    output logic [5:0] o_a_addr,
    output logic o_r_we,
    output logic [5:0] o_r_row,

    output logic o_w_load,
    output logic o_a_advance,

    output logic o_job_accept,
    output logic o_done,
    output logic o_err,
    output logic o_job_done,
    output logic o_cnt_cycle,
    output logic o_cnt_active,
    output logic [1:0] o_cnt_sram_rd,
    output logic o_cnt_sram_wr
);
typedef enum logic [2:0] {S_IDLE, S_CHECK, S_WLOAD, S_RUN, S_DRAIN, S_FINISH} state_t;
state_t state_q;

logic wbuf_wr_q, abuf_wr_q, w_loaded_q;

logic [15:0] waddr_q;
logic [15:0] aaddr_q;
logic [15:0] caddr_q;
logic [15:0] rows_q;
logic [3:0] wload_count_q;
logic [15:0] job_cycle_q;

logic check_bad;
logic [16:0] w_end;
logic [16:0] a_end;
logic [16:0] c_end;
logic [16:0] p_rows_end;

assign w_end = {1'b0, i_waddr} + 17'd8;
assign a_end = {1'b0, i_aaddr} + {1'b0, i_rows};
assign c_end = {1'b0, i_caddr} + {1'b0, i_rows};
assign p_rows_end = {1'b0, i_rows};

always_comb begin
    check_bad = 1'b0;
    if (i_w_load && !wbuf_wr_q)
        check_bad = 1'b1;
    if (!i_w_load && !w_loaded_q)
        check_bad = 1'b1;
    if ((i_rows == 16'd0) && !i_w_load)
        check_bad = 1'b1;
    if ((i_rows != 16'd0) && !abuf_wr_q)
        check_bad = 1'b1;
    if (p_rows_end > 17'd64)
        check_bad = 1'b1;
    if (w_end > 17'd64)
        check_bad = 1'b1;
    if (a_end > 17'd64)
        check_bad = 1'b1;
    if (c_end > 17'd64)
        check_bad = 1'b1;
end

assign o_job_accept = (state_q == S_CHECK) && !check_bad;
assign o_err = ((state_q == S_CHECK) && check_bad) || (i_start && (state_q != S_IDLE));
assign o_done = (state_q == S_FINISH);
assign o_job_done = o_done;
assign o_w_re = (state_q == S_WLOAD) && (wload_count_q < 4'd8);
assign o_w_addr = waddr_q[5:0] + wload_count_q[2:0];
assign o_a_re = (state_q == S_RUN) && (job_cycle_q < rows_q);
assign o_a_addr = aaddr_q[5:0] + job_cycle_q[5:0];

always_comb begin
    o_r_we = 1'b0;
    o_r_row = caddr_q[5:0];
    if (((state_q == S_RUN) || (state_q == S_DRAIN)) &&
        (job_cycle_q >= (sys_pkg::p_total_lat + 1)) &&
        (job_cycle_q < (sys_pkg::p_total_lat + 1 + rows_q))) begin
        o_r_we = 1'b1;
        o_r_row = caddr_q[5:0] + (job_cycle_q - (sys_pkg::p_total_lat + 1));
    end
end

assign o_cnt_cycle = o_busy;
assign o_cnt_active = o_a_advance;
assign o_cnt_sram_rd = {1'b0, o_w_re} + {1'b0, o_a_re};
assign o_cnt_sram_wr = o_r_we;

always_ff @(posedge i_clk or negedge i_rstn) begin
    if (!i_rstn) begin
        state_q <= S_IDLE;
        o_busy <= 1'b0;
        wbuf_wr_q <= 1'b0;
        abuf_wr_q <= 1'b0;
        w_loaded_q <= 1'b0;
        o_w_load <= 1'b0;
        o_a_advance <= 1'b0;
    end else begin
        o_w_load <= o_w_re;
        if ((state_q == S_RUN) || (state_q == S_DRAIN)) begin
            o_a_advance <= ((job_cycle_q + 16'd1) >= 16'd1) && ((job_cycle_q + 16'd1) <= (rows_q + sys_pkg::p_total_lat - 1));
        end else begin
            o_a_advance <= 1'b0;
        end

        if (i_wbuf_wr)
            wbuf_wr_q <= 1'b1;
        if (i_abuf_wr)
            abuf_wr_q <= 1'b1;

        case (state_q)
            S_IDLE: begin
                o_busy <= 1'b0;
                if (i_start)
                    state_q <= S_CHECK;
            end

            S_CHECK: begin
                waddr_q <= i_waddr;
                aaddr_q <= i_aaddr;
                caddr_q <= i_caddr;
                rows_q <= i_rows;
                if (check_bad) begin
                    state_q <= S_IDLE;
                    o_busy <= 1'b0;
                end else begin
                    o_busy <= 1'b1;
                    job_cycle_q <= 16'd0;
                    if (i_w_load) begin
                        wbuf_wr_q <= 1'b0;
                        w_loaded_q <= 1'b0;
                        wload_count_q <= 4'd0;
                        state_q <= S_WLOAD;
                    end else begin
                        if (i_rows != 16'd0)
                            abuf_wr_q <= 1'b0;
                        state_q <= S_RUN;
                    end
                end
            end

            S_WLOAD: begin
                if (wload_count_q < 4'd8) begin
                    wload_count_q <= wload_count_q + 4'd1;
                end else begin
                    w_loaded_q <= 1'b1;
                    if (rows_q == 16'd0) begin
                        state_q <= S_FINISH;
                    end else begin
                        abuf_wr_q <= 1'b0;
                        job_cycle_q <= 16'd0;
                        state_q <= S_RUN;
                    end
                end
            end

            S_RUN: begin
                job_cycle_q <= job_cycle_q + 16'd1;
                if (job_cycle_q == (rows_q - 16'd1))
                    state_q <= S_DRAIN;
            end

            S_DRAIN: begin
                job_cycle_q <= job_cycle_q + 16'd1;
                if (job_cycle_q == (sys_pkg::p_total_lat + rows_q))
                    state_q <= S_FINISH;
            end

            S_FINISH: begin
                o_busy <= 1'b0;
                state_q <= S_IDLE;
            end

            default: begin
                state_q <= S_IDLE;
                o_busy <= 1'b0;
            end
        endcase
    end
end

`ifndef SYNTHESIS
    a_core_busy_in_active_states: assert property (@(posedge i_clk)
        (state_q inside {S_WLOAD, S_RUN, S_DRAIN, S_FINISH}) |-> o_busy)
        else $error("ctrl_fsm: active state without buffer ownership");
    a_no_write_outside_busy: assert property (@(posedge i_clk)
        o_r_we |-> o_busy)
        else $error("ctrl_fsm: result write without core ownership");
`endif
endmodule
`default_nettype wire
