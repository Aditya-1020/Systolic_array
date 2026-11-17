"""Run with TOPLEVEL=host_mem_bridge."""
import cocotb
from cocotb.clock import Clock
from cocotb.triggers import FallingEdge, RisingEdge, Timer


@cocotb.test()
async def writes_strobes_and_rejects(dut):
    cocotb.start_soon(Clock(dut.i_clk, 10, unit="ns").start())
    dut.i_rstn.value = 0
    dut.i_busy.value = 0
    dut.s_apb_psel.value = 0
    dut.s_apb_penable.value = 0
    dut.s_apb_pwrite.value = 0
    dut.s_apb_paddr.value = 0
    dut.s_apb_pwdata.value = 0
    dut.s_apb_pstrb.value = 0
    for name in ("i_w_host_rdata", "i_a_host_rdata"):
        getattr(dut, name).value = 0
    for name in ("i_w_host_rvalid", "i_a_host_rvalid", "i_r_host_rvalid"):
        getattr(dut, name).value = 0
    dut.i_r_host_rdata.value = 0
    await Timer(30, unit="ns")
    dut.i_rstn.value = 1
    await RisingEdge(dut.i_clk)

    # Write lower half of the weight word with alternating byte strobes.
    await FallingEdge(dut.i_clk)
    dut.s_apb_psel.value = 1
    dut.s_apb_penable.value = 0
    dut.s_apb_pwrite.value = 1
    dut.s_apb_paddr.value = 0x1000
    dut.s_apb_pwdata.value = 0xAABBCCDD
    dut.s_apb_pstrb.value = 0b0101
    await RisingEdge(dut.i_clk)
    await FallingEdge(dut.i_clk)
    dut.s_apb_penable.value = 1
    await Timer(1, unit="ps")
    assert int(dut.o_w_host_en.value) == 1
    assert int(dut.o_w_host_we.value) == 1
    assert int(dut.o_w_host_addr.value) == 0
    assert int(dut.o_w_host_wdata.value) == 0xAABBCCDDAABBCCDD
    assert int(dut.o_w_host_wmask.value) == 0x0000000000FF00FF
    assert int(dut.o_wbuf_wr.value) == 1
    assert int(dut.s_apb_pready.value) == 1
    assert int(dut.s_apb_pslverr.value) == 0
    await RisingEdge(dut.i_clk)
    await FallingEdge(dut.i_clk)
    dut.s_apb_psel.value = 0
    dut.s_apb_penable.value = 0

    # A result write is rejected and causes no result read request.
    dut.s_apb_psel.value = 1
    dut.s_apb_penable.value = 0
    dut.s_apb_pwrite.value = 1
    dut.s_apb_paddr.value = 0x3000
    dut.s_apb_pstrb.value = 0xF
    await RisingEdge(dut.i_clk)
    await FallingEdge(dut.i_clk)
    dut.s_apb_penable.value = 1
    await Timer(1, unit="ps")
    assert int(dut.s_apb_pready.value) == 1
    assert int(dut.s_apb_pslverr.value) == 1
    assert int(dut.o_r_host_re.value) == 0

    # Ownership and the out-of-window W/A address bits also reject.
    await RisingEdge(dut.i_clk)
    await FallingEdge(dut.i_clk)
    dut.s_apb_psel.value = 0
    dut.s_apb_penable.value = 0
    dut.i_busy.value = 1
    dut.s_apb_psel.value = 1
    dut.s_apb_penable.value = 0
    dut.s_apb_pwrite.value = 0
    dut.s_apb_paddr.value = 0x2000
    await RisingEdge(dut.i_clk)
    await FallingEdge(dut.i_clk)
    dut.s_apb_penable.value = 1
    await Timer(1, unit="ps")
    assert int(dut.s_apb_pready.value) == 1
    assert int(dut.s_apb_pslverr.value) == 1
    assert int(dut.o_a_host_en.value) == 0
