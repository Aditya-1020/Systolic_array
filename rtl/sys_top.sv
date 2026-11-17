`default_nettype none
module sys_top (
    input logic i_pclk,
    input logic i_cclk,
    input logic i_rstn,

    input logic s_apb_psel,
    input logic s_apb_penable,
    input logic s_apb_pwrite,
    input logic [15:0] s_apb_paddr,
    input logic [31:0] s_apb_pwdata,
    input logic [3:0] s_apb_pstrb,
    output logic s_apb_pready,
    output logic [31:0] s_apb_prdata,
    output logic s_apb_pslverr,

    output logic o_irq
);
logic p_rstn;
logic c_rstn;
reset_sync u_p_reset_sync (.clk(i_pclk), .arstn(i_rstn), .rstn_sync(p_rstn));
reset_sync u_c_reset_sync (.clk(i_cclk), .arstn(i_rstn), .rstn_sync(c_rstn));

logic m_psel, m_penable, m_pwrite;
logic [15:0] m_paddr;
logic [31:0] m_pwdata;
logic [3:0] m_pstrb;
logic m_pready, m_pslverr;
logic [31:0] m_prdata;

apb_cdc u_apb_cdc (
    .i_pclk(i_pclk), .i_prstn(p_rstn),
    .s_apb_psel(s_apb_psel), .s_apb_penable(s_apb_penable),
    .s_apb_pwrite(s_apb_pwrite), .s_apb_paddr(s_apb_paddr),
    .s_apb_pwdata(s_apb_pwdata), .s_apb_pstrb(s_apb_pstrb),
    .s_apb_pready(s_apb_pready), .s_apb_prdata(s_apb_prdata),
    .s_apb_pslverr(s_apb_pslverr),
    .i_cclk(i_cclk), .i_crstn(c_rstn),
    .m_apb_psel(m_psel), .m_apb_penable(m_penable), .m_apb_pwrite(m_pwrite),
    .m_apb_paddr(m_paddr), .m_apb_pwdata(m_pwdata), .m_apb_pstrb(m_pstrb),
    .m_apb_pready(m_pready), .m_apb_prdata(m_prdata), .m_apb_pslverr(m_pslverr)
);

logic csr_psel, csr_penable, csr_pwrite;
logic [15:0] csr_paddr;
logic [31:0] csr_pwdata;
logic [3:0] csr_pstrb;
logic csr_pready, csr_pslverr;
logic [31:0] csr_prdata;

logic mem_psel, mem_penable, mem_pwrite;
logic [15:0] mem_paddr;
logic [31:0] mem_pwdata;
logic [3:0] mem_pstrb;
logic mem_pready, mem_pslverr;
logic [31:0] mem_prdata;

apb_xbar u_apb_xbar (
    .i_m_psel(m_psel), .i_m_penable(m_penable), .i_m_pwrite(m_pwrite),
    .i_m_paddr(m_paddr), .i_m_pwdata(m_pwdata), .i_m_pstrb(m_pstrb),
    .o_m_pready(m_pready), .o_m_prdata(m_prdata), .o_m_pslverr(m_pslverr),
    .o_csr_psel(csr_psel), .o_csr_penable(csr_penable), .o_csr_pwrite(csr_pwrite),
    .o_csr_paddr(csr_paddr), .o_csr_pwdata(csr_pwdata), .o_csr_pstrb(csr_pstrb),
    .i_csr_pready(csr_pready), .i_csr_prdata(csr_prdata), .i_csr_pslverr(csr_pslverr),
    .o_mem_psel(mem_psel), .o_mem_penable(mem_penable), .o_mem_pwrite(mem_pwrite),
    .o_mem_paddr(mem_paddr), .o_mem_pwdata(mem_pwdata), .o_mem_pstrb(mem_pstrb),
    .i_mem_pready(mem_pready), .i_mem_prdata(mem_prdata), .i_mem_pslverr(mem_pslverr)
);

apb4_intf #(.ADDR_WIDTH(16), .DATA_WIDTH(32)) csr_apb();
assign csr_apb.PSEL = csr_psel;
assign csr_apb.PENABLE = csr_penable;
assign csr_apb.PWRITE = csr_pwrite;
assign csr_apb.PADDR = csr_paddr;
assign csr_apb.PWDATA = csr_pwdata;
assign csr_apb.PSTRB = csr_pstrb;
assign csr_pready = csr_apb.PREADY;
assign csr_prdata = csr_apb.PRDATA;
assign csr_pslverr = csr_apb.PSLVERR;

sys_csr_pkg::sys_csr__in_t csr_hwif_in;
sys_csr_pkg::sys_csr__out_t csr_hwif_out;

sys_csr u_sys_csr (
    .clk(i_cclk), .rst(~c_rstn), .s_apb(csr_apb),
    .hwif_in(csr_hwif_in), .hwif_out(csr_hwif_out)
);

logic w_host_en, w_host_we;
logic [5:0] w_host_addr;
logic [63:0] w_host_wdata, w_host_wmask, w_host_rdata;
logic w_host_rvalid;

logic a_host_en, a_host_we;
logic [5:0] a_host_addr;
logic [63:0] a_host_wdata, a_host_wmask, a_host_rdata;
logic a_host_rvalid;

logic r_host_re;
logic [5:0] r_host_row;
logic [2:0] r_host_col;
logic [31:0] r_host_rdata;
logic r_host_rvalid;
logic wbuf_wr, abuf_wr;
logic busy;

host_mem_bridge u_host_mem_bridge (
    .i_clk(i_cclk), .i_rstn(c_rstn), .i_busy(busy),
    .s_apb_psel(mem_psel), .s_apb_penable(mem_penable), .s_apb_pwrite(mem_pwrite),
    .s_apb_paddr(mem_paddr), .s_apb_pwdata(mem_pwdata), .s_apb_pstrb(mem_pstrb),
    .s_apb_pready(mem_pready), .s_apb_prdata(mem_prdata), .s_apb_pslverr(mem_pslverr),
    .o_w_host_en(w_host_en), .o_w_host_we(w_host_we), .o_w_host_addr(w_host_addr),
    .o_w_host_wdata(w_host_wdata), .o_w_host_wmask(w_host_wmask),
    .i_w_host_rdata(w_host_rdata), .i_w_host_rvalid(w_host_rvalid),
    .o_a_host_en(a_host_en), .o_a_host_we(a_host_we), .o_a_host_addr(a_host_addr),
    .o_a_host_wdata(a_host_wdata), .o_a_host_wmask(a_host_wmask),
    .i_a_host_rdata(a_host_rdata), .i_a_host_rvalid(a_host_rvalid),
    .o_r_host_re(r_host_re), .o_r_host_row(r_host_row), .o_r_host_col(r_host_col),
    .i_r_host_rdata(r_host_rdata), .i_r_host_rvalid(r_host_rvalid),
    .o_wbuf_wr(wbuf_wr), .o_abuf_wr(abuf_wr)
);

logic done, err, job_accept, job_done;
logic cnt_cycle, cnt_active;
logic [1:0] cnt_sram_rd;
logic cnt_sram_wr;

sys_core u_sys_core (
    .i_clk(i_cclk), .i_rstn(c_rstn),
    .i_start(csr_hwif_out.CTRL.START.value),
    .i_w_load(csr_hwif_out.CTRL.W_LOAD.value),
    .i_waddr(csr_hwif_out.WADDR.ADDR.value),
    .i_aaddr(csr_hwif_out.AADDR.ADDR.value),
    .i_caddr(csr_hwif_out.CADDR.ADDR.value),
    .i_rows(csr_hwif_out.COUNT.ROWS.value),
    .i_wbuf_wr(wbuf_wr), .i_abuf_wr(abuf_wr),
    .o_busy(busy), .o_done(done), .o_err(err),
    .o_job_accept(job_accept), .o_job_done(job_done),
    .o_cnt_cycle(cnt_cycle), .o_cnt_active(cnt_active),
    .o_cnt_sram_rd(cnt_sram_rd), .o_cnt_sram_wr(cnt_sram_wr),
    .i_w_host_en(w_host_en), .i_w_host_we(w_host_we), .i_w_host_addr(w_host_addr),
    .i_w_host_wdata(w_host_wdata), .i_w_host_wmask(w_host_wmask),
    .o_w_host_rdata(w_host_rdata), .o_w_host_rvalid(w_host_rvalid),
    .i_a_host_en(a_host_en), .i_a_host_we(a_host_we), .i_a_host_addr(a_host_addr),
    .i_a_host_wdata(a_host_wdata), .i_a_host_wmask(a_host_wmask),
    .o_a_host_rdata(a_host_rdata), .o_a_host_rvalid(a_host_rvalid),
    .i_r_host_re(r_host_re), .i_r_host_row(r_host_row), .i_r_host_col(r_host_col),
    .o_r_host_rdata(r_host_rdata), .o_r_host_rvalid(r_host_rvalid)
);

logic irq_cclk;
csr_glue u_csr_glue (
    .i_clk(i_cclk), .i_rstn(c_rstn),
    .i_hwif_out(csr_hwif_out), .o_hwif_in(csr_hwif_in),
    .i_busy(busy), .i_done(done), .i_err(err),
    .i_job_accept(job_accept), .i_job_done(job_done),
    .i_cnt_cycle(cnt_cycle), .i_cnt_active(cnt_active),
    .i_cnt_sram_rd(cnt_sram_rd), .i_cnt_sram_wr(cnt_sram_wr),
    .i_apb_psel(m_psel), .i_apb_penable(m_penable), .i_apb_pwrite(m_pwrite),
    .i_apb_paddr(m_paddr), .i_apb_pwdata(m_pwdata), .i_apb_pstrb(m_pstrb),
    .i_apb_pready(m_pready), .o_irq(irq_cclk)
);

cdc_sync_bit u_irq_sync (.clk(i_pclk), .rstn(p_rstn), .i_async(irq_cclk), .o_sync(o_irq));
endmodule
`default_nettype wire
