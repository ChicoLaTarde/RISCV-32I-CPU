# Four-wide execution performance

One core, RV32I, cold caches, instruction latency 2, data latency 9, interval 1,
and no randomized readiness (configuration 5). All architectural work is
checked against the ISA oracle before reporting CPI. The measurement includes
reset-release startup and final data-cache drain; post-halt settling is excluded.

| Workload | Previous 2-slot / 16-entry core | 2-slot / 32-entry comparison | 4-slot / 32-entry default |
| --- | --- | --- | --- |
| 06memory | 2.1064 | 2.1064 | 2.1064 |
| factorial_2 | 2.0000 | 2.0000 | 1.9400 |
| factorial_5 | 1.2628 | 1.2628 | 1.1971 |
| sort | 0.9723 | 0.9744 | 0.9039 |
| All 25, weighted | 1.5174 | 1.5184 | 1.4799 |

All 25 programs retire the same 4,024 instructions. The previous core took
6,106 cycles; the four-slot default takes 5,955, **2.47% fewer cycles**. Sort
improves from 1,861 to 1,730 cycles, **7.04% fewer cycles**. The current
32-entry two-slot mode takes 1,865 sort cycles; the wider backend therefore
saves **7.24%** against that controlled width comparison.

The independent arithmetic loop exposes available instruction-level parallelism:

| Current RTL mode | Cycles | Retired instructions | CPI |
| --- | --- | --- | --- |
| Two-slot backend | 3,417 | 6,602 | 0.5176 |
| Four-slot backend | 1,833 | 6,602 | 0.2776 |

That is **46.36% fewer cycles**, with four-issue, four-commit and five-completion
activity observed in verification. The theoretical retirement limit is four
instructions per cycle (CPI 0.25); dependencies, branches, memory and startup
prevent every workload from reaching it. Short cold-code assembly tests remain
limited by instruction supply, so their gains are much smaller than the warm
arithmetic loop. No claim is made about the unreleased Gradescope benchmark.

## Architecture changes

| Change | Implementation |
| --- | --- |
| Four execution slots | Four full existing integer/branch units; slot 0 also addresses memory |
| Thirty-two-entry window | Five-bit ROB producer names and thirty-two reservation stations |
| Balanced selection | Five-level age tournament per slot; earlier selections masked |
| Five completions | Four current execution results plus an older memory response |
| Four commits | Ready prefix, four RF writes, precise fault/redirect in any lane |
| Parameter comparison | `BACKEND_WIDTH=2/4`; `WIDE_EN=0` one-wide fallback |
| Existing accelerators | Four-wide decode, hybrid/BTB/RAS, split caches, prefetch/victim/write buffers retained |

Memory accesses remain commit-ordered and demand cache misses remain blocking
for the LSU. There is no speculative load replay, new ISA extension, or early
branch checkpoint mechanism in this update. Those limits explain why a wider
execution backend does not multiply every program's speed.

```sh
make -C project9-ooo cpi
make -C project9-ooo backend-compare CPI_CASE=assembly-sort
make -C project9-ooo backend-compare CPI_CASE=wide-alu-throughput
```

Machine-readable results: [previous default](cpi-before-exec4.json),
[current two-slot](cpi-backend2.json), [current four-slot](cpi-exec4.json),
[arithmetic two-slot](cpi-alu-backend2.json), and
[arithmetic four-slot](cpi-alu-exec4.json). Earlier reports remain historical.

Fmax and mapped area are unmeasured. Generic structural synthesis passed;
cycle savings alone do not establish a higher clock frequency or wall-clock
speed. Profile conditions may overlap and should not be added as independent
stall losses.
