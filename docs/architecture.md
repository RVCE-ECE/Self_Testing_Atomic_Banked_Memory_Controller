# Architecture

```mermaid
flowchart LR
  G[Three on-chip client generators\nOne held request per client] --> A[Two independent\nround-robin arbiters]
  A --> M[Two banks\nRead / Write / Atomic fetch-add\nFour 4-bit words each]
  M --> R[One held response\nper client]
  R --> C[Expected-data and atomic-ticket checker\nFairness and completion checks]
  S[Autonomous test sequencer] --> G
  S --> R
  C --> D[DONE / PASS / FAIL\nDiagnostic registers]
```

## Native memory interface

Three clients independently supply valid, write, atomic, 3-bit address and 4-bit data. The native core parameter `DATA_WIDTH` also
supports 8-bit words; both widths are independently tested. The Tiny Tapeout
top instantiates width 4 to include all self-test hardware in the tile.
Address bit 0 selects bank; bits 2:1 select row, for eight total 4-bit words. The
request must remain valid with stable address, operation and data until an
enabled rising edge with ready. Writes acknowledge the written word. Reads
return the stored word. The complete native memory is reset to zero.

`req_atomic` selects atomic fetch-and-add and takes precedence over `req_write`
when both are asserted. The response is the stored word before the operation;
the same request-handshake edge stores the old word plus the operand, modulo
`2**DATA_WIDTH`. The read and addition are indivisible: no second client can
access that bank on the commit edge. Atomics to different banks can commit
together. Holding a response does not repeat the addition, and a full blocked
response slot prevents a new commit. Separate reads followed by writes cannot
offer this protection against lost updates.

Each bank chooses one eligible requester using its own rotating priority.
Eligibility requires valid and a free response slot, including a slot being
consumed at the same edge. Priority advances to the client after the winner;
it does not advance during a stalled or absent request. At most one access per
bank is granted per edge. Same-address operations therefore have a defined
arbitration order; a later read observes earlier committed writes.

Each client has one registered response holding slot. Data/valid persist until
an enabled valid/ready handshake. A client can consume its old response and
replace it with a new response at the same edge. There are no combinational
response data paths and no cross-client response sharing. Returning a response
is independent of issuing requests, so up to three held responses can be consumed
together even though at most two new requests can be granted.

Global enable masks ready/valid and freezes all state. Synchronous reset takes
priority over enable and intentionally cancels pending transactions. Saturating
8-bit counters record accepted requests, consumed responses, conflict cycles,
request-stall cycles and dual-grant cycles. Native `clear_stats` changes counters
without clearing memory or discarding pending responses. Conflict counts eligible
arbitration collisions, while stalls include response-slot blockage.

## Fully on-chip verification workload

Each synthesizable client contains a sent sequence counter. Its descriptor is
computed from that counter and held until the request is accepted, implementing
one pending source slot per client without duplicating descriptor storage.
Separate received counters track response order independently of request grants.
Phases change only after all three clients have consumed their eight responses.

| Phase | Eight operations per client | Expected response |
|---|---|---|
| 0 | Write own row in bank 0 | Written word, `pattern(phase,client,sequence)` |
| 1 | Read own row in bank 0 | Last phase-0 write, sequence 7 |
| 2 | Write own row in bank 1 | Written word |
| 3 | Read own row in bank 1 | Last phase-2 write, sequence 7 |
| 4 | Write own row, alternating banks | Written word; two-bank concurrency |
| 5 | Read own row, alternating banks | Phase-4 sequence 6 or 7 for selected bank |
| 6 | All clients atomically add 1 to shared row 3, bank 0, with sink stalls | Previous shared value, checked against independently tracked grant order |
| 7 | Read shared counter with different sink stalls | Final value 8: 24 additions modulo 16 |

The 4-bit write pattern is `{client[0],sequence[2:0]} XOR
{phase[1],phase[2],phase[0],client[1]}`. It distinguishes clients at the same
sequence, changes the final data between bank-0 and bank-1 write phases, and
exercises all four data bits.

Client rows 0, 1 and 2 isolate readback expectations from arbitration timing.
The checker derives expected values algebraically and does not copy the DUT's
memory contents or trust its returned word as a reference. In phase 6 a separate
4-bit reference ticket advances on each accepted atomic request. Its old value
is captured in the winning client's expected-response slot. A simultaneous
response consumption and new request capture checks the previous ticket before
replacing it. The reference uses request handshakes, never DUT telemetry or data.
Final phase-7 reads check the actual shared word against constant 8, and the final
coverage check also requires the independent reference to equal 8. All phases
together issue and consume exactly 192 transactions, including 24 atomics.

A continuously eligible client must win within three enabled cycles. A per-client
wait monitor checks this bound in every phase. Eligibility excludes a blocked
response slot; such blockage resets that client's wait monitor. Phases 6 and 7
deliberately block selected receivers using a cycle-derived pattern, then release
them. Fairness concerns bank service among eligible clients; it cannot force a
receiver to consume a response.

The final checker requires 192 accepts and responses, nonzero conflict/stall
counts, observed response backpressure, observed consume/replace, and at least
one dual grant in normal mode. A 4096-enabled-cycle timeout terminates a stuck
run with an error. Failure flags are sticky for the run; execution normally
continues to collect completion evidence. Normal execution takes 189 enabled
clocks, or 18.9 microseconds at 10 MHz.

Serialized diagnostic mode sends all eligible requests through the first arbiter
and disables the second. It remains fair and executes the identical workload
with zero dual grants, taking 220 clocks. This is a controlled comparison of
bank concurrency for this workload, not a universal speedup claim.

Negative diagnostic mode flips one observed bit in phase 6, client 1, response
2 before comparison. A FAIL proves that a data mismatch is reported. It is a
checker diagnostic, not physical fault coverage or automatic data correction.

## Scope and limits

All clients, storage and checking are in the top module. The top runs the built-in
workload; the reusable native core can be integrated separately with real clients.
There is no SRAM macro, processor, external traffic source, cache coherence,
reordering, ECC, deadlock recovery or unlimited queue. The RTL defines eight 4-bit standard-cell register words. Because the
top runs a fixed workload, synthesis can specialize constant data bits and
untouched words; the physical implementation is not a general SRAM macro. External pin commands read diagnostics or restart the autonomous test.

The on-chip checks verify the specified workload. Independent host simulation
uses randomized reads/writes/atomic additions with a full memory scoreboard, long stalls,
reset and enable interruptions, same-address ordering and telemetry checks.
Directed tests cover atomic wraparound, operation precedence, concurrent atomic
accesses to different banks, and blocked response slots. Simulation-only RTL
mutations prove that the on-chip checker detects missing additions, double
additions and returning the updated value rather than the original value.
Layout checks and timing analysis run outside the tile as part of ASIC design.
