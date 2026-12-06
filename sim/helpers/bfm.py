# Bus models for APB4 slave and host buffer port
from __future__ import annotations

from collections import deque

import cocotb
from cocotb.triggers import Event, FallingEdge, ReadOnly, RisingEdge


async def until_high_at_edge(clock, signal, timeout: int = 100_000) -> None:
    """Return just after the first rising edge at which `signal` was 1."""
    for _ in range(timeout):
        await ReadOnly()
        high = bool(signal.value)
        await RisingEdge(clock)
        if high:
            return
        await FallingEdge(clock)
    raise TimeoutError(f"{signal._name} never went high")


class ApbMaster:
    def __init__(self, dut, clock):
        self.dut, self.clock = dut, clock
        self._idle()

    def _idle(self):
        for sig in ("i_psel", "i_penable", "i_pwrite", "i_paddr", "i_pwdata", "i_pstrb"):
            getattr(self.dut, sig).value = 0

    async def _transfer(self, addr: int, write: bool, data: int = 0, strb: int = 0xF) -> tuple[int, int]:
        d = self.dut
        await FallingEdge(self.clock)                 # setup phase
        d.i_psel.value = 1
        d.i_pwrite.value = int(write)
        d.i_paddr.value = addr & 0xFFFF_FFFF
        d.i_pwdata.value = data & 0xFFFF_FFFF
        d.i_pstrb.value = strb if write else 0
        await FallingEdge(self.clock)                 # access phase
        d.i_penable.value = 1
        await ReadOnly()
        while not d.o_pready.value:
            await FallingEdge(self.clock)
            await ReadOnly()
        result = int(d.o_prdata.value), int(d.o_pslverr.value)
        await FallingEdge(self.clock)                 # transfer completed on the rising edge
        self._idle()
        return result

    async def write(self, addr: int, data: int, strb: int = 0xF) -> int:
        """Returns PSLVERR."""
        return (await self._transfer(addr, True, data, strb))[1]

    async def read(self, addr: int) -> tuple[int, int]:
        """Returns (PRDATA, PSLVERR)."""
        return await self._transfer(addr, False)


class _Channel:
    """valid/ready driver: beats queued by any caller go out back to back while ready is high."""

    def __init__(self, clock, valid, ready, fields):
        self.clock, self.valid, self.ready, self.fields = clock, valid, ready, fields
        self.queue: deque = deque()               # (field values, Event or None)
        self.beats = 0                            # accepted beats
        valid.value = 0
        for f in fields:
            f.value = 0
        cocotb.start_soon(self._run())

    async def _run(self):
        current = None
        while True:
            await FallingEdge(self.clock)
            if current is None and self.queue:
                current = self.queue.popleft()
                for f, v in zip(self.fields, current[0]):
                    f.value = v
            self.valid.value = int(current is not None)
            await ReadOnly()
            accepted = current is not None and bool(self.ready.value)
            await RisingEdge(self.clock)
            if accepted:
                self.beats += 1
                if current[1] is not None:
                    current[1].set()
                current = None

    async def send(self, beats) -> None:
        """Queue every beat; return once the last one has been accepted."""
        done = None
        for values in beats:
            done = Event()
            self.queue.append((values, done))
        if done is not None:
            await done.wait()


class HostPort:
    def __init__(self, dut, clock):
        self.dut, self.clock = dut, clock
        self.wr = _Channel(clock, dut.i_wr_valid, dut.o_wr_ready, (dut.i_wr_addr, dut.i_wr_data))
        self.rd = _Channel(clock, dut.i_rd_valid, dut.o_rd_ready, (dut.i_rd_addr,))
        self.responses: deque[int] = deque()
        cocotb.start_soon(self._monitor())

    async def _monitor(self):
        while True:
            await RisingEdge(self.clock)
            await ReadOnly()
            if self.dut.o_rd_resp_valid.value:
                self.responses.append(int(self.dut.o_rd_resp_data.value))

    async def write(self, beats) -> None:
        """beats: iterable of (byte address, row data)."""
        await self.wr.send((addr & 0xFFFF_FFFF, data) for addr, data in beats)

    async def read(self, addrs) -> list[int]:
        """Issue every read back to back, then wait for all responses (one reader at a time)."""
        addrs = list(addrs)
        assert not self.responses, "unclaimed read responses"
        await self.rd.send((addr & 0xFFFF_FFFF,) for addr in addrs)
        for _ in range(100_000):
            if len(self.responses) >= len(addrs):
                return [self.responses.popleft() for _ in addrs]
            await RisingEdge(self.clock)
        raise TimeoutError(f"{len(self.responses)} of {len(addrs)} read responses")
