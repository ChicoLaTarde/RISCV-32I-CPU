# Project 8 optimization progress and CPI comparison

## Benchmark and timing results

| Metric | Result |
| --- | --- |
| Benchmark CPI | **1.1116** (reference **1.7998**) |
| Cache capacity | Within limit |
| Fmax | **46.53 MHz** median (ECP5-85k, nextpnr) |
| Fmax runs | 46.56, 46.88, 45.44, 46.43, 46.53 MHz |
| Area | **1.2859 mm²** (Yosys, Sky130 HD typical corner) |

Compared with the previous run, median Fmax rose from 43.25 to
46.53 MHz (+7.6%) at the same benchmark CPI. Area increased from 1.2788 to
1.2859 mm².

## Execute-stage data-cache read-ahead

Gradescope measured both parameter settings on ECP5-85k. Disabling
read-ahead gave higher Fmax and lower benchmark CPI, so it is the default.

| Read-ahead | Benchmark CPI | Median Fmax | Sky130 area |
| --- | ---: | ---: | ---: |
| [Disabled](https://www.gradescope.com/courses/1354597/assignments/8407771/submissions/454331274?view=results) | 1.1043 | 43.41 MHz | 1.2619 mm² |
| [Enabled](https://www.gradescope.com/courses/1354597/assignments/8407771/submissions/454511224?view=results) | 1.1116 | 43.25 MHz | 1.2788 mm² |

Set `DCACHE_READ_AHEAD=1` to use the synchronous data banks in the advanced
D-cache. Execute computes the set index from the low address bits. The banks
sample that index at the same edge as XM. On a main-array hit, Memory selects
the requested word from the matching way in the existing cycle. The array
forwards just-written words on a same-set read/write collision. Victim and
prefetch hits promote their lines and return the saved word in the next cycle.
Refills also save the requested word so the RAM address can keep following
Execute while Memory is stalled.

```sh
make -C project8 test test-official cpi lint check DCACHE_READ_AHEAD=1
make -C project8 timing DCACHE_READ_AHEAD=1 TIMING_FREQ=300 TIMING_SEED=1
```

The read-ahead mode passed 2,226 pipeline runs covering both associativities and
all 25 official programs. Local sort took 2,509 cycles for 1,914 instructions
(CPI 1.3109). The ECP5 netlist used 19 block RAMs, including 16 for the D-cache
data banks. The forwarding buffer holds one 16-byte line and supplies only the
current RAM response.

Local ECP5-85k speed grade 8, out of context, with the 300 MHz constraint:

| Read-ahead | Seed 1 | Seed 2 | Seed 3 | Median | Median period |
| --- | ---: | ---: | ---: | ---: | ---: |
| Disabled | 54.32 MHz | 52.05 MHz | 50.43 MHz | 52.05 MHz | 19.21 ns |
| Enabled | 57.64 MHz | 55.32 MHz | 56.79 MHz | 56.79 MHz | 17.61 ns |

Median Fmax increased 9.1%. The read-ahead runs missed the 3.33 ns target. The
median seed's critical path ran from the Memory-stage address through D-cache
line selection and back to a block-RAM write input. Additional staging of
store hits or victim-line promotions gave lower throughput in the seed 1
trials. Read-ahead is opt-in because it uses 16 additional block RAMs and the
300 MHz target remains unmet.

## Local ECP5 timing comparison

Both revisions were routed out of context on an ECP5-85k, speed grade 8, with
Yosys 0.71+211 and nextpnr 0.11.1-146. The timing constraint was 100 MHz and the
runs used seeds 1, 2, and 3. The baseline is commit `48ffd96`.

| Revision | Routed Fmax by seed (MHz) | Median Fmax | Median period | Local sort CPI | ECP5 logic cells |
| --- | --- | ---: | ---: | ---: | ---: |
| Baseline | 44.71, 43.71, 43.51 | 43.71 MHz | 22.88 ns | 1.2753 | 18,027 |
| Registered fetch redirect and parallel branch logic | 57.95, 60.91, 56.76 | 57.95 MHz | 17.25 ns | 1.3109 | 18,591 |

The baseline's longest paths ran from Writeback forwarding through Execute
branch resolution to the Fetch buffer or instruction-cache prefetch logic.
After the change, all three seeds reported a longest path from the Memory
stage address register through the data-cache lookup and load result selection
to the Writeback result register. On the median seed, 14.27 ns of its 17.25 ns
came from routing.

Execute now compares forwarded branch operands directly and checks the saved
prediction against possible next PCs in parallel. A misprediction clears the
younger stages' valid bits immediately. Fetch applies the registered redirect
the following cycle using the corrected PC already saved in XM. Local sort
rose from 2,441 to 2,509 cycles. Combining the measured CPI and median Fmax
gives 29% higher estimated sort throughput.

A separate experiment registered the data-cache load response. It routed at
54.27 MHz on seed 1 and raised local sort CPI to 1.5084. Its longest path
moved to the instruction-cache write enable.

Run `make -C project8 timing TIMING_SEED=1` with Yosys and nextpnr-ecp5 on the
PATH. Each run writes `build/timing-<seed>.log` and the corresponding JSON
report. Hidden CPI, Gradescope Fmax, and ASIC area for the timing revision
require a separate run.

With the same optimized RTL and seeds, `NEXTPNR_FLAGS="--placer-heap-timingweight 30"`
routed at 59.76, 58.89, and 59.74 MHz. Median Fmax was 59.74 MHz. The clock
improvement came from placement, so the sort cycle count was still 2,509.

## Optimization log

Dates below are implementation/measurement dates; separate Git commit dates
are noted where they differ. Change notes are deliberately brief. Historical
local runs use latency 4 / interval 2 and cold caches; CPI is workload-specific.

| Date | Stage / record | Change | Add CPI | Memory CPI | Sort CPI |
| --- | --- | --- | ---: | ---: | ---: |
| 2026-11-19 | P6 baseline | No caches | 5.0331 | 5.9362 | 6.3030 |
| 2026-11-30 | `05e840f` | Separate I/D caches | 6.4132 | 6.2766 | 1.8103 |
| 2026-11-30 | Intermediate local run | Overlapped refills; write FIFO | 4.1074 | 4.1702 | 1.6055 |
| 2026-11-30 | `8aadd95` | Immediate refill start | 3.8512 | 3.9362 | 1.5940 |
| 2026-11-30 | `1cb1bec` | Refactor; merge stores early | 3.8512 | 3.9149 | 1.5914 |
| 2026-12-01 | `baseline_cpi.json` | Copy P8 baseline | 3.8512 | 3.9149 | 1.5914 |
| 2026-12-06 | `optimization_results.json` | Gshare/BTB; eight-line victim | 3.8512 | 3.9149 | 1.3271 |
| 2026-12-06 | `four_feature_results.json` | Hybrid/RAS; prefetch; four-way; LRU | **3.3719** | **3.4468** | **1.2753** |
| 2026-12-06 | `area_results.json` | Bank RAM; compact predictor; share ALU | **3.3719** | **3.4468** | **1.2753** |
| 2026-12-06 | `cache_simplification_results.json` | Split cache; simplify writes/PLRU | **3.3719** | **3.4468** | **1.2753** |
| 2026-12-06 | `no_generate_results.json` | Explicit wiring; bit-plane counters | **3.3719** | **3.4468** | **1.2753** |

The Project 8 copy was measured December 1 and committed December 3 as
`513a40f`. Both December 6 optimization stages are captured in commit `9f50501`;
their separate measurements are retained in the named JSON snapshots. The
intermediate refill/FIFO values are also retained in the local
`architecture_trace/before_first_request/summary.json` measurement artifact
outside this repository. Earlier committed values come from their saved CPI
reports. No exact time within an optimization date was recorded.

### Individual P8 optimizations — December 6, 2026

Each row compares the feature alone with its stated starting configuration.
These rows are ablations, not a cumulative sequence; gains must not be added.

| Stage | Change | Local workload | Before CPI | After CPI |
| --- | --- | --- | ---: | ---: |
| Initial P8 | Gshare + BTB | sort | 1.5914 | 1.3271 |
| Initial P8 | Eight-line victim | conflicting-lines | 6.0184 | 1.7270 |
| Follow-up | Hybrid + RAS | sort | 1.3271 | 1.3030 |
| Follow-up | Next-line prefetch | stream-4KiB | 1.6570 | 1.1166 |
| Follow-up | Four-way tree-PLRU | eleven-conflicts | 4.7376 | 1.5206 |
| Follow-up | Eleven-line LRU victim | eleven-conflicts | 4.7376 | 1.5206 |
| Combined follow-up | All four enabled | sort | 1.3271 | 1.2753 |
| Combined follow-up | All four enabled | stream-4KiB | 1.6570 | 1.1137 |
| Combined follow-up | All four enabled | eleven-conflicts | 4.7376 | 1.4735 |
| Combined follow-up | All four enabled | matrix-4x4-rv32i | 2.9051 | 2.0935 |

### Gradescope results

User-reported results; kept separate from local workloads. A dash means the
metric was not supplied. The result is linked to the uploaded submission;
local follow-up RTL changes require another submission for hardware metrics.

| Recorded | Result | Change | Hidden CPI | Fmax (MHz) | Area (mm^2) |
| --- | --- | --- | ---: | ---: | ---: |
| Earlier report | Prior benchmark result | Baseline | 1.7686 | — | 1.0217 |
| 2026-12-06 | [Submission 454246224](https://www.gradescope.com/courses/1354597/assignments/8407771/submissions/454246224) | Benchmark; capacity; Fmax | **1.0935** | **21.23** | Timed out |

Fmax runs (MHz): **24.26, 21.23, 22.83, 21.03, 21.01**; median **21.23 MHz**.
Platform: **Lattice ECP5-85k**, **nextpnr**, five fixed seeds. The values above
are the run results, not seed IDs. The hidden CPI target remains **<=1.62**;
the confirmed benchmark CPI **1.0935** against reference **1.7998** meets the
<=1.62 target. Gradescope also reports **cache capacity within limit** and
**area synthesis timed out**. There is no numeric area for this submission.
These results are for the pre-area-optimization revision, not the new RTL.

### Area pass — December 6, 2026

Short changes: [change_log.md](change_log.md). Full measurements and source hashes:
[area_results.json](area_results.json). Same Yosys 0.71 generic flow for all rows:
`synth -top hart -noabc; stat -json`.

| Revision | Generic cells | Mux cells | Observed synthesis seconds |
| --- | ---: | ---: | ---: |
| Before | 120,520 | 68,527 | 14.651 |
| Cache banking and store/tag changes | 101,260 | 47,745 | 8.539 |
| All area changes | **95,821** | **41,215** | 9.646 |

Total generic cells fell **20.5%**; mux cells fell **39.9%**. These are local
pre-library counts, not Sky130 mm² or ECP5 Fmax. Local Sky130 mapping attempts
did not reach final statistics; no physical area result is available. Another
Gradescope submission must measure the new RTL's area, Fmax, and hidden CPI.
The shared shifter adds selection logic, so the timing effect remains unknown.

All 1,470 CPU timing runs, 25 official programs, 180,684 advanced-cache operations,
27,024 compatibility-cache operations, 400 official cache labels, predictor
directed tests, 37,952 independent ALU vectors, lint and course checks passed.
All **150 official and 126 stress ablation runs** exactly matched the earlier
cycle counts; the saved pre-area snapshots remain unchanged. Cache capacities,
all four optimization features, single issue/in-order RV32I, and `i_clk` are preserved.

### Cache simplification — December 6, 2026

The subsequent cache cleanup separates the array, victim buffer, prefetcher,
and write queue from the three-state controller. `cache_advanced.v` shrank from
420 to 216 lines; the helpers retain the same cache features and interfaces.
The same generic synthesis flow reports **95,821 → 92,810 cells (−3.1%)**.
Local cycle counts are unchanged. This is not a new Gradescope CPI/Fmax/area
measurement. See [cache_simplification_results.json](cache_simplification_results.json).
The current source manifest contains **28 files**, including the four helpers.

### Explicit RTL — December 6, 2026

All 28 production files now avoid generation constructs and procedural loops.
Explicit cache-way/rank instances and reset assignments preserve the same policies;
parallel predictor bit planes retain independent two-bit saturation. Constant
adapter selection removes unused cache hardware during synthesis. Local cycles
are unchanged; generic cells are **95,085**, up **2.5%** from 92,810 and still
**21.1%** below the original 120,520. These counts are not physical area or Fmax.
The new controller is 221 lines. Measurements and hashes are in
[no_generate_results.json](no_generate_results.json).

## Historical measurements and detailed reports

Copied from Project 6/7 on December 1, 2026. These are the starting results
for Project 8; use `baseline_cpi.json` as the fixed comparison point.

The Project 6 processor without instruction or data caches is the baseline.
Project 7 uses separate 1 KiB instruction and data caches, enabled by default.

## Performance results

The original baseline was measured November 19, 2026. Both configurations
were rerun November 30, 2026, using `tb/tb.v` and the same program binaries in
`tests/asm/`. `CACHE_EN=0` reproduces the original baseline exactly;
`CACHE_EN=1` enables both caches. CPI is cycles per retired instruction;
lower is better.

| Program | Retired instructions | No-cache cycles | No-cache CPI | Cached cycles | Cached CPI | Speedup |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| add (`01add`)         | 121   | 609    | 5.033 | 466   | 3.851  | 1.307x |
| memory (`06memory`)   | 47    | 279    | 5.936 | 184   | 3.915  | 1.516x |
| sort                  | 1,914 | 12,064 | 6.303 | 3,046 | 1.591  | 3.961x |

Instruction retirement traces match between the two configurations. The
refill controller sends the first read in the miss-detection cycle when
memory is ready and no older writes are queued. It overlaps the remaining
word requests at memory's ready rate. A three-entry ordered write-through
queue absorbs hit stores between ready cycles. Sort completes in 25.2% of
the baseline cycles.

All 25 official programs pass accuracy checks locally. `make test-official`
compares 23 rounded CPI references supplied in the Gradescope report. Its
local regression guard rejects a slowdown over 2% while allowing faster
results; this is not a statement of Gradescope's tolerance or scoring policy.

Compared with the previous cached implementation, starting the first refill
read immediately saves 31 cycles on add, 11 on memory, and 22 on sort. Cache
geometry, NMRU replacement, and write policies are unchanged.

On the `optimazation` branch, separating the core, pipeline controller,
forwarding/operand retention, and memory adapters preserves all 25 official
retirement traces and cycle counts when using the original cache. The additional
store/refill change merges and queues a write miss at final line installation,
removing one cycle per write miss: memory saves 1 cycle (185 to 184),
factorial_5 saves 3 (308 to 305), and sort saves 5 (3,051 to 3,046).
Add remains at 466 cycles. All 25 optimized runs preserve complete retirement
traces and none has a cycle-count regression. These are simulation-cycle results;
the changed merge path has not been evaluated with synthesis or timing analysis.

## Baseline testbench settings

| Setting | Instruction memory | Data memory |
| --- | ---: | ---: |
| Cache in baseline | None | None |
| Memory size | 1,024 bytes | 1,024 bytes |
| `LATENCY` | 4 cycles | 4 cycles |
| `INTERVAL` | 2 cycles | 2 cycles |

The testbench counts cycles after reset is released through retirement of the
halting instruction. The totals include pipeline fill and stalls, and the
retired instruction count includes the halting instruction.

## Cache configuration and reproduction

Each cache has 32 sets, two ways, and 16-byte lines (four words), with NMRU
replacement. The data cache uses write-through and write allocation with
internal byte masking. Each run starts with empty caches, including all cold
misses. Backing-memory settings, reset, and cycle counting are unchanged.

From the repository root:

```sh
make -C project8 cpi
```

The comparison checks that complete instruction traces match and writes the
cycle counts, CPI, speedup, and program hashes to `build/cpi.json`.

```text
CPI = total cycles / retired instructions
Speedup at the same clock frequency = no-cache cycles / cached cycles
Execution time = total cycles / clock frequency
```

Use the exact cycle counts to calculate speedup rather than the rounded CPI
values. If the designs run at different clock frequencies, compare execution
times instead. The testbench uses a 10 ns clock period for simulation; actual
achievable hardware frequency requires synthesis and timing analysis.

The terminal's elapsed time measures how long the simulator runs on the Mac.
Use simulated cycles and CPI for this comparison.


## December 6: branch prediction and victim-cache report

The implementation remains single-issue, in-order RV32I with only `i_clk`.
The reported Gradescope baseline was CPI **1.7686**, area **1.0217 mm^2**,
Fmax **unavailable**. The hidden-benchmark target is **1.62 or lower**.
At this stage no new Gradescope result had been supplied. The measurements
below are local; the later Fmax report is recorded in the log above.

### Implementation and capacity

`branch_predictor.v` supplies a 64-entry full-tag BTB and 256 saturating two-bit
counters indexed by PC XOR eight-bit resolved global history (gshare). Fetch
saves the chosen successor and counter index through response buffering and
FD/DX. Execute trains once on advancement and redirects only when the actual
successor differs; traps and halt retain priority. Unconditional jumps use the
learned BTB target. Direction-history state is nonspeculative.

The D-cache keeps the required 1,024 B main data array and adds eight exclusive
16-B victim lines (128 B). A victim hit swaps the requested line back into the
main cache without a refill. Victim replacement uses an invalid slot first,
then round-robin insertion; main-cache replacement remains two-way NMRU/LRU.
Masked stores preserve other bytes and always enqueue the full-word
write-through result. Including the three queued words (12 B) and saved store
word (4 B), extra D-cache payload storage is 144 B, below 256 B. The I-cache
remains separate and its victim buffer is disabled. There is no ISA extension,
extra issue lane, out-of-order scheduling, gated clock, or divided clock.

### Before/after measurements

All measurements use memory latency 4 and request interval 2, cold caches,
unchanged instruction binaries, and the same retirement endpoint. Enable bits
are `PREDICT_EN` and `VICTIM_EN`. Each optimization is measured independently.

| Workload | Both off CPI | Predictor only | Victim only | Both on |
| --- | ---: | ---: | ---: | ---: |
| sort | 1.5914 | 1.3271 | 1.5914 | 1.3271 |
| factorial_5 | 2.2263 | 1.9343 | 2.2263 | 1.9343 |
| 06memory | 3.9149 | 3.9149 | 3.9149 | 3.9149 |
| stream-4KiB | 2.0526 | 1.6570 | 2.0526 | 1.6570 |
| conflicting-lines | 6.0184 | 5.8558 | 1.7270 | 1.5644 |
| data-dependent-branches | 1.3031 | 1.1397 | 1.3031 | 1.1397 |
| matrix-4x4-rv32i | 2.9249 | 2.9051 | 2.9249 | 2.9051 |
| eviction-and-high-address | 5.4671 | 5.4671 | 5.4671 | 5.4671 |

The predictor reduces official sort cycles from 3,046 to 2,540 (16.6% fewer
cycles), with identical architectural traces. On the constructed conflict
workload, victim buffering alone reduces cycles from 3,924 to 1,126 (71.3%
fewer cycles); both features reduce them to 1,020. That workload deliberately
exercises conflict retention and is not the hidden benchmark. Unchanged cells
in the table are retained to show where a feature did not improve performance.

### Evidence and reproduction

- All 25 official programs pass complete ISA-model retirement comparisons.
- The full CPU regression passes 1,470 runs and 90,482 retired instructions,
  across seven instruction/data timing configurations with caches off/on.
- Cache checks pass 27,024 operations across 12 victim/timing configurations,
  including randomized ready, immediate responses, all byte masks, reset,
  ordered writes, and final 64-KiB backing-memory contents.
- The unchanged official standalone cache test passes all 400 operation labels
  with the cache's default `VICTIM_EN=0` compatibility mode.
- Four-way feature ablation passes 100 official-program runs and 80 64-KiB
  stress runs, including high addresses, streaming, conflict, forced eviction,
  data-dependent branches, and RV32I repeated-addition matrix multiply.
- Predictor directed tests, Icarus warning-enabled elaboration, and the course
  Verilog checker pass. Every production clocked process uses `posedge i_clk`.
- `optimization_results.json` preserves full measured local results. The fixed
  `baseline_cpi.json` remains unchanged.

```sh
make -C project8 compile lint test test-official cache-test predictor-test check cpi
make -C project8 optimization-test
```

For the staff demonstration, toggle `PREDICT_EN` and `VICTIM_EN` separately,
show the resulting traces/CPI and victim-hit memory traffic, then show that
forced evictions preserve all backing-memory bytes. Submit all 23 Verilog
sources in `rtl/files.f`, including `branch_predictor.v`. Exclude simulation
models/testbenches. Run the new design on Gradescope and add the actual hidden
CPI, Fmax, and area here before submission of the final report. Local synthesis
and place-and-route were unavailable, so no Fmax/area improvement is claimed.


## Four-category follow-up: incremental improvements over the prior P8

These measurements use the immediately preceding gshare/BTB + eight-line victim
revision as the starting point, rather than the original uncached processor.
The implementation remains single-issue, in-order RV32I and uses only `i_clk`.

The four changes are (1) a bimodal/gshare tournament chooser plus a 16-entry
resolved return-address stack, (2) sequential next-line prefetching in separate
buffers with hits allowed during a background fill, (3) four-way tree-PLRU main
caches at the same 1-KiB capacity, and (4) an eleven-line true-LRU exclusive victim
buffer replacing the eight-line round-robin variant. Category (4) changes both
victim capacity and replacement; these results do not isolate LRU alone from
the extra three lines. The 64-entry BTB remains tagged and Execute recovers from
all incorrect successor predictions. Direction snapshots are carried alongside
the predicted successor and gshare index so delayed training remains correct.

Prefetching starts only after consecutive demand lines, stays inside the current
1-KiB region, and yields to stores/demand misses. In-flight matching data is
canceled on stores; completed matching predictions are invalidated. Terminal
instructions quiesce the prefetcher and drain accepted traffic before retirement.
This avoids post-halt requests and preserves write-through eviction correctness.

### Separate feature measurements

Latency 4 / interval 2, cold caches. 'Previous' uses `HYBRID_EN=0` and
`CACHE_UPGRADE=0`. Each other individual column changes one category relative
to that revision. 'All four' enables the full default design. Correctness is
verified independently; no throughput comparison substitutes for an ISA trace.

| Workload | Previous | Hybrid/RAS | Prefetch | Four-way | Expanded LRU victim | All four |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| sort | 1.3271 | 1.3030 | 1.2994 | 1.3271 | 1.3271 | 1.2753 |
| factorial_5 | 1.9343 | 1.9051 | 1.8759 | 1.9343 | 1.9343 | 1.8467 |
| 01add | 3.8512 | 3.8512 | 3.3719 | 3.8512 | 3.8512 | 3.3719 |
| 06memory | 3.9149 | 3.8298 | 3.5319 | 3.9149 | 3.9149 | 3.4468 |
| stream-4KiB | 1.6570 | 1.6540 | 1.1166 | 1.6570 | 1.6570 | 1.1137 |
| conflicting-lines | 1.5644 | 1.5399 | 1.5383 | 1.5644 | 1.5644 | 1.5138 |
| eleven-conflicts | 4.7376 | 4.7241 | 4.6846 | 1.5206 | 1.5206 | 1.4735 |
| hot-lines-with-cold-inserts | 2.6254 | 2.6000 | 2.5159 | 2.5206 | 2.4159 | 2.2810 |
| data-dependent-branches | 1.1397 | 1.1114 | 1.1382 | 1.1397 | 1.1397 | 1.1100 |
| matrix-4x4-rv32i | 2.9051 | 2.9306 | 2.1133 | 2.9051 | 2.9051 | 2.0935 |
| eviction-and-high-address | 5.4671 | 5.4671 | 4.8092 | 5.4671 | 5.4671 | 4.8092 |

The combined design reduces local stream cycles from 16,979 to 11,412 (32.8%),
eleven-conflict cycles from 5,633 to 1,752 (68.9%), matrix cycles from 2,051 to
1,478 (27.9%), and official sort cycles from 2,540 to 2,441 (3.9%). Independent
feature gains overlap and must not be added. Hybrid/RAS alone regresses the
constructed matrix workload from 2,051 to 2,069 cycles; that negative result is
retained rather than hidden. The hidden benchmark remains unreleased. At the
time of these local runs the new CPI had not been supplied. Submission
454246224 was subsequently confirmed at CPI 1.0935 and Fmax 21.23 MHz, with a
capacity pass and area synthesis timeout; see the log above. The earlier area
1.0217 mm^2 remains a separate measurement.

### Capacity, constraints, and validation

Each active main cache holds 64 x 16 B = 1,024 B. Extra D-cache payload is eleven
victim lines (176 B), two completed prefetch lines (32 B), one partial line (16 B),
three queued store words (12 B), and one saved store word (4 B): **240 B**, below
256 B. Tags, replacement state, and predicted addresses are metadata. The I-cache
has no enabled victim storage. No ISA extensions, wider issue, out-of-order
execution, additional clocks, or gated clocks were introduced. All sequential
production processes are clocked with `posedge i_clk`. Synthesis/Fmax/area have
not been evaluated locally and may trade off against the CPI gains.

- Full CPU regression: 1,470 runs / 90,482 checked retired instructions, with
  caches off/on and seven independent instruction/data timing combinations.
- Four-category ablation: 150 official runs plus 126 64-KiB workload runs,
  complete architectural traces, all final backing-memory bytes, and every
  write-through value/order verified. Prior-mode official cycles exactly match
  the pre-change executable for all 25 programs.
- Advanced cache: 180,684 operations / 54 feature/timing combinations; tests
  cover both associativities, prefetch off/on, victim off/on, both victim variants,
  all byte masks, sequential coherence, conflicts/evictions, resets, randomized
  ready, zero-cycle and pipelined read responses, and full 64-KiB memory contents.
- Legacy cache: 27,024 operations and all 400 unchanged official operation labels.
- Predictor tests: chooser training from captured outcomes, tagged BTB behavior,
  saved-index updates, dynamic/nested return targets, coroutine pop/push, stack
  overflow/underflow, counter saturation, reset and disabled behavior.
- Warning-enabled elaboration and the course Verilog checker pass.

```sh
make -C project8 compile lint test test-official cache-test predictor-test check cpi
make -C project8 advanced-cache-test four-feature-test
```

The current measured snapshot is `four_feature_results.json`. Staff can toggle
one category at a time, compare traces/CPI, observe the reduced backing reads,
and force victim/main eviction to demonstrate that stores really reached memory.
Submit all 28 RTL files in `rtl/files.f`, including the four cache helpers, `cache_advanced.v` and the
legacy compatibility `cache.v`, without simulation files. Fmax is recorded in
the log above, including CPI 1.0935 and the area synthesis timeout.
