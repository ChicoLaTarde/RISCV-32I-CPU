# Verification — wide single core, 2026-12-16

**1,320 runs / 153,744 retired instructions checked** against the sequential
RV32I model and complete 64 KB final data-memory images:

| Mode | Programs | Timing configurations | Runs | Instructions checked |
| --- | --- | --- | --- | --- |
| Four-wide decode, dual issue/retire | 110 | 8 | 880 | 102,496 |
| One-wide fallback | 110 | 2 | 220 | 25,624 |
| Wide, predictor disabled | 110 | 2 | 220 | 25,624 |

The wide matrix ran 109 programs in its initial sweep and the final paired-WAW
case across all eight configurations afterward. The fallback matrices likewise
ran 109 programs plus the paired-WAW case under both quick configurations.
All current cases have therefore passed the listed mode/timing combinations.
`make check` runs the complete current wide matrix and the one-wide quick set.

| ID | Caches | Instruction latency | Data latency | Interval | Random ready |
| --- | --- | --- | --- | --- | --- |
| 0 | off | 0 | 0 | 1 | off |
| 1 | off | 0 | 23 | 1 | off |
| 2 | off | 1 | 1 | 1 | off |
| 3 | off | 4 | 13 | 3 | on |
| 4 | on | 0 | 0 | 1 | off |
| 5 | on | 2 | 9 | 1 | off |
| 6 | on | 4 | 17 | 5 | on |
| 7 | on | 7 | 3 | 2 | on |

The two quick configurations are IDs 1 and 5. All 25 existing assembly
fixtures are included. Other cases cover RAW/WAR/WAW, eight source probes,
intra-bundle dependencies, two writes to one register, youngest rename priority,
x0, ROB full/wrap, partial admission, line starts at offsets 4/8/12, byte and
halfword memory operations, 64 KB addresses, branch aliasing, wrong-path stores,
traps/halts, faults and redirects in retirement lane 1, and reset in flight.

The wide matrix observed **5,736 four-instruction dispatch cycles**,
**25,384 dual-issue cycles**, and **22,378 paired-retirement cycles**. The
one-wide mode observed zero of these multi-instruction events. The directed
load-bypass case still proves younger independent work issues before an older
blocked instruction, while retirement remains in program order.

Retirement checks include instruction bits/PC, used source values, destination
writes, next PC, traps/halts, and per-instruction memory metadata. Wrong-path
instructions contribute neither architectural retirement nor backing writes.
The checker counts both retirement lanes; it does not infer retired work from
issue events or decoder activity.

Icarus `-g2012 -Wall` elaborates the single-core `hart`. All production sources
pass the manifest, explicit-net, single-clock and no-`generate`/`for` guards.
The archived dual-core files are excluded from production and current tests.

Slang/Yosys elaboration, process lowering, optimization and `check -assert`
passed with **zero frontend warnings and zero structural problems**. The
unmapped single-core netlist had 6,002 generic cells and 39,172 inferred memory
bits. These are not technology-mapped area or timing measurements. Fmax,
physical area, formal proof, UVM and hardware bring-up remain unmeasured or
unperformed.
