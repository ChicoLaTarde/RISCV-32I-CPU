# Change log

## Timing and benchmark results

Median Fmax reached **46.53 MHz** on a Lattice ECP5-85k using Yosys and
nextpnr-ecp5. Benchmark CPI was **1.1116**, cache capacity was within limit,
and Yosys reported **1.2859 mm²** with the Sky130 HD typical-corner library.
Median Fmax increased **7.6%** from the previous run at the same CPI.
[Measurements and seed results](CPI_COMPARISON.md#benchmark-frequency-and-area)

## Pipeline and cache timing

- Registered the Fetch redirect while flushing younger stages immediately.
- Ran the branch comparisons and next-PC checks in parallel.
- Selected the requested cache word in parallel across sources, keeping
  whole-line selection for promotions.
- Captured Fetch response payloads as they arrive and controlled validity
  separately.
- Registered branch predictor training feedback to shorten the path from
  D-cache stall logic into the chooser.
- Added Execute-stage D-cache read-ahead with forwarding for overlapping RAM
  reads and writes.

## Cache and area work

- Split the cache controller into main array, victim buffer, prefetcher, and
  write queue modules.
- Banked the cache RAM, compacted tags, and reused the merged store word.
- Shared the ALU shifter and add/subtract datapath.
- Used explicit cache-way and rank instances and bit-plane predictor counters.

The area-focused revision reduced generic Yosys cells from **120,520 to
95,821**. Splitting the cache reduced the count to **92,810**, and explicit
RTL brought it to **95,085**. [Measurement details](area_results.json) ·
[Cache simplification](cache_simplification_results.json) ·
[Explicit RTL](no_generate_results.json)
