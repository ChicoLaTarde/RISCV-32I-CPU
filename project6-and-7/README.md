# Project 6: multi-cycle memory

The five-stage processor is adapted from Project 5. The Project 5 sources
remain separate. Production modules are flat under `rtl/` and the Makefile
lists them explicitly.

## Memory protocol

- A request is issued only when its corresponding `ready` input is high.
- Fetch permits one outstanding request. If its response arrives while
  F/D is held, a one-entry instruction buffer preserves both instruction
  and request PC. Redirects discard buffered instructions and drain any
  stale outstanding response before fetching the new target.
- A load is requested once, then X/M and the younger stages hold until
  `i_dmem_valid`. Writeback drains normally and receives bubbles while
  Memory waits, so an older instruction cannot retire repeatedly.
- Stores finish at request acceptance. The supplied `tb_memory.v` asserts
  `o_valid` for reads only; its separate `o_wdone` is not a hart input.
  Waiting for `i_dmem_valid` after a store would deadlock with that model.
  Actual memory transactions complete in order.
- Redirects and stop events take effect only when Execute can advance past
  the older Memory instruction. Forwarded operands are retained across a
  Memory stall even after their Writeback producer has drained.
- Memory request information travels through M/W alongside the instruction.
  Retirement reports the original aligned address, mask, positioned write
  data, and raw read data, rather than the current Memory-stage request.

No fixed latency is assumed. Zero-cycle read responses are also supported
to keep the ready/valid boundary compatible with a future cache.

## Validation

From the repository root:

```sh
make -C project6-and-7 compile test test-official check
```

`compile` elaborates the supplied official hart testbench. `test` uses the
existing Project 5 instruction-level reference model and program generator
from `project4-and-5/tb/run_pipeline_tests.py`. It checks seven independent
instruction/data latency and initiation-interval configurations, including
fast responses, long stalls, redirects, resets, forwarding, and all six
memory-retirement outputs. The supplied `tb_memory.v` is used unchanged for
nonzero latencies; zero-cycle configurations use a test-only fast-memory path.
The official model has a documented LATENCY=1 limitation, so nonzero tests
use LATENCY >= 2.

Tests automatically include any assembled `tests/asm/*.hex` programs.
The 25 supplied basic and advanced assembly programs are included as assembled
binary `.hex` fixtures. With these present, `test` runs 99 programs across
seven timing configurations (693 simulations). `test-official` runs all 25
with the unchanged official testbench and compares the complete printed traces.

To regenerate the binary fixtures from the original source archives, use an
installed GNU RISC-V assembler and objcopy:

```sh
make -C project6-and-7 assemble
make -C project6-and-7 assemble RISCV_PREFIX=/path/to/riscv32-esp-elf-
```

The independent regression test initializes data memory to zero. The official
testbench does not initialize data memory; a standalone assembly program must
initialize every data byte that it later reads.

`check` runs the course Verilog checker against production sources only.

## Project 7 cache module

`rtl/cache.v` implements the 1 KiB, two-way cache: 32 sets, four 32-bit
words per line, 23-bit tags, and NMRU replacement. Invalid ways are used
first. The `lru` bit records the most recently used way; its inverse selects
the victim when both ways are valid.

The three states are `IDLE`, `REFILL`, and `WRITE_THROUGH`. Read hits are
combinational. Ready write hits update the cache and memory at the next
clock edge; a blocked write hit saves the request and stalls until memory
accepts it. Either kind of miss asserts busy immediately, saves the request,
and refills all four words with one outstanding read at a time. A pending
flag prevents duplicate requests. Every valid response saves its word,
including word 3; only then is the line marked valid.

Stores use write-through and write allocation. The saved byte mask merges
the requested bytes with the cached word, and the resulting full word is
written to backing memory. Store completion uses request acceptance, not
`i_mem_valid`, because the supplied memory produces valid for reads only.
Reset invalidates all lines and cancels pending cache work. Read output
remains available after the CPU drops read enable, while it holds the
request address as specified by the interface.

Run the cache checks from the repository root:

```sh
make -C project6-and-7 cache-compile cache-test cache-check
```

`cache-test` checks 2,252 operations under six memory timing configurations
(13,512 operations total), including randomized ready stalls and zero-cycle
read responses. It checks cache data, exact refill/write request counts,
refill addresses, all byte masks, all sets and words, NMRU eviction,
back-to-back requests, reset during refill, and final backing-memory bytes.
It also runs the unchanged supplied cache testbench and compares all 232
read results against a byte-addressed reference model. Testbench code is
excluded from the course rules checker.

The current hart remains the Project 6 implementation and does not yet
instantiate this cache. The existing processor tests and the no-cache CPI
baseline still apply; running the standalone cache tests does not measure
cached processor CPI.

## Submission

For the current Project 6 hart, use the 16 Verilog files listed by `RTL` in
the Makefile. `rtl/cache.v` is the additional Project 7 cache component.
Do not submit `rtl/tb_memory.v`, testbenches, or generated simulation binaries.
