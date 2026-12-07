# Performance and verification results

## Benchmark, frequency, and area

FPGA frequency comes from Yosys synthesis and five nextpnr runs on a Lattice
ECP5-85k. Silicon area comes from a separate Yosys flow using the Sky130 HD
typical-corner standard-cell library.

| Run | Benchmark CPI | Median FPGA Fmax | Sky130 area |
| --- | ---: | ---: | ---: |
| D-cache read-ahead disabled | 1.1043 | 43.41 MHz | 1.2619 mm² |
| D-cache read-ahead enabled | 1.1116 | 43.25 MHz | 1.2788 mm² |
| Latest timing revision | **1.1116** | **46.53 MHz** | **1.2859 mm²** |

The reference benchmark CPI was **1.7998**. The latest run met the cache capacity
limit. Its five Fmax results were **46.56, 46.88, 45.44, 46.43, and 46.53 MHz**.
Compared with the preceding run, median Fmax rose **7.6%** at the same CPI.

## Local ECP5 experiments

These measurements used out-of-context routing on the ECP5-85k, speed grade 8.
Each row compares matched runs under the settings used in that experiment.

| Experiment | Before median | After median | Local sort cycles |
| --- | ---: | ---: | ---: |
| Registered Fetch redirect and parallel branch checks | 43.71 MHz | 57.95 MHz | 2,441 → 2,509 |
| Synchronous D-cache read-ahead, 300 MHz constraint | 52.05 MHz | 56.79 MHz | 2,509 → 2,509 |
| Narrower cache word selection | 52.05 MHz | 55.78 MHz | 2,509 → 2,509 |
| Fetch buffer payload capture | 55.78 MHz | 58.22 MHz | 2,509 → 2,509 |
| Registered branch predictor training feedback | 56.24 MHz | 58.88 MHz | 2,509 → 2,515 |

The local read-ahead experiment used 16 additional block RAMs and missed the
300 MHz constraint. The predictor feedback experiment moved the longest paths
to the I-cache prefetch tag registers in two seeds and the D-cache RAM write
port in the third. Local routing results and benchmark measurements use
different run settings and should be compared within their respective tables.

## Local CPI history

The local sort program uses the simulation memory model with latency 4,
request interval 2, and cold caches.

| Design milestone | Sort CPI |
| --- | ---: |
| Uncached baseline | 6.3030 |
| Separate instruction and data caches | 1.8103 |
| Overlapped refills and queued writes | 1.6055 |
| Immediate refill start | 1.5940 |
| Early store merge | 1.5914 |
| Gshare, tagged targets, and victim caching | 1.3271 |
| Hybrid prediction, next-line prefetching, four ways, and LRU victim replacement | 1.2753 |

Historical measurements are in [baseline_cpi.json](baseline_cpi.json),
[optimization_results.json](optimization_results.json),
[four_feature_results.json](four_feature_results.json),
[area_results.json](area_results.json),
[cache_simplification_results.json](cache_simplification_results.json), and
[no_generate_results.json](no_generate_results.json).

## Verification

Icarus Verilog and Python were used for architectural trace comparison,
memory-transaction checking, and CPI measurements. The read-ahead and predictor
feedback revision passed **2,226 pipeline cases** and **25 benchmark programs**.
The cache word-selection revision passed **180,684 operations across 54 cache
configurations**. Directed predictor tests and independent ALU vectors provide
additional coverage.
