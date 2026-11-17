import random
import cocotb
from cocotb.triggers import Timer
from helpers.generic import read_signed, wrap_signed, write_signed

DW = 8
ACC_W = 19
LATENCY = 6
SEED = 0x5045

async def pulse_clock(clk, high_ns=5, low_ns=5):
    clk.value = 0
    await Timer(low_ns, unit="ns")
    clk.value = 1
    await Timer(high_ns, unit="ns")
    clk.value = 0
    await Timer(low_ns, unit="ns")

def make_vectors():
    vectors = [
        (-128, -128, 0),
        (-128, 127, 1),
        (127, 127, -1),
        (127, -128, 100),
        (0, 0, 0),
        (-1, -1, -1),
        (1, -1, 1),
        (-128, 1, (1 << (ACC_W - 1)) - 1),
        (127, -1, -(1 << (ACC_W - 1)))
    ]

    weights = [-128, -127, -65, -64, -33, -32, -3, -2, -1, 0, 1, 2, 3, 31, 32, 63, 64, 126, 127]
    activations = [-128, -127, -65, -64, -33, -32, -3, -2, -1, 0, 1, 2, 3, 31, 32, 63, 64, 126, 127]

    for weight in weights:
        for activation in activations:
            vectors.append((weight, activation, 0))

    rng = random.Random(SEED)
    for _ in range(512):
        vectors.append((
            rng.randint(-128, 127),
            rng.randint(-128, 127),
            rng.randint(-(1 << (ACC_W - 1)), (1 << (ACC_W - 1)) - 1),
        ))

    return vectors

@cocotb.test()
async def test_pe_streaming_mac(dut): # signed booth mac, six edge lat 1 res/cycle
    dut.i_clk_w.value = 0
    dut.i_clk_adv.value = 0
    dut.i_w.value = 0
    dut.i_a.value = 0
    dut.i_psum.value = 0

    await Timer(1, unit="ns")
    vectors = make_vectors()
    expected_queue = []

    total_cycles = len(vectors) + LATENCY - 1

    for cycle in range(total_cycles):
        if cycle < len(vectors):
            weight, activation, psum = vectors[cycle]
        else:
            weight, activation, psum = 0, 0, 0

        write_signed(dut.i_w, weight, DW)
        await pulse_clock(dut.i_clk_w)

        assert read_signed(dut.o_w) == weight, (f"cycle {cycle}: registered weight expected {weight}, " f"got {read_signed(dut.o_w)}")

        write_signed(dut.i_a, activation, DW)
        write_signed(dut.i_psum, psum, ACC_W)

        if cycle < len(vectors):
            expected = wrap_signed(psum + activation * weight, ACC_W)
            expected_queue.append((activation, expected, cycle))

        await pulse_clock(dut.i_clk_adv)

        if cycle >= LATENCY - 1:
            assert expected_queue, (f"cycle {cycle}: output arrived with no expected transaction")
            exp_a, exp_psum, source_cycle = expected_queue.pop(0)
            got_a = read_signed(dut.o_a)
            got_psum = read_signed(dut.o_psum)
            assert got_a == exp_a, (f"source cycle {source_cycle}: activation expected {exp_a}, " f"got {got_a}")
            assert got_psum == exp_psum, (f"source cycle {source_cycle}: expected psum {exp_psum}, " f"got {got_psum}")

    assert not expected_queue, (f"pipeline did not drain: {len(expected_queue)} transactions remain")

