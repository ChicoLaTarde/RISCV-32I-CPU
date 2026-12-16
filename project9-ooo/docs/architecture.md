# Single-core dataflow and correctness contracts

```mermaid
flowchart LR
  IC[16-byte I-cache hit line] --> F[Up to 4 fetch records]
  BP[Four prediction lookups] --> F
  F --> D[4 parallel decoders]
  D --> R[4-wide rename / 8 source probes]
  R --> IQ[16 reservation stations]
  R --> ROB[16-entry ROB / 4 allocations]
  IQ --> S[Oldest-ready selection]
  S --> X0[General ALU / branch / address]
  S --> X1[Second ALU / branch]
  X0 --> LSU[One ordered LSU]
  LSU <--> DC[D-cache]
  X0 --> WB[3 completion / wakeup lanes]
  X1 --> WB
  LSU --> WB
  WB --> IQ
  WB --> ROB
  ROB --> C[Up to 2 ordered commits]
  C --> RF[Architectural RF / 2 ordered writes]
  RF --> R
  C -->|prediction training| BP
  C -->|redirect / squash| F
```

## Fetch and decode

A resident 16-byte cache line supplies one to four words beginning at the
requested PC. Fetch stops at the line boundary and after the first predicted
taken control. Each instruction keeps its PC, predicted next PC and predictor
index. A four-record elastic buffer permits only prefix consumption; partial
ROB admission shifts the remaining records without refetching or dropping them.
A miss owns one accepted request. An old response after recovery is drained
and discarded before the redirected fetch proceeds. With caches disabled or
with the legacy adapter, each response supplies one instruction.

Four explicit `ooo_decode` instances independently decode the packet. Address
and register widths remain 32-bit RV32I; the 128-bit bundle is instruction
bandwidth, not a wider ISA. The predictor uses four lookup instances with
identical retirement updates; synthesis can merge equivalent state while
preserving the read paths. Prediction is committed-history hybrid/BTB/RAS.

## Four-wide rename

A four-bit producer tag names a live ROB slot. Eight operand probes resolve
four instructions' two sources from committed registers, completed ROB values,
or any of three same-cycle result buses. Otherwise the operand waits on its
producer tag.

Sources within a bundle are resolved in program order. A later lane reading
an earlier lane's destination waits on that earlier physical tag. Multiple
older matching writes choose the youngest preceding lane. Destination-map
updates run oldest to youngest, so the final mapping belongs to the newest
writer. Commit clears a mapping only if its tag still owns that mapping.
Two architectural writes to the same register give the younger commit lane
priority. x0 always reads zero and is never renamed or written.

## Schedule and complete

Sixteen stations correspond to the sixteen ROB slots. A station is freed on
issue; its ROB slot stays occupied until retirement. Selection starts at the
head and skips unresolved older work. Slot 0 can issue arithmetic, control or
an eligible memory instruction. Slot 1 chooses a distinct ready non-memory
instruction and has an independent ALU/branch unit.

At most one memory operation enters per cycle. It must be the current head or
become head after this edge's committed predecessors. Recovery suppresses both
issue slots. This prevents speculative stores and memory reordering without a
speculative load/store queue. A cache hit completes at the issue edge; a stall
captures the request and holds address, byte mask and data stable. An older
memory completion can coincide with two ALU completions, requiring three result
ports and three wakeup paths.

Four allocations and two commits can wrap independently. A full window may
reuse slots retired on the same edge. Operand values and tags are read before
slot reuse. No delayed ALU pipeline result survives a flush, and no younger
memory transaction is outstanding at recovery. Pipelined units or speculative
loads would need cancellation or generation-qualified completion tags.

## Paired retirement and recovery

Commit lane 0 is older. Lane 1 commits only after lane 0 is eligible and has
no redirect or terminal condition. A lane-1 trap, halt or prediction mismatch
commits the older instruction, then recovers using lane 1's resolved PC.
Faulting instructions cannot update registers or memory. Two control
instructions do not commit together, keeping predictor/RAS training to one
ordered update per cycle. A correctly predicted control can retire with an
ordinary instruction.

Architectural registers contain the committed recovery state. Recovery clears
the map, stations and ROB while retaining writes from the committing older
instructions. Terminal commit waits for buffered stores and cache activity to
drain. A separate state-only drain signal prevents feedback through the
current memory request's combinational stall.

## Debug and integration

The production hierarchy contains one `hart.core`. Useful waveform points:

| Signal/hierarchy | Meaning |
| --- | --- |
| `frontend.o_count`, `packets` | Available prefix of fetched instructions |
| `decode0` ... `decode3` | Parallel instruction decoders |
| `allocate_count`, `tail_tag` | Up to four admitted instructions |
| `rename.mapped`, `rename.map` | Newest producer per architectural register |
| `dispatch_entries` | Resolved intra-bundle dependencies |
| `iq_ready`, `iq_occupied` | Ready versus waiting stations |
| `issue_valid`, `issued` | First execution slot |
| `issue1_valid`, `issued1` | Second execution slot |
| `alu_wakeup`, `alu1_wakeup`, `memory_wakeup` | Three completion lanes |
| `head`, `second`, `retire_count` | Two architectural commit candidates |
| `o_retire_lanes` | Complete, ordered retirement records |
| `flush`, `recovery_pc`, `stopped` | Recovery and terminal control |

The testbench reads **both** retirement records in order each clock. Legacy
scalar output observes lane 0 only; use `WIDE_EN=0` for an unchanged scalar
monitor. `WIDTH` reports four-dispatch, dual-issue and dual-retire cycles.
`PROFILE` conditions can overlap and should not be added as separate stall
losses. `ISSUE`, `RET`, `MEM` and VCD output support instruction-by-instruction
comparison with the sequential oracle.
