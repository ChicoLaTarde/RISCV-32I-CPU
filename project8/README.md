# Project 8: single-issue RV32I optimization

The default design enables all four optimization categories. It remains a
single-issue, in-order RV32I core with one `i_clk`. No multiply/ISA extension,
extra issue lane, VLIW, out-of-order scheduler, or derived clock is used.
Project 6/7 remains unchanged. The external `hart` memory and retirement ports
are unchanged; submit every production source listed in `rtl/files.f` (24 files).

## Current design

```text
hart
├── cpu_core
│   ├── branch_predictor       tournament direction + tagged BTB + return stack
│   ├── pipeline_controller    interlocks, recovery, halt/trap
│   ├── operand_forwarding     newest producer and stalled-operand retention
│   └── five stages and FD/DX/XM/MW registers
├── instruction_memory_adapter
│   └── cache_advanced         1 KiB, four ways, prefetch buffers
└── data_memory_adapter
    └── cache_advanced         1 KiB, four ways, prefetch + LRU victim buffer
```

1. **Hybrid predictor and return-address stack.** A tournament chooser selects
   between PC-indexed bimodal and eight-bit-history gshare predictions, each
   using 256 two-bit counters. The 64-entry tagged BTB supplies targets; a
   16-entry resolved return stack predicts returns at different call sites.
   Both direction snapshots and the gshare index travel with the instruction.
   Chooser training rewards the correct predictor only when they disagreed.
   The stack handles link registers x1/x5, nested calls, and coroutine pop/push.
   Predictor updates happen once on Execute advancement. History/return-stack
   updates occur at resolution, so no speculative-state rollback is needed.
2. **Sequential prefetcher.** Observing consecutive lines arms a next-line read.
   Two completed lines and one in-flight line are held outside the main cache.
   Main/victim/prefetch hits proceed during the background fill. A same-line
   demand can use the completed fill; an unrelated demand cancels further
   prefetch reads and drains accepted responses before beginning its own fill.
   Store traffic has priority. Stores invalidate matching completed predictions
   and cancel matching in-flight data, preventing stale prefetched values.
   Prefetches stay within the current 1-KiB address region, respecting the
   smallest supplied memory size rather than reading beyond its boundary.
3. **Higher associativity.** Both main caches use 16 sets x 4 ways x 16-byte
   lines, still 1,024 B each. A three-bit tree-PLRU state per set selects victims;
   invalid ways are always used first. Two-way mode remains available.
4. **Expanded LRU victim buffer.** The D-cache has eleven fully associative,
   exclusive victim lines. Hits swap whole lines into the main cache without
   a memory refill. Ranked ages maintain true LRU, including swaps/removals.
   The comparison setting uses eight lines and round-robin insertion, matching
   the previous revision. All stores remain ordered, masked, write-through,
   write-allocate accesses and survive eviction from both levels.

This is a blocking CPU demand interface with hit-under-background-prefetch
support, not a general multiple-demand-MSHR non-blocking cache. Instruction
issue and retirement remain in order and one instruction wide.

## Capacity and memory protocol

| D-cache payload storage | Bytes |
| --- | ---: |
| Main cache: 64 lines | 1,024 |
| Eleven victim lines | 176 |
| Two completed prefetch lines | 32 |
| One partial prefetch line | 16 |
| Three queued write-through words | 12 |
| One captured store word | 4 |
| **Extra payload total** | **240** |

The 240-B extra payload is below the 256-B allowance. The instruction cache
uses no victim lines; its enabled extra payload is smaller. Tags, valid bits,
replacement state, and predicted addresses are metadata, not cached payload.
`cache.v` remains the unchanged two-way compatibility implementation; only one
cache implementation is instantiated per memory adapter, selected at elaboration.
The legacy and optimized data arrays do not coexist in an active cache path.

Backing requests issue only when ready, with full-word masks. Valid acknowledges
reads only. Stores enter an ordered write-through queue; no write response is
assumed. The core holds an architectural data request while stalled. A halt or
trap quiesces prefetching permanently until reset, drains accepted reads and
stores, and only then retires. Wrong-path instructions cannot update architectural
registers or issue stores. Architectural retirement metadata excludes refills.

