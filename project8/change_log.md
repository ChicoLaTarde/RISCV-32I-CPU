# Change log

## Benchmark and timing results

Benchmark CPI **1.1116** (reference **1.7998**), cache capacity within limit,
median Fmax **46.53 MHz**, and Sky130 area **1.2859 mm²**. Median Fmax improved
by 7.6% over the previous run at the same CPI.
[Timing measurements and seed results](CPI_COMPARISON.md#benchmark-and-timing-results)

## 2026-12-06 — explicit RTL

| Changed | How |
| --- | --- |
| All production RTL | Remove generation constructs and procedural loops. |
| Cache/RF | Explicit banks, rank cells, resets, and wiring. |
| Predictor | Two bit planes; one-hot masked counter updates. |
| Adapters | Constant selection removes inactive cache hardware. |

Local CPI is unchanged. Generic cells: **95,085** (92,810 before this style change;
120,520 before area work). Details: [results](no_generate_results.json).

## 2026-12-06 — cache simplification

| Simplified | How |
| --- | --- |
| Controller | 420 → 216 lines; three named states. |
| Structure | Separate array, victim, prefetch, and write-queue modules. |
| Writes/PLRU | Clear word-write priority; independent per-set PLRU updates. |

Same local cycle counts and features. Generic cells: **95,821 → 92,810 (−3.1%)**.
Submit all **28** sources in `rtl/files.f`. Details: [results](cache_simplification_results.json).

## 2026-12-06 — area optimization

| Optimized | How |
| --- | --- |
| Cache RAM | Bank by way/word; share reads and one write port per bank. |
| Store merge | Keep the merged word in the existing saved-data register. |
| Cache tags | Remove redundant set-index bits. |
| Victim LRU | Select the oldest rank directly. |
| Predictor | Update independent two-bit counters; omit aligned address bits. |
| ALU | Share the barrel shifter and add/subtract datapath. |

Local generic cells: **120,520 → 95,821 (−20.5%)**; mux cells: **−39.9%**.
All regression tests passed; local cycle counts were unchanged.

Pre-change Gradescope: **CPI 1.0935**, **21.23 MHz**, capacity pass, area timed
out. New RTL needs another Gradescope run for hidden CPI, Fmax, and physical
area. Generic cells are an area proxy, not mm². Details: [area_results.json](area_results.json).
