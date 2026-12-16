# Change log

## Wide single-core update

| Date | Change | How |
| --- | --- | --- |
| 2026-12-16 | Single core | Archived dual-core wrapper/tests; default `hart` only |
| 2026-12-16 | Four-wide decode | 128-bit I-cache line packets; four decoders |
| 2026-12-16 | Four-wide rename | Eight probes; resolve intra-bundle RAW/WAW |
| 2026-12-16 | Larger window | Sixteen ROB entries and stations |
| 2026-12-16 | Dual issue | Second ALU/branch unit; three completion lanes |
| 2026-12-16 | Paired commit | Two ordered writes and precise lane-1 recovery |
| 2026-12-16 | Width checks | One-wide fallback; count both retirement lanes |

Sort: **1.1661 → 0.9723 CPI**. Arithmetic loop: **1.0127 → 0.5176 CPI**
(one-wide versus wide). All-25 weighted CPI: **1.6531 → 1.5174**.
Validation: **1,320 runs / 153,744 instructions**; synthesis structural checks
passed. Fmax and mapped area remain unmeasured.

## Earlier iterations

| Date | Change | How |
| --- | --- | --- |
| 2026-12-16 | Separate OOO core | New project and `feature/ooo-rv32i` branch |
| 2026-12-16 | Register renaming | ROB producer tags; guarded map clearing on commit |
| 2026-12-16 | Dynamic scheduling | Eight stations; oldest ready instruction issues |
| 2026-12-16 | Precise retirement | Eight-entry ROB; ordered commit and recovery |
| 2026-12-16 | Memory overlap | Independent ALU/memory result lanes; head-only LSU |
| 2026-12-16 | Modular RTL | Typed records, separate state owners, canonical manifest |
| 2026-12-16 | Debug/regression | Differential retirement, backing-memory checks, VCD target |

| 2026-12-16 | Branch prediction | Connected hybrid/BTB/RAS; train at retirement |
| 2026-12-16 | Cache-hit bypass | Complete hits at issue; hold stalled requests |
| 2026-12-16 | Fewer bubbles | Overlap predecessor commit/memory issue; reuse retiring ROB slot |
| 2026-12-16 | Drain handshake | State-only drain status removes request/commit feedback |
| 2026-12-16 | Two cores | Independent harts, resets, private memories and retire lanes |
| 2026-12-16 | CPI tooling | Per-program counts, baseline comparison, dual throughput |

Sort CPI: **2.1364 → 1.1661**; 25-program weighted CPI: **2.1531 → 1.6531**.
Two sort jobs: **1.7151 aggregate IPC**. Verification passed 800 single-core,
200 predictor-disabled, and 132 dual-core runs. Dual-core structural synthesis:
zero warnings/problems. Fmax and mapped area remain unmeasured.

