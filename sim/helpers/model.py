# Golden model and APB helpers for the 8x8 INT8 engine
from __future__ import annotations

import random
from typing import Iterable, Sequence


def signed(value: int, width: int) -> int:
    """Interpret the low `width` bits as a two's-complement signed integer."""
    value &= (1 << width) - 1
    sign = 1 << (width - 1)
    return value - (1 << width) if value & sign else value


def wrap_signed(value: int, width: int = 19) -> int:
    """Match the RTL's fixed-width signed accumulator wraparound."""
    return signed(value, width)


def int8(value: int) -> int:
    return signed(value, 8)


def gemm_int8(
    activations: Sequence[Sequence[int]],
    weights: Sequence[Sequence[int]],
    acc_width: int = 19,
) -> list[list[int]]:
    """Compute C[rows][8] = A[rows][8] x W[8][8], with signed wraparound."""
    if not weights or len(weights) != 8 or any(len(row) != 8 for row in weights):
        raise ValueError("weights must be an 8x8 matrix")
    if any(len(row) != 8 for row in activations):
        raise ValueError("each activation row must contain eight elements")
    result: list[list[int]] = []
    for arow in activations:
        crow = []
        for col in range(8):
            total = sum(int8(arow[k]) * int8(weights[k][col]) for k in range(8))
            crow.append(wrap_signed(total, acc_width))
        result.append(crow)
    return result


def pack_i8x4(values: Iterable[int]) -> int:
    values = list(values)
    if len(values) != 4:
        raise ValueError("pack_i8x4 requires exactly four values")
    word = 0
    for lane, value in enumerate(values):
        word |= (int(value) & 0xFF) << (8 * lane)
    return word


def pack_i8x8_halves(values: Iterable[int]) -> tuple[int, int]:
    values = list(values)
    if len(values) != 8:
        raise ValueError("pack_i8x8_halves requires exactly eight values")
    return pack_i8x4(values[:4]), pack_i8x4(values[4:])


def unpack_i32(value: int) -> int:
    return signed(value, 32)


class APBMaster:
    """Minimal APB4 master for sys_top; returns PSLVERR with each transaction."""

    def __init__(self, dut, clock, rng: random.Random | None = None):
        self.dut = dut
        self.clock = clock
        self.rng = rng or random.Random(0xC0FFEE)

    async def _transfer(self, address: int, *, write: bool, data: int = 0, strb: int = 0xF):
        from cocotb.triggers import FallingEdge, RisingEdge, Timer

        d = self.dut
        await FallingEdge(self.clock)
        d.s_apb_psel.value = 1
        d.s_apb_penable.value = 0
        d.s_apb_pwrite.value = int(write)
        d.s_apb_paddr.value = address & 0xFFFF
        d.s_apb_pwdata.value = data & 0xFFFF_FFFF
        d.s_apb_pstrb.value = strb & 0xF

        await RisingEdge(self.clock)
        await FallingEdge(self.clock)
        d.s_apb_penable.value = 1

        while True:
            await RisingEdge(self.clock)
            await Timer(1, unit="ps")
            if int(d.s_apb_pready.value):
                result = int(d.s_apb_prdata.value)
                error = int(d.s_apb_pslverr.value)
                break

        await FallingEdge(self.clock)
        d.s_apb_psel.value = 0
        d.s_apb_penable.value = 0
        d.s_apb_pwrite.value = 0
        d.s_apb_pstrb.value = 0
        return result, error

    async def write(self, address: int, data: int, strb: int = 0xF) -> int:
        _, error = await self._transfer(address, write=True, data=data, strb=strb)
        return error

    async def read(self, address: int) -> tuple[int, int]:
        return await self._transfer(address, write=False, strb=0)

    async def wait_cycles(self, count: int) -> None:
        from cocotb.triggers import RisingEdge
        for _ in range(count):
            await RisingEdge(self.clock)
