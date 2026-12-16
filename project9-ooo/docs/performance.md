# Single-core CPI — four-wide front end

One core in every measurement. Instruction memory latency is 2 cycles, data
latency 9, interval 1, with caches enabled and cold at reset (configuration 5).
CPI includes startup and final drain and counts both ordered retirement lanes.
These are local programs, not the unreleased course benchmark.

| Program | Previous optimized core CPI | New one-wide CPI | New wide CPI |
| --- | --- | --- | --- |
| 06memory | 2.5106 | 2.5106 | 2.1064 |
| factorial_2 | 2.4000 | 2.4000 | 2.0000 |
| factorial_5 | 1.6715 | 1.6715 | 1.2628 |
| sort | 1.1661 | 1.1630 | 0.9723 |
| All 25, weighted | 1.6531 | 1.6516 | 1.5174 |

Sort: **2,232 → 1,861 cycles**, or **16.62% fewer cycles** than the previous
optimized single-core design. The same current RTL in one-wide mode takes
2,226 cycles; width alone saves **16.40%**. All 25 programs retire the same
4,024 architectural instructions. Weighted CPI is total cycles divided by
that total, not an unweighted average of per-program CPIs.

The generated `wide-alu-throughput` loop retires 6,602 instructions:

| Mode | Cycles | CPI |
| --- | --- | --- |
| Current one-wide | 6,686 | 1.0127 |
| Current wide | 3,417 | 0.5176 |

This workload has independent arithmetic chains and a warm repeated loop,
showing useful width near the two-issue throughput limit. It is a directed
throughput test, not a prediction for memory-bound or branch-heavy programs.
The decoder width is four instructions, issue and retirement width are two;
the peak retirement rate is two instructions per cycle.

## Changes

| Change | How |
| --- | --- |
| Four-wide supply/decode | Read existing 128-bit I-cache line; four explicit decoders |
| Four-wide rename | Eight operand probes; intra-bundle RAW/WAW handling |
| Larger OOO window | Sixteen ROB entries and reservation stations |
| Dual issue | General slot plus independent ALU/branch slot |
| Three result lanes | Two ALU results plus an older memory completion |
| Paired retirement | Two ordered writes; precise lane-1 recovery |
| Single-core focus | Archive dual-core wrapper/tests; default build is one hart |

```sh
make -C project9-ooo cpi
make -C project9-ooo width-compare CPI_CASE=assembly-sort
make -C project9-ooo width-compare CPI_CASE=wide-alu-throughput
```

Raw measurements: [previous optimized single core](cpi-before-wide.json),
[current one-wide](cpi-one-wide.json), [current wide](cpi-wide.json),
[arithmetic one-wide](cpi-alu-narrow.json), and
[arithmetic wide](cpi-alu-wide.json). Earlier `cpi-before.json` and
`cpi-after.json` preserve the first optimization phase.

Memory operations remain commit-ordered, so memory latency and branches can
limit gains even with wide decode. Fmax and mapped area are unmeasured; these
results establish cycle savings, not wall-clock speed at a measured frequency.
The old dual-core results are historical and excluded from current claims.
