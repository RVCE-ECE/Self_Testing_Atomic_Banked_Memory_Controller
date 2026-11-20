"""Generate the report only from completed, checked local evidence."""
from pathlib import Path
import json,re,subprocess
subprocess.run(['python3','scripts/check_signoff.py'],check=True)
for name in ('rtl_results.xml','gate_results.xml'):
    subprocess.run(['python3','scripts/assert_test_results.py','reports/'+name],check=True)
sign=json.loads(Path('reports/signoff.json').read_text());assert sign['passed']
geometry=json.loads(Path('reports/gds_geometry.json').read_text());assert geometry['all_geometry_within_tile']
area=json.loads(Path('reports/area.json').read_text())
master={}
for kind,cells,value in re.findall(r'^AREA (\S+) (\d+) ([\d.]+)',Path('reports/routed_area.txt').read_text(),re.M):
    master[kind]={'cells':int(cells),'area_um2':float(value)}
assert 'CORE' in master and 'CORE_SPACER' in master
routed_ff=int(re.search(r'ROUTED_FLIP_FLOPS (\d+)',Path('reports/routed_area.txt').read_text()).group(1))
core=float(sign['metrics']['CoreArea_um^2'])
used=sum(v['area_um2'] for k,v in master.items() if k!='CORE_SPACER')
filler=master['CORE_SPACER']['area_um2']
r={'core_area_um2':core,'used_logic_and_support_um2':used,'filler_decap_um2':filler,
   'routed_flip_flops':routed_ff,'used_fraction':used/core,'filler_decap_fraction':filler/core,'master_types':master}
