# Project 8: processor optimization


Project 8 starts from the optimized, reorganized Project 6/7 processor copied
on December 1, 2026. RTL and test behavior are unchanged at this starting point.
This directory is the development area for future performance work; the
`project6-and-7` directory remains the course baseline.

Planned experiments include instruction prefetching, wider issue/execution,
and out-of-order scheduling. These features are not implemented in this copy.
Add one architectural change at a time, preserve instruction/memory correctness,
and compare its cycles against `baseline_cpi.json`. Wider issue and out-of-order
execution will also require revisiting the current single-retirement testbench
contract. Preserve precise traps and store ordering when exploring speculation.

From the repository root, run the complete starting regression with:

```sh
make -C project8 compile lint test test-official cache-test check cpi
```

`baseline_cpi.json` records the starting cached and cache-disabled measurements.
`make -C project8 cpi` writes the current results to `build/cpi.json` without
replacing that baseline. The Project 6/7 submission notes and copied schematics
below are inherited reference material, not a Project 8 assignment specification.

The five-stage processor has separate 1 KiB instruction and data caches.
They are enabled by default with the hart parameter `CACHE_EN=1`.
`CACHE_EN=0` selects the original Project 6 memory path for regression and
performance comparisons. The external hart interface is unchanged.
Production modules are flat under `rtl/`; `rtl/files.f` lists all 22 files.
The Makefile and CPU regression/CPI runners share that source manifest.
Project 4 and 5 sources remain separate.

## RTL ownership and interfaces

```text
hart                            stable external memory and retire ports
├── cpu_core                     five-stage architectural datapath
│   ├── pipeline_controller      load-use, stall, flush, redirect, stop priority
│   ├── operand_forwarding       operand muxes and retention during memory stalls
│   │   └── forwarding_unit      newest eligible producer selection
│   ├── fetch/decode/execute/memory/writeback stages
│   └── fd/dx/xm/mw pipeline registers
├── instruction_memory_adapter   accepted fetch address and cache/bypass protocol
│   └── cache                    instruction cache when CACHE_EN=1
└── data_memory_adapter          data request lifetime and buffered-store drain
    └── cache                    data cache when CACHE_EN=1
```

All registers use the rising clock edge and synchronous active-high reset.
Sequential assignments are nonblocking; combinational assignments are complete.
Every production source declares `default_nettype none` and restores it at EOF.
The implementation remains Verilog compatible with the course checker, without
requiring SystemVerilog packages, interfaces, or an include path for submission.

| Boundary | Contract |
| --- | --- |
| Core instruction port | Request only when ready; ordered valid responses, including a response in the request cycle. Fetch retains or discards responses on stalls/redirects. |
| Core data port | Architectural aligned address, byte mask, and positioned store data. The core holds all request fields while the adapter stalls. A low stall completes the active access. |
| Cache request port | Busy is combinational on a miss/full write queue. After capture, drop ren/wen and hold the other request fields until busy clears. |
| Backing memory | Issue only on ready. Read responses are ordered; writes are accepted on ready and do not produce a valid response. |
| Terminal drain | Before halt/trap retirement, the data adapter waits for all older buffered stores to reach backing-memory acceptance. |
| Retire port | Valid qualifies the instruction and payload; cache line refills never appear as retired loads. |

Memory backpressure holds DX/XM and FD, while MW drains. A load-use dependency
holds FD and inserts a DX bubble when Memory can advance. Redirect/stop flushes
take priority over register holds. Execute redirects/stops are deferred while an
older Memory instruction stalls. Forwarded operands are retained through that
stall because Writeback continues to drain.

This refactor was compared with the original hierarchy using the original cache:
all 25 official retirement traces and cycle counts matched exactly. Enabling the
store/refill optimization below reduces cycles without changing those traces.

RV32I widths and the required two-way cache geometry remain fixed. Increasing
associativity requires changing the way arrays, hit selection, and replacement
state together. A target-specific RAM implementation would also require an
explicit read-latency contract; asynchronous arrays are retained for the course's
combinational hit interface. Simulation CPI does not establish achievable clock
frequency, area, SRAM mapping, or physical timing closure.

## Cache integration

- Instruction hits return combinationally, allowing one fetched word per
  cycle. A small interface adapter holds the accepted miss address while
  Fetch advances its request PC. A response buffer preserves instructions
  if Decode is stalled. Redirects discard wrong-path buffered responses and
  drain an outstanding fetch before requesting the target.
- A data-cache miss or blocked store freezes X/M and younger stages.
  Decode/Execute operands retain their forwarded values across the stall.
  Writeback drains normally and receives bubbles while Memory waits.
- Cache requests are issued once. Each adapter drops the request enable on
  following cycles while holding the Memory-stage address, mask, and data
  until the cache releases busy. A store-drain counter prevents a halt or
  trap from retiring before all buffered stores reach backing-memory acceptance.
  This counter and pending-request state belong to `data_memory_adapter`.
