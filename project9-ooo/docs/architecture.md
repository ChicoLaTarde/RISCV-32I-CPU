# Four-wide execution, one core

```mermaid
flowchart LR
  IC[128-bit I-cache hit packet] --> F[4-record fetch buffer]
  BP[Hybrid / BTB / RAS] --> F
  F --> D[4 decoders]
  D --> R[4-wide rename / 8 probes]
  R --> IQ[32 reservation stations]
  R --> ROB[32-entry ROB]
  IQ --> S[4 balanced oldest-ready selections]
  S --> X0[Slot 0: ALU / branch / address]
  S --> X123[Slots 1–3: three ALU / branch units]
  X0 --> M[Ordered LSU]
  M <--> DC[D-cache / buffers]
  X0 --> WB[5 independent result / wakeup lanes]
  X123 --> WB
  M --> WB
  WB --> IQ
  WB --> ROB
  ROB --> C[Up to 4 ordered commits]
  C --> RF[Architectural RF / 4 writes]
  RF --> R
  C -->|train one control| BP
  C -->|precise recovery| F
```

## Width and state ownership

Fetch/decode/rename admit at most four instructions per cycle. Four execution
slots and four commit lanes now match that supply. `BACKEND_WIDTH=2` selects
two execution/commit lanes without changing fetch width or the 32-entry window;
`WIDE_EN=0` selects the one-wide fallback. All modes use one `i_clk`.

The ROB and stations have 32 entries. Five-bit tags identify physical producers
in those entries. There is no separate physical register file/free list.
Architectural register state changes only at retirement. Eight read ports serve
the four decode lanes; four ordered write ports serve the commit lanes. A
repeated destination is written by the youngest committing lane. x0 never
acquires a mapping or changes value.

## Rename and completion

Sources resolve from committed registers, completed ROB results, or five
same-cycle completion buses. Unready operands wait on a producer tag. Within a
bundle, each source selects the newest matching older destination, and later
renames overwrite earlier mappings. Commit clears only a mapping still owned
by that producer tag. Full-window commit and allocation can reuse slots on the
same edge without losing the older operand values.

Four integer/branch execution units support the existing RV32I arithmetic,
logic, shifts, comparisons and branch/target checks. Slot 0 also calculates
addresses for the single LSU. Slots 1–3 select non-memory operations. An
older delayed memory response can finish with four current execution results,
so stations, dispatch and the ROB all accept five completion lanes. The
shared packed records carry producer tag, value and retirement metadata.

## Age selection

Each slot uses `ooo_oldest_select`, a balanced 32-candidate age tournament.
Its tree has five comparison levels, using age relative to the ROB head to
handle wraparound. Later slots mask earlier selections and memory operations,
so no instruction issues twice. The selections are ordered; the five-level
figure describes one selector, not the complete critical path across all
four slot decisions. Clock frequency has not been measured.

Waiting older work can be skipped by younger ready arithmetic/control work.
No same-cycle combinational dependency chain is invented between lanes:
consumers wake from completion and become schedulable after the clock edge.

## Memory and recovery

The LSU accepts at most one commit-ordered instruction. A memory operation
can enter when its predecessors commit on that edge; issue is suppressed on
recovery. Hits complete at issue. A stalled request is captured once and held
stable until the adapter releases its stall. The ALUs continue while memory
waits. This core does not perform speculative load replay or nonblocking demand
cache access. The existing split caches, prefetching, victim buffering and
write-through buffering remain connected.

Retirement accepts a ready prefix of up to four instructions. A redirect,
trap or halt in any lane commits the older prefix and suppresses successors.
Two controls do not commit together, keeping predictor/RAS updates ordered.
Recovery preserves committed RF writes, clears speculative state, and drains
an accepted old instruction-fetch response before using the redirected stream.
Terminal commit waits for buffered data writes and cache activity to drain.
Drain status is state-only, avoiding feedback through the current request's
combinational stall.

Five-bit tags are safe under these lifetimes: ALUs have no delayed results
surviving recovery, and memory never issues from a wrong path. Adding pipelined
units or speculative loads would require cancellation or generation-qualified
tags before slot reuse.

## Retained front end and caches

A default hit reads the existing 16-byte I-cache line. Fetch forms up to four
records, truncates at a line boundary or predicted taken branch, and consumes
only an admitted prefix. Each record preserves PC and prediction metadata.
Word-wide external memory ports are unchanged. Uncached/legacy operation
supplies one fetched instruction per response.

Prediction remains retirement-trained bimodal/gshare/chooser with tagged BTB
and resolved RAS. Default I/D caches are separate 1 KiB, four-way structures
with 16-byte lines and tree replacement. Prefetch logic and the D-cache victim
and write queues are retained; this update does not claim new cache policies
or a new ISA extension.

## Debug

| Signal/hierarchy | Meaning |
| --- | --- |
| `allocate_count`, `tail_tag` | Up to four admitted instructions |
| `rename.mapped`, `rename.map` | Newest physical producer per register |
| `issue_valids[3:0]`, `issued_entries` | Four selected instructions |
| `scheduler.pick0` … `pick3` | Balanced age-selection trees |
| `wakeups[4:0]`, `results[4:0]` | Four execution results plus memory completion |
| `head`, `second`, `third`, `fourth` | Ordered commit candidates |
| `retire_count`, `o_retire_lanes[3:0]` | Actual retired prefix and full records |
| `flush`, `recovery_pc`, `stopped` | Recovery and terminal state |

Read every valid retirement record oldest to youngest. The scalar legacy
outputs describe lane 0 only. `BACKEND` reports four-issue, four-commit,
five-completion counts and observed maximum widths. `PROFILE` conditions can
overlap and must not be summed as separate losses. Directed/reference tests
check registers, control flow, memory metadata and final backing bytes.
