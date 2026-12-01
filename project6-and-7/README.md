# Project 6 and 7 processor

The five-stage processor has separate 1 KiB instruction and data caches.
They are enabled by default with the hart parameter `CACHE_EN=1`.
`CACHE_EN=0` selects the original Project 6 memory path for regression and
performance comparisons. The external hart interface is unchanged.
Production modules are flat under `rtl/`; the Makefile lists all 17 files.
Project 4 and 5 sources remain separate.

## Cache integration

- Instruction hits return combinationally, allowing one fetched word per
  cycle. A small interface adapter holds the accepted miss address while
  Fetch advances its request PC. A response buffer preserves instructions
  if Decode is stalled. Redirects discard wrong-path buffered responses and
  drain an outstanding fetch before requesting the target.
- A data-cache miss or blocked store freezes X/M and younger stages.
  Decode/Execute operands retain their forwarded values across the stall.
  Writeback drains normally and receives bubbles while Memory waits.
- Cache requests are issued once. The hart drops the request enable on
  following cycles while holding the Memory-stage address, mask, and data
  until the cache releases busy. A store-drain counter prevents a halt or
  trap from retiring before all buffered stores reach backing-memory acceptance.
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
saves its word; word 3 installs the tag and valid bit. A write miss then merges
the saved bytes and queues the resulting full word.

The supplied memory asserts valid for reads only. Buffered stores issue only
when ready; waiting for a write response would deadlock. Older buffered stores
are issued before a new miss starts reading backing memory. Transactions
commit in order. Reset invalidates the caches and clears pending requests and
buffered writes. No fixed memory latency is assumed; zero-cycle read responses
are also supported.

## Validation

From the repository root:

```sh
make -C project6-and-7 compile test test-official cache-test check
make -C project6-and-7 cpi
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
  `cache-compile` and `cache-check` target only the standalone cache.
- `cpi` compares the three recorded benchmarks against `CACHE_EN=0` under
  the same official testbench. It verifies matching instruction traces and
  writes `build/cpi.json`. See `CPI_COMPARISON.md` for measured results.

`test` uses `project4-and-5/tb/run_pipeline_tests.py` for the reference model.
Set `ECE552_REFERENCE_ROOT` to that project's directory if testing a copied
Project 6/7 directory outside the repository. Nonzero-latency tests use the
supplied memory unchanged. Its documented LATENCY=1 limitation is avoided by
using LATENCY >= 2; test-only fast paths cover zero-cycle responses.

The independent regression initializes backing data memory to zero. The
official hart testbench does not initialize it; programs must initialize
every byte they later read.

The 25 assembly binaries are included in `tests/asm/*.hex`. To regenerate
them from the original source archives with GNU RISC-V tools:

```sh
make -C project6-and-7 assemble
make -C project6-and-7 assemble RISCV_PREFIX=/path/to/riscv32-esp-elf-
```

## Submission

The default processor requires all 17 Verilog files listed by `RTL` in the
Makefile, including `cache.v`. Follow the assignment's filename and directory
requirements. Do not submit `rtl/tb_memory.v`, testbenches, test runners, or
generated simulation binaries.