## Reproduce and compare

From the repository root:

```sh
make -C project8 compile lint test test-official cache-test predictor-test check cpi
make -C project8 advanced-cache-test four-feature-test
```

The canonical production list is `rtl/files.f`; the supplied simulation memory
is `tb/tb_memory.v` and must not be submitted. All source paths are relative to
`project8`; tests share the manifest. The independent ISA reference is imported
from `project4-and-5/tb/run_pipeline_tests.py`; set `ECE552_REFERENCE_ROOT` to
that project directory when testing a copy outside this repository.

| Hart parameter | Default | Meaning |
| --- | ---: | --- |
| `CACHE_EN` | 1 | Enable separate instruction/data caches |
| `PREDICT_EN` | 1 | Enable branch/target prediction |
| `HYBRID_EN` | 1 | Tournament direction and return stack; 0 selects prior gshare |
| `CACHE_UPGRADE` | 1 | Use `cache_advanced`; 0 selects prior `cache.v` |
| `PREFETCH_EN` | 1 | Enable background next-line prefetching |
| `ASSOC_EN` | 1 | Four ways; 0 selects two ways at the same capacity |
| `VICTIM_EN` | 1 | Enable D-cache victim retention |
| `VICTIM_LRU_EN` | 1 | Eleven-line LRU variant; 0 selects eight-line round-robin |

`HYBRID_EN=0, CACHE_UPGRADE=0` reproduces the previous P8 revision, including
its gshare predictor and eight-line victim buffer. That setting reproduces all
25 pre-change official cycle counts. For the original uncached P6 comparison,
disable `CACHE_EN`, `PREDICT_EN`, `HYBRID_EN`, and `CACHE_UPGRADE`; `make cpi`
binds those flags automatically for its reference run.

`four-feature-test` compares the prior revision, each new category independently,
and all features combined: 150 official runs plus 126 64-KiB workload runs.
It checks complete architectural traces, ordered backing writes, and all final
memory bytes. `advanced-cache-test` adds masked stores, conflicts, sequential
streams, prefetch/store coherence, resets, immediate responses and randomized
readiness: 180,684 operations across 54 configurations. `cache-test` retains
27,024 compatibility-cache operations and the exact 400 supplied operation labels.
`predictor-test` covers both original gshare/BTB behavior and tournament/RAS
training, bounds, reset, and coroutine cases. `test` runs the 1,470-case full
pipeline timing regression; `check` runs the course validator and `lint` elaborates
with compiler warnings enabled. The supplied testbenches and memory are preserved.

`optimization-test` retains the older two-feature experiment in explicit legacy
mode. Current results go to `build/four_feature_results.json`; the measured
snapshot is `four_feature_results.json`. Historical `optimization_results.json`
and `baseline_cpi.json` remain unchanged. See `CPI_COMPARISON.md` for the report.

## Measured local results

Latency 4, request interval 2, cold caches. These workloads are not the unreleased
Gradescope benchmark. CPI changes are relative to the previous optimized P8.

| Workload | Previous CPI | All four CPI |
| --- | ---: | ---: |
| sort | 1.3271 | 1.2753 |
| 01add | 3.8512 | 3.3719 |
| stream-4KiB | 1.6570 | 1.1137 |
| eleven-conflicts | 4.7376 | 1.4735 |
| matrix-4x4-rv32i | 2.9051 | 2.0935 |

Features need not help every workload. For example, hybrid/RAS alone slightly
regresses the constructed matrix case; the combined design improves it strongly.
No new hidden-benchmark score, Fmax, or area is available. The user-reported
Gradescope baseline is CPI 1.7686 and area 1.0217 mm^2 with Fmax unavailable;
passing the <=1.62 target must be established by a new Gradescope run. Local
Yosys/nextpnr tools were unavailable, so no clock-frequency/area improvement is
claimed. Submit the report and demonstrate the optimizations as required.