- Both cache backing ports use full-word transfers. `o_dmem_mask` is always
  `1111` with caches enabled. Retirement preserves the original CPU address,
  byte mask, positioned store data, and load word, so cache refills are not
  reported as retired loads.

## Cache module

Each cache has 32 sets, two ways, four 32-bit words per line, and 23-bit tags.
Invalid ways are used first. One `mru` bit per set records the most recently
used way; `nmru_way = !mru[set]` selects the victim when both ways are valid.
For two ways, this is also exact LRU. Combinational `next_state` logic is
separate from the clocked state, cache data, and write-buffer registers.

The three states are `IDLE`, `REFILL`, and `WRITE_THROUGH`. Read hits are
combinational. Write hits update the cached word and enqueue its full-word
write at the next edge. A three-entry ordered queue absorbs back-to-back
hit stores while backing memory is between ready cycles. A full queue stalls
and saves the request. Misses assert busy immediately. If memory is ready and
no older writes are queued, word zero is requested in that same cycle rather
than waiting for the next state. Each of the four words is requested once.
Separate send and receive
counters allow up to four reads for the current line to overlap. Every response
saves its word; word 3 installs the tag and valid bit. A write miss merges the
saved bytes and queues the resulting full word at that same edge when space is
available. A store targeting word 3 uses the arriving response rather than stale
array data. `WRITE_THROUGH` retains the queue-full fallback and blocked-hit path.
This removes one stall cycle per write miss in the measured official programs.

The supplied memory asserts valid for reads only. Buffered stores issue only
when ready; waiting for a write response would deadlock. Older buffered stores
are issued before a new miss starts reading backing memory. Transactions
commit in order. Reset invalidates the caches and clears pending requests and
buffered writes. No fixed memory latency is assumed; zero-cycle read responses
are also supported.

## Validation

From the repository root:

```sh
make -C project8 compile test test-official cache-test check
make -C project8 lint
make -C project8 cpi
```

- `compile` elaborates the supplied hart testbench with caches enabled.
- `test` compares complete retirement traces and architectural accesses with
  the independent Project 5 reference model. It runs 105 programs in seven
  instruction/data timing configurations, with caches both off and on:
  1,470 runs and 90,482 retired instructions. Checks include masked stores,
  cache conflicts, load-use forwarding, redirects during refill, reset,
  write-through bus values, buffered-store draining before halt, and every
  final backing-memory byte.
- `test-official` runs all 25 supplied assembly programs with the unchanged
  official hart testbench and compares its complete printed traces. It also
  checks the 23 rounded CPI targets supplied in the Gradescope report. A local
  guard rejects slowdowns over 2% and allows faster results; it does not define
  Gradescope's tolerance or scoring policy.
- `cache-test` checks 2,252 cache operations under six timing configurations
  (13,512 operations), including randomized ready stalls and immediate read
  responses. It checks exact request counts, all sets, words and byte masks,
  replacement, resets, pipelined refill responses, ordered buffered writes,
  cache data, and final backing memory. It also compares all 400 operations
  in the unchanged official cache testbench with a byte model, including the
  exact read/write HIT and MISS labels.
- `check` runs the course Verilog checker on all production sources.
  `lint` elaborates the production top with Icarus warnings enabled.
  `cache-compile` and `cache-check` target only the standalone cache.
- `cpi` compares the three recorded benchmarks against `CACHE_EN=0` under
  the same official testbench. It verifies matching instruction traces and
  writes `build/cpi.json`. See `CPI_COMPARISON.md` for measured results.

`test` uses `project4-and-5/tb/run_pipeline_tests.py` for the reference model.
Set `ECE552_REFERENCE_ROOT` to that project's directory if testing a copied
Project 6/7 directory outside the repository. Nonzero-latency tests use the
supplied memory unchanged. Its documented LATENCY=1 limitation is avoided by
using LATENCY >= 2; test-only fast paths cover zero-cycle responses.

The CPU regression also asserts that stalled data requests remain stable,
FD/DX flushes clear valid, and Fetch issues only when its adapter is ready.

The independent regression initializes backing data memory to zero. The
official hart testbench does not initialize it; programs must initialize
every byte they later read.

The 25 assembly binaries are included in `tests/asm/*.hex`. To regenerate
them from the original source archives with GNU RISC-V tools:

```sh
make -C project8 assemble
make -C project8 assemble RISCV_PREFIX=/path/to/riscv32-esp-elf-
```

## Submission

The default processor requires all 22 Verilog files listed in `rtl/files.f`,
including `cache.v`. Follow the assignment's filename and directory
requirements. `cache.v` alone still compiles for standalone cache grading.
The supplied memory model moved byte-for-byte to `tb/tb_memory.v`.
Do not submit `tb/tb_memory.v`, testbenches, test runners, or
generated simulation binaries.
