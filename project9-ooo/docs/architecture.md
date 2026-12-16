# Dataflow and correctness contracts

```mermaid
flowchart LR
  BP[Hybrid predictor / BTB / RAS] --> F[Fetch buffer]
  IC[I-cache adapter] --> F
  F --> D[Decode]
  D --> R[Rename map + architectural RF]
  R --> IQ[8 reservation stations]
  D --> ROB[8-entry ROB]
  IQ --> S[Oldest-ready scheduler]
  S --> X[ALU / branch / address]
  X -->|ALU completion| ROB
  X -->|head-only memory| LSU[Blocking LSU]
  LSU <--> DC[D-cache adapter]
  LSU -->|memory completion| ROB
  X -->|wakeup lane 0| IQ
  LSU -->|wakeup lane 1| IQ
  ROB --> C[In-order retirement]
  C -->|train once, correct path| BP
  C -->|commit register value| R
  C -->|redirect and squash| F
  C -->|squash| IQ
```

## Rename

Architectural state is the committed register file. A map bit says whether a
register's newest value belongs to an uncommitted ROB producer. The three-bit
tag identifies that producer's slot. Sources either capture an architectural
value, read an already completed ROB result, receive a same-cycle completion,
or wait on a producer tag. x0 always resolves to zero and never acquires a map.

Sources are resolved before allocating the destination mapping, including an
instruction that reads and writes the same register. Retirement clears a map
only if the retiring tag still owns it. A younger rename to the same register
wins over a simultaneous older commit. Captured values/tags eliminate WAR and
WAW execution constraints; true RAW dependencies still wait for their producer.

## Schedule and complete

Station numbers match ROB slot numbers. A station is released when it issues;
the corresponding ROB entry stays allocated until retirement. This keeps
allocation simple while retaining an eight-instruction window. The scheduler
starts at ROB head and chooses the first ready station in circular program
order. It can skip older instructions whose sources are unavailable.

ALU execution completes combinationally at the issue edge. A memory operation
also completes at that edge on a cache hit, without an intermediate request
register cycle. On a stall, the LSU captures the request and holds it stable
until the adapter releases its stall. Two independent completion
lanes update the ROB and wake waiting operands, including dispatch in the same
cycle. There is no ALU pipeline result left outstanding across a flush.

## Memory and recovery

A memory instruction may issue at ROB head, or on the edge retiring its
immediate predecessor. Recovery suppresses issue on that edge. The LSU owns
at most one transaction. Consequently, stores are ordered, younger loads cannot pass
older stores, and a wrong-path instruction cannot touch data memory. This
conservative policy avoids requiring a speculative load/store queue.

At a mispredicted branch's retirement, all older instructions have committed.
The architectural RF therefore already contains the recovery state. Clear
speculative mappings, stations and the ROB, then fetch the resolved next PC.
An accepted old instruction fetch is drained and discarded before fetching
from the redirect target. Terminal retirement waits for data-cache buffered
writes and refill/prefetch activity to drain. A separate state-only
`o_drain_busy` signal drives this decision. Feeding the current request's
combinational stall back into retirement would create a control loop through
same-cycle memory issue; separating the signals removes that feedback.

The speculative map and ROB can accept an allocation on a full-window cycle
that retires an entry. The old head's source values are read before its slot
is reused, and the rename map still clears only a mapping owned by that tag.

Three-bit tags are safe under these specific lifetime rules: no younger memory
request is outstanding at recovery, and ALU completion has no delayed pipeline.
Adding pipelined functional units or speculative loads requires cancellation
or generation-qualified tags to reject stale completions after slot reuse.

## Prediction

Each hart has a tagged 64-entry BTB, bimodal/gshare direction tables with a
chooser, and a resolved 16-entry return stack. The predicted next PC and table
index are captured when a fetch request is accepted and travel with the uop.
Retirement compares the actual next PC against that saved prediction. Correctly
predicted taken branches therefore continue without a squash. Predictor and
return-stack training happens once at nonfaulting retirement; wrong-path
instructions never train it. Conditional BTB targets use PC plus the branch
immediate even when the actual branch outcome is not taken.

`PREDICT_EN=0` selects sequential prediction. Prediction affects only the
fetch stream; a mismatch always recovers to the architecturally resolved PC.

## Two cores

`dual_core.core0` and `dual_core.core1` are complete, independent hart instances.
Both use the same clock; all reset, request/response and retirement signals
are indexed by core. Resetting one core does not touch the other's state.
Memory is private per core, so no coherence protocol or shared-memory arbiter
is needed at this boundary. The testbench loads different programs and checks
each core against its own sequential oracle and final backing-memory image.

The wrapper's sticky `o_halted` bits report terminal retirement. A halted or
faulting core does not stop the other core. Cluster throughput sums retired
instructions over common elapsed time; individual CPI uses each core's own
active cycles and retired count.

## Debug

Start with `ooo_tb.dut.core` in the VCD. Important signals:

| Signal/hierarchy | Meaning |
| --- | --- |
| `allocate`, `decoded`, `tail_tag` | Instruction enters the window |
| `rename.mapped`, `rename.map` | Newest speculative producer per register |
| `iq_occupied`, `iq_ready` | Waiting stations versus eligible stations |
| `scheduler.station0` ... `station7` | Captured operand values/readiness/tags |
| `issue_valid`, `issued` | Actual execution selection |
| `alu_wakeup`, `memory_wakeup` | Completion events and physical producer names |
| `load_store.request`, `memory_busy` | Held memory instruction and transaction |
| `rob_count`, `head_tag`, `head` | Window occupancy and next architectural instruction |
| `reorder_buffer.slot0` ... `slot7` | Per-instruction completion and retirement metadata |
| `retire`, `commit_write`, `flush`, `stopped` | Architectural events and recovery |

The testbench asserts ready-only issue, commit-ordered memory, bounded occupancy,
no outstanding LSU during recovery, legal backing requests, and no retirement
or writes after a terminal instruction. The Python checker compares every
retired instruction, source/result data, next PC, memory metadata and final
backing bytes with a sequential instruction-set model.

Icarus normally omits unpacked arrays from VCD output. Per-slot packed records
and the named scalar debug signals remain available; use retirement traces
for architectural comparison.

`PROFILE` reports fetch-empty, full-ROB, busy-LSU, head-wait, redirect and issue
counts. These conditions can overlap; do not add them as separate cycle losses.
Dual-core traces prefix retirement events with `C0` or `C1`.
