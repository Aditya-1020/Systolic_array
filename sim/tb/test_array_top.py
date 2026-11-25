"""array_pkg top-level regression. Run with TOPLEVEL=array_top."""
import cocotb
from cocotb.clock import Clock
from cocotb.triggers import FallingEdge, RisingEdge, Timer

from helpers.array_model import (
    A_BANKS,
    ACC_W,
    CTRL_IRQ_EN,
    CTRL_START,
    CSR_CTRL,
    CSR_DIM_M,
    CSR_STATUS,
    N,
    R_BANKS,
    STATUS_BUSY,
    STATUS_DONE,
    W_BANKS,
    dma_byte_addr,
    gemm_int8,
    identity_weights,
    make_activations,
    pack_i8_row,
    unpack_acc_row,
)


class ArrayApbMaster:
    def __init__(self, dut, clock):
        self.dut = dut
        self.clock = clock

    async def _transfer(self, address: int, *, write: bool, data: int = 0, strb: int = 0xF):
        d = self.dut
        await FallingEdge(self.clock)
        d.i_psel.value = 1
        d.i_penable.value = 0
        d.i_pwrite.value = int(write)
        d.i_paddr.value = address & 0xFFFFFFFF
        d.i_pwdata.value = data & 0xFFFFFFFF
        d.i_pstrb.value = strb & 0xF

        await RisingEdge(self.clock)
        await FallingEdge(self.clock)
        d.i_penable.value = 1

        while True:
            await RisingEdge(self.clock)
            await Timer(1, unit="ps")
            if int(d.o_pready.value):
                result = int(d.o_prdata.value)
                error = int(d.o_pslverr.value)
                break

        await FallingEdge(self.clock)
        d.i_psel.value = 0
        d.i_penable.value = 0
        d.i_pwrite.value = 0
        d.i_pstrb.value = 0
        return result, error

    async def write(self, address: int, data: int, strb: int = 0xF) -> int:
        _, error = await self._transfer(address, write=True, data=data, strb=strb)
        return error

    async def read(self, address: int) -> tuple[int, int]:
        return await self._transfer(address, write=False, strb=0)


class ArrayDmaMaster:
    def __init__(self, dut, clock):
        self.dut = dut
        self.clock = clock

    async def _idle_cmd(self):
        self.dut.i_cmd_valid.value = 0
        self.dut.i_cmd_rw.value = 0
        self.dut.i_cmd_addr.value = 0
        self.dut.i_cmd_wdata.value = 0

    async def write64(self, address: int, data: int):
        d = self.dut
        await FallingEdge(self.clock)
        while int(d.o_cmd_ready.value) == 0:
            await RisingEdge(self.clock)
            await FallingEdge(self.clock)

        d.i_cmd_valid.value = 1
        d.i_cmd_rw.value = 1
        d.i_cmd_addr.value = address & 0xFFFFFFFF
        d.i_cmd_wdata.value = data & ((1 << 64) - 1)
        await RisingEdge(self.clock)
        await Timer(1, unit="ps")
        d.i_cmd_valid.value = 0

        while int(d.o_cmd_ready.value) == 0:
            await RisingEdge(self.clock)
            await Timer(1, unit="ps")

    async def read64(self, address: int) -> int:
        d = self.dut
        await FallingEdge(self.clock)
        while int(d.o_cmd_ready.value) == 0:
            await RisingEdge(self.clock)
            await FallingEdge(self.clock)

        d.i_cmd_valid.value = 1
        d.i_cmd_rw.value = 0
        d.i_cmd_addr.value = address & 0xFFFFFFFF
        d.i_cmd_wdata.value = 0
        await RisingEdge(self.clock)
        await Timer(1, unit="ps")
        d.i_cmd_valid.value = 0

        while True:
            await RisingEdge(self.clock)
            await Timer(1, unit="ps")
            if int(d.o_resp_valid.value):
                return int(d.o_resp_rdata.value)


async def reset_dut(dut):
    dut.i_rstn.value = 0
    dut.i_psel.value = 0
    dut.i_penable.value = 0
    dut.i_pwrite.value = 0
    dut.i_paddr.value = 0
    dut.i_pwdata.value = 0
    dut.i_pstrb.value = 0
    dut.i_cmd_valid.value = 0
    dut.i_cmd_rw.value = 0
    dut.i_cmd_addr.value = 0
    dut.i_cmd_wdata.value = 0
    await Timer(50, unit="ns")
    dut.i_rstn.value = 1
    await Timer(100, unit="ns")


async def write_matrix_rows(dma: ArrayDmaMaster, banks: tuple[int, int], matrix: list[list[int]]):
    for row, values in enumerate(matrix):
        lo, hi = pack_i8_row(values)
        await dma.write64(dma_byte_addr(banks[0], row), lo)
        await dma.write64(dma_byte_addr(banks[1], row), hi)


async def read_result_row(dma: ArrayDmaMaster, row: int) -> list[int]:
    words = []
    for bank in R_BANKS:
        words.append(await dma.read64(dma_byte_addr(bank, row)))
    return unpack_acc_row(words)


async def run_job(apb: ArrayApbMaster, dma: ArrayDmaMaster, dut, rows: int, weights, activations):
    await write_matrix_rows(dma, W_BANKS, weights)
    await write_matrix_rows(dma, A_BANKS, activations)

    assert await apb.write(CSR_DIM_M, rows) == 0
    assert await apb.write(CSR_CTRL, CTRL_IRQ_EN) == 0
    assert await apb.write(CSR_CTRL, CTRL_IRQ_EN | CTRL_START) == 0

    status = 0
    for _ in range(200):
        status, error = await apb.read(CSR_STATUS)
        assert error == 0
        if status & STATUS_BUSY:
            break
    else:
        raise AssertionError("BUSY did not assert")

    for _ in range(5000):
        status, error = await apb.read(CSR_STATUS)
        assert error == 0
        if (status & STATUS_BUSY) == 0 and (status & STATUS_DONE):
            break
    else:
        raise AssertionError(f"job did not complete, STATUS={status:#x}")

    assert await apb.write(CSR_CTRL, CTRL_IRQ_EN) == 0

    expected = gemm_int8(activations, weights, ACC_W)
    for row in range(rows):
        got = await read_result_row(dma, row)
        assert got == expected[row], (rows, row, expected[row], got)

    for _ in range(5):
        if int(dut.o_irq.value):
            break
        await Timer(20, unit="ns")
    assert int(dut.o_irq.value) == 1


@cocotb.test()
async def identity_gemm_irq_and_multi_rows(dut):
    cocotb.start_soon(Clock(dut.i_clk, 10, unit="ns").start())
    await reset_dut(dut)
    apb = ArrayApbMaster(dut, dut.i_clk)
    dma = ArrayDmaMaster(dut, dut.i_clk)
    weights = identity_weights()

    for rows in (1, 4, 16):
        activations = make_activations(rows)
        await run_job(apb, dma, dut, rows, weights, activations)
        await apb.write(CSR_CTRL, 0)
        for _ in range(5):
            if not int(dut.o_irq.value):
                break
            await Timer(20, unit="ns")
