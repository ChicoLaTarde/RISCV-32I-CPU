# Project 6 and 7 CPI Comparison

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
| add (`01add`) | 121 | 609 | 5.033 | 776 | 6.413 | 0.785x |
| memory (`06memory`) | 47 | 279 | 5.936 | 295 | 6.277 | 0.946x |
| sort | 1,914 | 12,064 | 6.303 | 3,465 | 1.810 | 3.482x |

Instruction retirement traces match between the two configurations.
Speedup below 1 means a slowdown: cold four-word refills and write allocation
cost more on these short runs than the cache saves. Sort reuses instructions
and data and completes in 28.7% of the baseline cycles.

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
make -C project6-and-7 cpi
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