Path('reports/routed_area.json').write_text(json.dumps(r,indent=2)+'\n')
slacks=list(sign['setup_hold_slacks_ns'].values());setup=min(x[0] for x in slacks);hold=min(x[1] for x in slacks)
assert 'PASS:' in Path('reports/engine_test.log').read_text()
assert 'PASS:' in Path('reports/engine8_test.log').read_text()
assert '3/3 atomic datapath mutations detected' in Path('reports/mutation_test.log').read_text()
assert 'DONE cycles=189 accepted=192 responses=192' in Path('reports/demo.log').read_text()
text=f'''# Self-testing atomic banked memory controller: validation

Architecture ID **0xb5**, top `tt_um_vinay_mem_access`, one TTSKY26e tile.

## Implemented hardware

Three on-chip client generators and pending source descriptors, two memory banks
of four logical 4-bit words each, per-bank round-robin arbitration, one registered
response slot per client, atomic fetch-and-add, ready/valid backpressure,
saturating telemetry, autonomous workload sequencer and independent
expected-data/atomic-ticket/fairness checker. Each atomic response returns the
previous value and the request-handshake edge commits the addition exactly once.
All are included in the synthesized top. The native memory core is reusable;
the Tiny Tapeout top demonstrates it with internal traffic and diagnostic reads.
Synthesis can specialize fixed workload data and untouched memory words.

## Functional evidence: PASS

- Strict Verilator `--Wall` lint: no warnings/errors.
- Native core scoreboards: **24,000 randomized cycles per width**,
  **24,157 total cycles per width**, tested at both 4-bit and 8-bit widths.
  Independent eight-word memory model verifies every response, shared-address
  ordering, concurrent bank access, response stability, consume/replace,
  serialized mode, saturation, statistics clear, reset and global-enable freeze.
  Atomic tests cover shared-counter ordering, arbitrary addends, modulo overflow,
  atomic-over-write precedence, two-bank simultaneous atomic commits and no
  repeated commit when a response slot is blocked.
  Directed continuous contention requires exact round-robin order 0,1,2.
- RTL pin regression: PASS. Routed powered SKY130 gate pin regression: PASS.
  The same suite checks autonomous boot, command/response backpressure, normal
  and serialized runs, intentional mismatch reporting, restart clearing failure,
  restart while active, invalid commands, enable pauses and reset while stalled.
  Gate simulation uses unit delays; extracted setup/hold is checked separately.
- Clock/reset-only demonstration: PASS, `build/test/memory_demo.vcd`.
  No external data generator, reference memory or processor drives the DUT.
- On-chip checker sensitivity: **3/3 simulated RTL mutations detected**:
  missing atomic addition, double addition, and returning the new value instead
  of the previous value. All complete with the data-mismatch flag, not a timeout.
  These are temporary simulation mutants; the released RTL is unchanged by testing.

The built-in eight-phase test performs **192 accepted requests and 192 consumed
responses**, including conflicting writes/reads, split-bank traffic, **24 contended
atomic increments**, final shared-counter readback and intentionally stalled
receivers. Phase-6 atomic old values are checked against an independent reference
ticket captured per client at acceptance. Final reads must return 8 because
24 additions wrap modulo 16; the reference must also end at 8. Other expected
words are calculated from phase/client/sequence. Neither reference reads DUT
memory or DUT response data. It checks bounded wait among continuously eligible
clients in every phase, observed backpressure, response replacement, completion counts
and nonzero dual service (or zero in serialized mode). A 4096-enabled-cycle
limit reports a stuck run. Normal completion:

| Mode | Enabled clocks | At 10 MHz | Dual-grant cycles | Final status/errors |
|---|---:|---:|---:|---|
| Parallel banks | 189 | 18.9 us | 22 | a7 / 00 |
| Serialized baseline | 220 | 22.0 us | 0 | a7 / 00 |
| Negative checker diagnostic | 189 | 18.9 us | 22 | 67 / 01 |

The normal workload uses **14.1% fewer cycles** than its serialized comparison.
This result applies to the specific workload including common test overhead;
it is not a general application speedup or power measurement.

## Local physical evidence: PASS

| Measurement/check | Result |
|---|---:|
| GDS geometry bounds | {geometry['bounds_um']} um |
| All geometry within one 161 x 111.52 um tile | PASS |
| Die / core area | 17,954.72 / {core:.2f} um2 |
| Local mapped cell area | {area['mapped_area_um2']:.2f} um2 |
| Mapped cells / flip-flops | {area['cell_count']} / {area['flip_flops']} |
| Routed flip-flops | {routed_ff} |
| Routed logic and support | {used:.2f} um2 ({used/core:.1%} of core) |
| Filler/decap | {filler:.2f} um2 ({filler/core:.1%} of core) |
| Target clock | 100 ns / 10 MHz |
| Detailed-route DRC / Magic DRC / LVS errors | 0 / 0 / 0 |
| Pin / net antenna violations | 0 / 0 |
| Worst checked setup / hold slack | {setup:.2f} / {hold:.2f} ns |
| Extracted slew / fanout / capacitance violations | 0 / 0 / 0 |
| Project max fanout (includes diode loads) | 16 |
| Maximum transition | 0.75 ns |

The die was not enlarged; maximum routing layer is met4. The earlier non-atomic
controller and its verified release are preserved in
`archive/banked_memory_before_atomics`. The current 4-bit implementation retains
three clients and all eight test phases, adds atomic read/modify/write, and
extends the independent checker with 16 reference storage bits. The first atomic
placement attempt at 70% required at least 72%; the completed build uses
a 75% placement density target. Actual routed usage is
measured from OpenDB master areas, including clock/buffer/antenna/tap overhead.
Antenna-loaded signal fanout is buffered and selected drivers are sized in a
fresh routing process. The project max-fanout setting is 16, accounting for
protection diodes counted as ordinary input loads; the earlier eight-load target
was a project heuristic, not a PDK rule. PDK slew/capacitance checks remain intact.
Filler/decap is not a promise of room for further routable features. Source and
flow hashes match the completed build. Min/nom/max extracted timing and electrical
reports are retained with the release.

## Limits and submission status

The fairness bound is checked for continuously eligible clients; response-slot
blockage makes a client ineligible. Reset/restart intentionally cancels work.
The design is a contention/arbitration controller, with no ECC, cache coherence,
physical fault correction or deadlock recovery. Atomic arithmetic wraps modulo
the word width and does not preserve an unbounded mathematical sum. The negative
diagnostic flips one observed atomic response before comparison to demonstrate
checker failure reporting. In the self-testing top the atomic operand is 1 and
the shared address is fixed; synthesis may specialize those paths. The reusable
native core supports arbitrary addends and addresses and is independently tested.
BIST is finite scenario coverage, not exhaustive verification or manufacturing
fault coverage. Simulation, physical verification and STA run on a computer;
the synthesizable functional self-test runs inside the tile.

Local checks passed. Official hosted TTSKY26e GDS/precheck/gate jobs are configured
but **have not run here**. No repository upload or shuttle submission was made.
On silicon ordinary power, clock and reset are required, with no external CPU,
memory or reference chip needed for the autonomous test.
'''
Path('reports/validation.md').write_text(text)
print(f'Used {used/core:.2%}; filler {filler/core:.2%}; setup {setup}; hold {hold}')
