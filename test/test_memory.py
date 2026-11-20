"""Same pin-level suite runs on RTL and the routed powered gate netlist."""
import random
import cocotb
from cocotb.triggers import Timer

class Host:
    def __init__(self,d):
        self.d=d;self.rng=random.Random(2626);self.received=[];self.held=None
    async def cycle(self,cmd=15,data=0,valid=False,en=None,ready=None):
        en=self.rng.randrange(7)!=0 if en is None else en
        ready=self.rng.randrange(4)!=0 if ready is None else ready
        self.d.clk.value=0;self.d.ena.value=int(en);self.d.ui_in.value=data
        self.d.uio_in.value=cmd|(int(valid)<<4)|(int(ready)<<5)
        await Timer(50,unit='ns')
        accepted=False
        if int(self.d.rst_n.value):
            flags=int(self.d.uio_out.value);value=int(self.d.uo_out.value)
            assert int(self.d.uio_oe.value)==0xc0 and flags&63==0
            if not en:assert flags&192==0
            if self.held is not None:
                assert value==self.held,'held response changed'
                if en:assert flags&128
            if en:
                if flags&128 and ready:self.received.append(value)
                self.held=value if flags&128 and not ready else None
            accepted=valid and bool(flags&64)
        self.d.clk.value=1;await Timer(50,unit='ns')
        return accepted
    async def reset(self):
        self.d.rst_n.value=0;self.held=None
        await self.cycle(en=False);await self.cycle(en=False)
        self.d.rst_n.value=1;self.received.clear()
    async def tx(self,cmd,data=0,expect=None):
        before=len(self.received)
        for _ in range(100):
            if await self.cycle(cmd,data,True):break
        else:raise AssertionError('command timeout')
        for _ in range(100):
            if len(self.received)>before:break
            await self.cycle()
        assert len(self.received)==before+1
        value=self.received[-1]
        if expect is not None:assert value==expect,f'cmd {cmd:x}: {value:02x} != {expect:02x}'
        return value
    async def wait_done(self,negative=False):
        for _ in range(1000):
            status=await self.tx(1)
            if status&32:
                assert status==(0x67 if negative else 0xa7),f'bad status {status:02x}'
                return
        raise AssertionError('built-in test timeout')
    async def report(self,serial=False,negative=False):
        await self.wait_done(negative)
        await self.tx(2,expect=1 if negative else 0)
        await self.tx(3,expect=192);await self.tx(4,expect=192)
        conflicts=await self.tx(5);stalls=await self.tx(6);dual=await self.tx(7)
        assert conflicts>0 and stalls>0
        assert dual==0 if serial else dual>0
        cycles=(await self.tx(8))|((await self.tx(9))<<8)
        assert cycles==(220 if serial else 189),f'wrong enabled-cycle count {cycles}'
        return cycles

@cocotb.test()
async def memory_pin_regression(dut):
    h=Host(dut);await h.reset()
    # No commands or operands supplied: stimulus, expected data and checks
    # all execute in synthesizable hardware under test.
    for _ in range(250):await h.cycle(en=True,ready=True)
    assert int(dut.uo_out.value)==0xa7
    await h.tx(15,expect=0xb5)
    parallel=await h.report()
    await h.tx(0,2,0);serial=await h.report(serial=True)
    assert parallel<serial,f'parallel {parallel} not faster than serial {serial}'
    dut._log.info('Autonomous workload: 192 transactions; parallel=%d cycles, serial=%d cycles',parallel,serial)
    await h.tx(0,1,0);await h.report(negative=True)
    await h.tx(0,3,0);await h.report(serial=True,negative=True)
    # Restart restores normal checking and clears sticky failure.
    await h.tx(0,0,0);await h.report()
    for cmd in range(10,15):await h.tx(cmd,expect=255)
    await h.tx(0,0x80,255) # Invalid restart argument does not restart.
    await h.tx(1,expect=0xa7)
    # Pause global enable during active test: cycle counter stays unchanged.
    await h.tx(0,0,0)
    for _ in range(40):await h.cycle(en=False,ready=False)
    await h.report()
    # Restart in flight cancels old workload and starts a fresh frame.
    await h.tx(0,2,0);await h.tx(0,0,0);await h.report()
    # One held response must block another command until consumed.
    while not await h.cycle(15,valid=True,en=True,ready=False):pass
    for _ in range(25):assert not await h.cycle(0,2,True,en=True,ready=False)
    for _ in range(10):await h.cycle(en=False,ready=True)
    await h.cycle(en=True,ready=True)
    # Reset while command response is stalled, then autonomous run again.
    await h.cycle(15,valid=True,en=True,ready=False)
    await h.reset()
    for _ in range(250):await h.cycle(en=True,ready=True)
    assert int(dut.uo_out.value)==0xa7
    await h.report()
