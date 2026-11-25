from __future__ import annotations

from typing import Sequence

from helpers.generic import pack_lanes, unpack_lanes, wrap_signed

N = 16
DW = 8
ACC_W = 20
SRAM_DW = 64
ADDR_W = 6
W_BANKS = (0, 1)
A_BANKS = (2, 3)
R_BANKS = (4, 5, 6, 7, 8)

CSR_CTRL = 0x00
CSR_STATUS = 0x04
CSR_DIM_M = 0x08
CSR_DIM_K = 0x0C
CSR_DIM_N = 0x10
CSR_PTR_W = 0x14
CSR_PTR_A = 0x18
CSR_PTR_R = 0x1C

CTRL_START = 1 << 0
CTRL_IRQ_EN = 1 << 2
STATUS_BUSY = 1 << 0
STATUS_DONE = 1 << 1


def dma_byte_addr(bank: int, word: int) -> int:
    return (bank << (3 + ADDR_W)) | (word << 3)


def pack_i8_row(values: Sequence[int]) -> tuple[int, int]:
    if len(values) != N:
        raise ValueError(f"expected {N} int8 values")
    return pack_lanes(values[:8], DW), pack_lanes(values[8:], DW)


def unpack_acc_row(words: Sequence[int]) -> list[int]:
    if len(words) != len(R_BANKS):
        raise ValueError(f"expected {len(R_BANKS)} SRAM words")
    packed = 0
    for i, word in enumerate(words):
        packed |= (int(word) & ((1 << SRAM_DW) - 1)) << (i * SRAM_DW)
    return unpack_lanes(packed, N, ACC_W, signed=True)


def gemm_int8(
    activations: Sequence[Sequence[int]],
    weights: Sequence[Sequence[int]],
    acc_width: int = ACC_W,
) -> list[list[int]]:
    if len(weights) != N or any(len(row) != N for row in weights):
        raise ValueError(f"weights must be {N}x{N}")
    if any(len(row) != N for row in activations):
        raise ValueError(f"each activation row must contain {N} elements")
    result: list[list[int]] = []
    for arow in activations:
        crow = []
        for col in range(N):
            total = sum(int(arow[k]) * int(weights[k][col]) for k in range(N))
            crow.append(wrap_signed(total, acc_width))
        result.append(crow)
    return result


def identity_weights() -> list[list[int]]:
    return [[1 if row == col else 0 for col in range(N)] for row in range(N)]


def make_activations(rows: int) -> list[list[int]]:
    return [[((r * 3 + k * 5) % 31) - 15 for k in range(N)] for r in range(rows)]
