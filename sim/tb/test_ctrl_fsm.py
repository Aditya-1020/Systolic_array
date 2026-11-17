# cycle regression
import cocotb
from cocotb.clock import Clock
from cocotb.triggers import FallingEdge, RisingEdge, Timer

P_TOTAL_LAT = 90


async def tick(dut):
    await RisingEdge(dut.i_clk)
    await Timer(1, unit="ps")


async def pulse(dut, signal):
    await FallingEdge(dut.i_clk)
    signal.value = 1
    await tick(dut)
    await FallingEdge(dut.i_clk)
    signal.value = 0


@cocotb.test()
async def rows_1_2_8_64_timeline_and_weight_reuse(dut):
    cocotb.start_soon(Clock(dut.i_clk, 10, unit="ns").start())
    dut.i_rstn.value = 0
    dut.i_start.value = 0
    dut.i_w_load.value = 0
    dut.i_waddr.value = 0
    dut.i_aaddr.value = 0
    dut.i_caddr.value = 0
    dut.i_rows.value = 1
    dut.i_wbuf_wr.value = 0
    dut.i_abuf_wr.value = 0
    await Timer(30, unit="ns")
    dut.i_rstn.value = 1
    for _ in range(3):
        await tick(dut)

    async def run_job(rows: int, load_weights: bool):
        # The host has written the required regions before START.
        await pulse(dut, dut.i_abuf_wr)
        if load_weights:
            await pulse(dut, dut.i_wbuf_wr)
        dut.i_rows.value = rows
        dut.i_w_load.value = int(load_weights)
        await pulse(dut, dut.i_start)
        
        accepted = int(dut.o_job_accept.value) == 1

        reads = []
        advances = []
        writes = []
        weight_reads = []
        done = False
        
        for cycle in range(300):
            await FallingEdge(dut.i_clk)
            if int(dut.o_job_accept.value):
                accepted = True
            if int(dut.o_w_re.value):
                weight_reads.append(int(dut.o_w_addr.value))
            if int(dut.o_a_re.value):
                reads.append((cycle, int(dut.o_a_addr.value)))
            if int(dut.o_a_advance.value):
                advances.append(cycle)
            if int(dut.o_r_we.value):
                writes.append((cycle, int(dut.o_r_row.value)))
            if int(dut.o_done.value):
                done = True
                break
        assert accepted, "valid job was not accepted"
        assert done, "job did not finish within 300 cclk cycles"
        assert len(reads) == rows, (rows, reads)
        assert len(advances) == rows + P_TOTAL_LAT - 1, (rows, len(advances))
        assert len(writes) == rows, (rows, writes)
        assert reads[0][0] + 1 == advances[0], "advance must be one cycle after first read"
        assert writes[0][0] - advances[0] == P_TOTAL_LAT, "first write latency mismatch"
        assert [r for _, r in writes] == list(range(rows)), "result row sequence mismatch"
        assert len(weight_reads) == (8 if load_weights else 0)
        if load_weights:
            assert [a for a in weight_reads] == list(range(8))
        await tick(dut)

    # Load weights once; subsequent jobs exercise both W_LOAD and PE reuse.
    for rows in (1, 2, 8, 64):
        await run_job(rows, True)
        await run_job(rows, False)


@cocotb.test()
async def reject_missing_weights_and_bad_ranges(dut):
    cocotb.start_soon(Clock(dut.i_clk, 10, unit="ns").start())
    dut.i_rstn.value = 0
    dut.i_start.value = 0
    dut.i_w_load.value = 0
    dut.i_waddr.value = 0
    dut.i_aaddr.value = 0
    dut.i_caddr.value = 0
    dut.i_rows.value = 1
    dut.i_wbuf_wr.value = 0
    dut.i_abuf_wr.value = 0
    await Timer(30, unit="ns")
    dut.i_rstn.value = 1
    for _ in range(3):
        await tick(dut)
    await pulse(dut, dut.i_start)
    assert int(dut.o_err.value) == 1
    assert int(dut.o_busy.value) == 0

    # A range overflow is rejected after flags have been set.
    await pulse(dut, dut.i_wbuf_wr)
    await pulse(dut, dut.i_abuf_wr)
    dut.i_w_load.value = 1
    dut.i_waddr.value = 57  # 57 + 8 > 64
    dut.i_rows.value = 1
    await pulse(dut, dut.i_start)
    assert int(dut.o_err.value) == 1
    assert int(dut.o_busy.value) == 0
