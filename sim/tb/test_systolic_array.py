import cocotb
from cocotb.clock import Clock
from cocotb.triggers import FallingEdge, RisingEdge, Timer

from helpers.generic import pack_lanes, unpack_lanes, wrap_signed

N = 8
DW = 8
ACC_W = 19
TOTAL_LATENCY = 90
ROWS = 16
FIRST_OUTPUT_CYCLE = TOTAL_LATENCY - 1

def make_weights():
    return [[((row * 17 + col * 11) % 33) - 16 for col in range(N)] for row in range(N) ]

def make_activations():
    corners = (-128, -127, -65, -1, 0, 1, 63, 126, 127)
    return [[corners[(row * 3 + col * 5) % len(corners)] for col in range(N)] for row in range(ROWS)]

def expected_row(activation, weights):
    return [wrap_signed(sum(activation[k] * weights[k][col] for k in range(N)), ACC_W) for col in range(N)]

@cocotb.test()
async def outputs_follow_contract_latency(dut):
    cocotb.start_soon(Clock(dut.i_clk, 10, unit="ns").start())
    dut.i_w_load.value = 0
    dut.i_w_data.value = 0
    dut.i_a_advance.value = 0
    dut.i_a_data.value = 0

    weights = make_weights()
    activations = make_activations()

    for row in range(N):
        await FallingEdge(dut.i_clk)
        dut.i_w_load.value = 1
        dut.i_w_data.value = pack_lanes(weights[row], DW)
        await RisingEdge(dut.i_clk)
        await Timer(1, unit="ps")

    await FallingEdge(dut.i_clk)
    dut.i_w_load.value = 0
    dut.i_w_data.value = 0
    await RisingEdge(dut.i_clk)
    await Timer(1, unit="ps")

    for cycle in range(ROWS + FIRST_OUTPUT_CYCLE):
        await FallingEdge(dut.i_clk)
        dut.i_a_advance.value = 1
        if cycle < ROWS:
            dut.i_a_data.value = pack_lanes(activations[cycle], DW)
        else:
            dut.i_a_data.value = 0
        await RisingEdge(dut.i_clk)
        await Timer(1, unit="ps")

        if cycle >= FIRST_OUTPUT_CYCLE:
            row = cycle - FIRST_OUTPUT_CYCLE
            got = unpack_lanes(dut.o_c_data, N, ACC_W, signed=True)
            expected = expected_row(activations[row], weights)
            assert got == expected, (row, expected, got)

    await FallingEdge(dut.i_clk)
    dut.i_a_advance.value = 0
    dut.i_a_data.value = 0
