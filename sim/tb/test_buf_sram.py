import cocotb
from cocotb.clock import Clock
from cocotb.triggers import FallingEdge, RisingEdge, Timer

@cocotb.test()
async def host_write_read_and_core_ownership(dut):
    cocotb.start_soon(Clock(dut.i_clk, 10, unit="ns").start())
    dut.i_busy.value = 0
    dut.i_core_re.value = 0
    dut.i_core_addr.value = 0
    dut.i_host_en.value = 0
    dut.i_host_we.value = 0
    dut.i_host_addr.value = 0
    dut.i_host_wdata.value = 0
    dut.i_host_wmask.value = 0
    await Timer(20, unit="ns")

    word = 0x7766554433221100
    await FallingEdge(dut.i_clk)
    dut.i_host_en.value = 1
    dut.i_host_we.value = 1
    dut.i_host_addr.value = 9
    dut.i_host_wdata.value = word
    dut.i_host_wmask.value = (1 << 64) - 1
    await RisingEdge(dut.i_clk)
    await Timer(1, unit="ps")
    await FallingEdge(dut.i_clk)
    dut.i_host_en.value = 0
    dut.i_host_we.value = 0

    dut.i_host_en.value = 1
    dut.i_host_addr.value = 9
    await RisingEdge(dut.i_clk)
    await Timer(1, unit="ps")
    assert int(dut.o_host_rvalid.value) == 1
    assert int(dut.o_host_rdata.value) == word
    await FallingEdge(dut.i_clk)
    dut.i_host_en.value = 0

    dut.i_busy.value = 1
    dut.i_host_en.value = 1
    dut.i_core_re.value = 1
    dut.i_core_addr.value = 9
    await Timer(1, unit="ps")
    assert int(dut.o_host_blocked.value) == 1
    assert int(dut.o_core_blocked.value) == 0
    await RisingEdge(dut.i_clk)
    await Timer(1, unit="ps")
    assert int(dut.o_core_rdata.value) == word

