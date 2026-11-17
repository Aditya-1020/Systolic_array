`default_nettype none
module sys_core (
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
    output logic o_done,
    output logic o_err,
    output logic o_job_accept,
    output logic o_job_done,
    output logic o_cnt_cycle,
    output logic o_cnt_active,
    output logic [1:0] o_cnt_sram_rd,
    output logic o_cnt_sram_wr,

    input logic i_w_host_en,
    input logic i_w_host_we,
    input logic [5:0] i_w_host_addr,
    input logic [63:0] i_w_host_wdata,
    input logic [63:0] i_w_host_wmask,
    output wire [63:0] o_w_host_rdata,
    output logic o_w_host_rvalid,

    input logic i_a_host_en,
    input logic i_a_host_we,
    input logic [5:0] i_a_host_addr,
    input logic [63:0] i_a_host_wdata,
    input logic [63:0] i_a_host_wmask,
    output wire [63:0] o_a_host_rdata,
    output logic o_a_host_rvalid,

    input logic i_r_host_re,
    input logic [5:0] i_r_host_row,
    input logic [2:0] i_r_host_col,
    output logic [31:0] o_r_host_rdata,
    output logic o_r_host_rvalid
);
    logic w_re;
    logic [5:0] w_addr;
    logic a_re;
    logic [5:0] a_addr;
    logic r_we;
    logic [5:0] r_row;
    logic w_load;
    logic a_advance;

    wire [63:0] w_core_rdata;
    wire [63:0] a_core_rdata;
    logic [sys_pkg::p_N*sys_pkg::p_ACC_W-1:0] c_data;

    ctrl_fsm u_ctrl_fsm (
        .i_clk(i_clk), .i_rstn(i_rstn),
        .i_start(i_start), .i_w_load(i_w_load), .i_waddr(i_waddr),
        .i_aaddr(i_aaddr), .i_caddr(i_caddr), .i_rows(i_rows),
        .i_wbuf_wr(i_wbuf_wr), .i_abuf_wr(i_abuf_wr),
        .o_busy(o_busy), .o_w_re(w_re), .o_w_addr(w_addr),
        .o_a_re(a_re), .o_a_addr(a_addr), .o_r_we(r_we), .o_r_row(r_row),
        .o_w_load(w_load), .o_a_advance(a_advance),
        .o_job_accept(o_job_accept), .o_done(o_done), .o_err(o_err),
        .o_job_done(o_job_done), .o_cnt_cycle(o_cnt_cycle),
        .o_cnt_active(o_cnt_active), .o_cnt_sram_rd(o_cnt_sram_rd),
        .o_cnt_sram_wr(o_cnt_sram_wr)
    );

    buf_sram #(.p_DEPTH(sys_pkg::p_wbuf_depth)) u_wbuf (
        .i_clk(i_clk), .i_busy(o_busy),
        .i_core_re(w_re), .i_core_addr(w_addr), .o_core_rdata(w_core_rdata),
        .i_host_en(i_w_host_en), .i_host_we(i_w_host_we), .i_host_addr(i_w_host_addr),
        .i_host_wdata(i_w_host_wdata), .i_host_wmask(i_w_host_wmask),
        .o_host_rdata(o_w_host_rdata), .o_host_rvalid(o_w_host_rvalid),
        .o_host_blocked(), .o_core_blocked()
    );

    buf_sram #(.p_DEPTH(sys_pkg::p_abuf_depth)) u_abuf (
        .i_clk(i_clk), .i_busy(o_busy),
        .i_core_re(a_re), .i_core_addr(a_addr), .o_core_rdata(a_core_rdata),
        .i_host_en(i_a_host_en), .i_host_we(i_a_host_we), .i_host_addr(i_a_host_addr),
        .i_host_wdata(i_a_host_wdata), .i_host_wmask(i_a_host_wmask),
        .o_host_rdata(o_a_host_rdata), .o_host_rvalid(o_a_host_rvalid),
        .o_host_blocked(), .o_core_blocked()
    );

    systolic_array #(
        .N(sys_pkg::p_N), .DW(sys_pkg::p_DW), .ACC_W(sys_pkg::p_ACC_W)
    ) u_systolic_array (
        .i_clk(i_clk), .i_w_load(w_load), .i_w_data(w_core_rdata),
        .i_a_advance(a_advance), .i_a_data(a_core_rdata), .o_c_data(c_data)
    );

    res_sram #(
        .p_N(sys_pkg::p_N), .p_ACC_W(sys_pkg::p_ACC_W), .p_ROWS(sys_pkg::p_rbuf_depth)
    ) u_res_sram (
        .i_clk(i_clk), .i_busy(o_busy),
        .i_core_we(r_we), .i_core_row(r_row), .i_core_data(c_data),
        .i_host_re(i_r_host_re), .i_host_row(i_r_host_row), .i_host_col(i_r_host_col),
        .o_host_rdata(o_r_host_rdata), .o_host_rvalid(o_r_host_rvalid),
        .o_host_blocked(), .o_core_blocked()
    );
endmodule
`default_nettype wire
