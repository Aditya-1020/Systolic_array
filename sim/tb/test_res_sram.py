"""Run with TOPLEVEL=res_sram."""
import cocotb
from cocotb.clock import Clock
from cocotb.triggers import FallingEdge, RisingEdge, Timer


def signed19(value):
    value &= (1 << 19) - 1
    return value - (1 << 19) if value & (1 << 18) else value


@cocotb.test()
async def lockstep_write_and_host_column_reads(dut):
    cocotb.start_soon(Clock(dut.i_clk, 10, unit="ns").start())
    dut.i_busy.value = 1
    dut.i_core_we.value = 0
    dut.i_core_row.value = 0
    dut.i_core_data.value = 0
    dut.i_host_re.value = 0
    dut.i_host_row.value = 0
    dut.i_host_col.value = 0
    await Timer(20, unit="ns")

    vals = [-100, -1, 0, 1, 2, 127, 300, -262144]
    packed = 0
    for col, val in enumerate(vals):
        packed |= (val & ((1 << 19) - 1)) << (col * 19)
    await FallingEdge(dut.i_clk)
    dut.i_core_we.value = 1
    dut.i_core_data.value = packed
    await RisingEdge(dut.i_clk)
    await Timer(1, unit="ps")
    await FallingEdge(dut.i_clk)
    dut.i_core_we.value = 0
    dut.i_busy.value = 0

    for col, val in enumerate(vals):
        await FallingEdge(dut.i_clk)
        dut.i_host_re.value = 1
        dut.i_host_row.value = 0
        dut.i_host_col.value = col
        await RisingEdge(dut.i_clk)
        await Timer(1, unit="ps")
        assert int(dut.o_host_rvalid.value) == 1
        got = int(dut.o_host_rdata.value)
        assert got == (signed19(val) & 0xFFFF_FFFF), (col, val, hex(got))
        await FallingEdge(dut.i_clk)
        dut.i_host_re.value = 0
