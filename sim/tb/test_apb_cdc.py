import random
import cocotb
from cocotb.clock import Clock
from cocotb.triggers import FallingEdge, RisingEdge, Timer
from helpers.model import APBMaster


@cocotb.test()
async def randomized_reads_writes_across_clock_domains(dut):
    pclk = Clock(dut.i_pclk, 10, unit="ns")
    cclk = Clock(dut.i_cclk, 25, unit="ns")
    cocotb.start_soon(pclk.start())
    cocotb.start_soon(cclk.start())

    dut.i_prstn.value = 0
    dut.i_crstn.value = 0
    dut.s_apb_psel.value = 0
    dut.s_apb_penable.value = 0
    dut.s_apb_pwrite.value = 0
    dut.s_apb_paddr.value = 0
    dut.s_apb_pwdata.value = 0
    dut.s_apb_pstrb.value = 0
    dut.m_apb_pready.value = 0
    dut.m_apb_prdata.value = 0
    dut.m_apb_pslverr.value = 0
    await Timer(50, unit="ns")
    dut.i_prstn.value = 1
    dut.i_crstn.value = 1
    await Timer(200, unit="ns")  # cclk-ready and pulse-synchronizer guard

    rng = random.Random(0xA5C0)
    pending = {"count": 0}

    async def downstream_slave():
        while True:
            await RisingEdge(dut.i_cclk)
            if int(dut.m_apb_psel.value) and int(dut.m_apb_penable.value):
                delay = rng.randrange(0, 5)
                for _ in range(delay):
                    await RisingEdge(dut.i_cclk)
                address = int(dut.m_apb_paddr.value)
                write = int(dut.m_apb_pwrite.value)
                wdata = int(dut.m_apb_pwdata.value)
                await FallingEdge(dut.i_cclk)
                dut.m_apb_prdata.value = (address ^ wdata ^ (0x5A5A0000 if write else 0xA5A50000)) & 0xFFFF_FFFF
                dut.m_apb_pslverr.value = (address >> 4) & 1
                dut.m_apb_pready.value = 1
                await RisingEdge(dut.i_cclk)
                pending["count"] += 1
                await FallingEdge(dut.i_cclk)
                dut.m_apb_pready.value = 0

    cocotb.start_soon(downstream_slave())
    apb = APBMaster(dut, dut.i_pclk, rng)

    for index in range(40):
        address = 0x1000 + 4 * rng.randrange(0, 64)
        if index & 1:
            data = rng.getrandbits(32)
            error = await apb.write(address, data, rng.randrange(1, 16))
            expected = (address >> 4) & 1
            assert error == expected
        else:
            value, error = await apb.read(address)
            expected = (address >> 4) & 1
            assert error == expected
            expected_data = (address ^ (0xA5A50000)) & 0xFFFF_FFFF
            assert value == expected_data
    assert pending["count"] == 40
