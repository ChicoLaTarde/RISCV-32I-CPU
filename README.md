# Project 8 RV32I processor

A single-issue, in-order RV32I processor with five pipeline stages, separate
instruction and data caches, and a hybrid branch predictor. The canonical
source list is [rtl/files.f](rtl/files.f). The top-level module is `hart`.

## Design

- **Pipeline.** Fetch, Decode, Execute, Memory, and Writeback communicate
  through the FD, DX, XM, and MW registers. Forwarding and load-use interlocks
  handle dependencies. A misprediction flushes younger instructions and
  redirects Fetch on the next cycle.
- **Branch prediction.** A two-bit chooser selects between bimodal and gshare
  direction predictions. The predictor uses a tagged branch target buffer and
  a return-address stack. Execute registers the training feedback.
- **Caches.** The default I-cache and D-cache each hold 1 KiB in 16 sets of
  four 16-byte lines. Both use tree PLRU and next-line prefetching. The D-cache
  adds an 11-line LRU victim buffer and a three-word write-through queue.
- **D-cache read-ahead.** Execute supplies a set index to synchronous data
  banks. Main-cache hits can complete in the normal Memory cycle. Same-set
  writes forward updated words, and victim or prefetch hits return a saved
  word on the next cycle. `DCACHE_READ_AHEAD` defaults to `1` in `hart.v`.

[Full-design schematic](full-design-schematic.pdf) ·
[Branch predictor schematic](hybrid-branch-predictor.pdf)

## Tools and measurements

| Task | Tool or target |
| --- | --- |
| RTL simulation and elaboration | Icarus Verilog (`iverilog`, `vvp`) |
| Regression and CPI analysis | Python 3 |
| RTL validation | `ece552 validate` |
| FPGA synthesis and routing | Yosys and nextpnr-ecp5 on Lattice ECP5-85k |
| Standard-cell area | Yosys with the Sky130 HD typical-corner library |

The latest recorded benchmark CPI is **1.1116**, against **1.7998** for the
reference. The five-seed ECP5 median is **46.53 MHz**, the Sky130 area is
**1.2859 mm²**, and cache capacity is within limit.
[Timing and benchmark results](CPI_COMPARISON.md)

## Run locally

Run from the repository root with the tools above on your `PATH`.

```sh
make lint check predictor-test advanced-cache-test alu-test
make cpi
make timing TIMING_SEED=1 TIMING_FREQ=100
```

The timing target routes the processor out of context and writes a JSON report
and text log under `build/`. Use `YOSYS` and `NEXTPNR` to supply
executable paths. Set `DCACHE_READ_AHEAD=1` explicitly for read-ahead simulations
and for the local ECP5 block-RAM mapping settings. Use `make area-stat`
for a generic synthesis cell count.

The architectural trace regressions require a separate checkout of the
reference model. Set `ECE552_REFERENCE_ROOT` to the directory containing its
`tb/run_pipeline_tests.py` before running `make test test-official`. The
reference model is available on the original `optimazation` branch.

[Change log](change_log.md) · [Measurement history](CPI_COMPARISON.md)
