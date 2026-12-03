# Project 8 starting CPI comparison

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
| add (`01add`) | 121 | 609 | 5.033 | 466 | 3.851 | 1.307x |
| memory (`06memory`) | 47 | 279 | 5.936 | 184 | 3.915 | 1.516x |
| sort | 1,914 | 12,064 | 6.303 | 3,046 | 1.591 | 3.961x |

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
