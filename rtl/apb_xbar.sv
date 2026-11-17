`default_nettype none
module apb_xbar (
    input logic i_m_psel,
    input logic i_m_penable,
    input logic i_m_pwrite,
    input logic [15:0] i_m_paddr,
    input logic [31:0] i_m_pwdata,
    input logic [3:0] i_m_pstrb,
    output logic o_m_pready,
    output logic [31:0] o_m_prdata,
    output logic o_m_pslverr,

    output logic o_csr_psel,
    output logic o_csr_penable,
    output logic o_csr_pwrite,
    output logic [15:0] o_csr_paddr,
    output logic [31:0] o_csr_pwdata,
    output logic [3:0] o_csr_pstrb,
    input logic i_csr_pready,
    input logic [31:0] i_csr_prdata,
    input logic i_csr_pslverr,

    output logic o_mem_psel,
    output logic o_mem_penable,
    output logic o_mem_pwrite,
    output logic [15:0] o_mem_paddr,
    output logic [31:0] o_mem_pwdata,
    output logic [3:0] o_mem_pstrb,
    input logic i_mem_pready,
    input logic [31:0] i_mem_prdata,
    input logic i_mem_pslverr
);
logic l_addr_bad, l_sel_csr, l_sel_mem;

assign l_addr_bad = (|i_m_paddr[15:14]) || ((i_m_paddr[13:12] == 2'd0) && (|i_m_paddr[11:6]));
assign l_sel_csr = !l_addr_bad && (i_m_paddr[13:12] == 2'd0);
assign l_sel_mem = !l_addr_bad && (i_m_paddr[13:12] != 2'd0);

assign o_csr_psel = i_m_psel && l_sel_csr;
assign o_mem_psel = i_m_psel && l_sel_mem;

assign o_csr_penable = i_m_penable;
assign o_csr_pwrite = i_m_pwrite;
assign o_csr_paddr = i_m_paddr;
assign o_csr_pwdata = i_m_pwdata;
assign o_csr_pstrb = i_m_pstrb;

assign o_mem_penable = i_m_penable;
assign o_mem_pwrite = i_m_pwrite;
assign o_mem_paddr = i_m_paddr;
assign o_mem_pwdata = i_m_pwdata;
assign o_mem_pstrb = i_m_pstrb;

always_comb begin
    o_m_pready = 1'b0;
    o_m_prdata = '0;
    o_m_pslverr = 1'b0;
    if (i_m_psel && l_addr_bad) begin
        o_m_pready = i_m_penable;
        o_m_pslverr = i_m_penable;
    end else if (i_m_psel && l_sel_csr) begin
        o_m_pready = i_csr_pready;
        o_m_prdata = i_csr_prdata;
        o_m_pslverr = i_csr_pslverr;
    end else if (i_m_psel && l_sel_mem) begin
        o_m_pready = i_mem_pready;
        o_m_prdata = i_mem_prdata;
        o_m_pslverr = i_mem_pslverr;
    end
end
endmodule
`default_nettype wire
