"""APB-only end-to-end regression. Run with TOPLEVEL=sys_top."""
import cocotb
from cocotb.clock import Clock
from cocotb.triggers import Timer

from helpers.model import APBMaster, gemm_int8, pack_i8x8_halves, unpack_i32


async def reset_top(dut):
    dut.i_rstn.value = 0
    await Timer(50, unit="ns")
    dut.i_rstn.value = 1
    await Timer(100, unit="ns")


async def write_buffer_row(apb, base, row_index, values):
    lo, hi = pack_i8x8_halves(values)
    address = base + row_index * 8
    assert await apb.write(address, lo) == 0
    assert await apb.write(address + 4, hi) == 0


async def write_weights(apb):
    # Identity matrix makes the expected systolic result easy to inspect.
    weights = [[1 if row == col else 0 for col in range(8)] for row in range(8)]
    for row in range(8):
        await write_buffer_row(apb, 0x1000, row, weights[row])
    return weights


async def write_activations(apb, rows):
    activations = [
        [((r * 3 + k * 5) % 31) - 15 for k in range(8)]
        for r in range(rows)
    ]
    for row, values in enumerate(activations):
        await write_buffer_row(apb, 0x2000, row, values)
    return activations


async def run_job(apb, dut, rows, weights, load_weights):
    if load_weights:
        await write_weights(apb)
    activations = await write_activations(apb, rows)
    assert await apb.write(0x10, 0) == 0  # WADDR
    assert await apb.write(0x14, 0) == 0  # AADDR
    assert await apb.write(0x18, 0) == 0  # CADDR
    assert await apb.write(0x1C, rows) == 0
    assert await apb.write(0x04, (2 if load_weights else 0) | 4) == 0  # W_LOAD + IRQ_EN
    assert await apb.write(0x08, 6) == 0  # Clear previous DONE/ERR
    assert await apb.write(0x04, (2 if load_weights else 0) | 5) == 0  # START pulse

    status = 0
    for _ in range(350):
        status, error = await apb.read(0x08)
        assert error == 0
        if status & 1:
            err = await apb.write(0x1000, 0xDEADBEEF)
            assert err == 1
            break
    else:
        raise AssertionError("BUSY did not assert")

    for _ in range(500):
        status, error = await apb.read(0x08)
        assert error == 0
        if status & 4:
            raise AssertionError(f"hardware reported ERR: STATUS={status:#x}")
        if status & 2:
            break
    else:
        raise AssertionError("job did not complete")

    expected = gemm_int8(activations, weights)
    for row in range(rows):
        for col in range(8):
            data, error = await apb.read(0x3000 + row * 32 + col * 4)
            assert error == 0
            assert unpack_i32(data) == expected[row][col], (
                rows, load_weights, row, col, unpack_i32(data), expected[row][col]
            )

    # IRQ is a cclk registered level synchronized back to pclk.
    for _ in range(5):
        if int(dut.o_irq.value):
            break
        await Timer(20, unit="ns")
    assert int(dut.o_irq.value) == 1
    assert await apb.write(0x08, 2) == 0  # W1C DONE shadow
    for _ in range(10):
        if not int(dut.o_irq.value):
            break
        await Timer(20, unit="ns")
    assert int(dut.o_irq.value) == 0
    return activations


@cocotb.test()
async def full_tiles_ownership_irq_and_reset_recovery(dut):
    cocotb.start_soon(Clock(dut.i_pclk, 10, unit="ns").start())
    cocotb.start_soon(Clock(dut.i_cclk, 5, unit="ns").start())
    dut.s_apb_psel.value = 0
    dut.s_apb_penable.value = 0
    dut.s_apb_pwrite.value = 0
    dut.s_apb_paddr.value = 0
    dut.s_apb_pwdata.value = 0
    dut.s_apb_pstrb.value = 0
    await reset_top(dut)
    apb = APBMaster(dut, dut.i_pclk)
    weights = [[1 if row == col else 0 for col in range(8)] for row in range(8)]

``    for rows in (1, 8, 64):
        await run_job(apb, dut, rows, weights, True)
        await run_job(apb, dut, rows, weights, False)

    activations = await write_activations(apb, 64)
    assert len(activations) == 64
    assert await apb.write(0x10, 0) == 0
    assert await apb.write(0x14, 0) == 0
    assert await apb.write(0x18, 0) == 0
    assert await apb.write(0x1C, 64) == 0
    assert await apb.write(0x04, 1) == 0
    busy_seen = False
    for _ in range(100):
        status, _ = await apb.read(0x08)
        if status & 1:
            busy_seen = True
            break
    assert busy_seen, "long job never entered BUSY before reset"
    await reset_top(dut)
    apb = APBMaster(dut, dut.i_pclk)
    await write_activations(apb, 1)
    assert await apb.write(0x1C, 1) == 0
    assert await apb.write(0x04, 1) == 0
    for _ in range(100):
        status, _ = await apb.read(0x08)
        if status & 4:
            break
    else:
        raise AssertionError("post-reset START without W_LOAD was not rejected")
    assert (status & 1) == 0
