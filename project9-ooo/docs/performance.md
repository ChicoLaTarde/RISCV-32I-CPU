# CPI and throughput — 2026-12-16

Both single-core measurements use the same 25 compiled assembly programs,
empty caches at reset, enabled caches, instruction latency 2, data latency 9,
initiation interval 1, and no randomized readiness (single-core config 5).
Counts run from reset release through terminal retirement and include cold
fills, pipeline startup and data-cache drain. Post-halt verification settling
cycles are excluded. These are local tests, not the unreleased Gradescope
benchmark or its timing setup.

| Program | Before cycles | After cycles | Before CPI | After CPI | Fewer cycles |
| --- | --- | --- | --- | --- | --- |
| 06memory | 130 | 118 | 2.7660 | 2.5106 | 9.23% |
| factorial_2 | 146 | 120 | 2.9200 | 2.4000 | 17.81% |
| factorial_5 | 327 | 229 | 2.3869 | 1.6715 | 29.97% |
| sort | 4,089 | 2,232 | 2.1364 | 1.1661 | 45.41% |
| All 25, weighted | 8,664 | 6,652 | 2.1531 | 1.6531 | 23.22% |

Weighted CPI is total cycles divided by total retired instructions (4,024).
The JSON reports preserve each program's counts. Baseline predictor metadata
is marked disabled because that version did not connect the predictor.

## What changed

| Change | Mechanism |
| --- | --- |
| Predict taken paths | Connect existing hybrid/BTB/RAS; save prediction metadata per instruction |
| Avoid cache-hit wait | Complete a memory hit at issue; capture requests only when stalled |
| Remove head-boundary bubble | Issue the next memory operation as its predecessor commits |
| Keep a full window moving | Allocate the retiring ROB slot on the same edge |
| Break drain feedback | Separate state-only drain status from current request stall |
| Add second core | Two explicit independent harts with private memory ports |

Prediction is trained at retirement, so squashed instructions cannot train the
tables. Memory stays ordered and wrong-path stores are suppressed.

## Dual-core measurement

Two independent copies of sort start together with identical memory timing
(dual config 0: both instruction latencies 2 and data latencies 9).

- Core 0: 2,232 cycles / 1,914 instructions = 1.1661 CPI.
- Core 1: 2,232 cycles / 1,914 instructions = 1.1661 CPI.
- Cluster: 3,828 instructions / 2,232 elapsed cycles = **1.7151 aggregate IPC**.

Aggregate IPC uses common elapsed time, not the sum of active core cycles.
Adding another core does not lower one sequential job's CPI. The wrapper
provides private instruction/data ports per hart; software must supply two
jobs or partition its workload. No shared-memory coherence is implemented.

```sh
make -C project9-ooo cpi
make -C project9-ooo cpi CPI_CASE=assembly-sort
make -C project9-ooo dual-cpi
```

[Before](cpi-before.json), [after](cpi-after.json), and
[dual-core results](dual-results.json) are the machine-readable measurements.
`PROFILE` counts can overlap, so they should not be summed as separate stalls.
Fmax and mapped area have not been measured for this implementation.
