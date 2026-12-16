# Modular out-of-order RV32I — two-core cluster

Each hart dispatches, issues and retires at most one instruction per cycle.
An eight-entry reorder buffer (ROB) supplies physical producer names; eight
reservation stations let younger ready instructions execute around older
blocked instructions. Architectural register writes retire in program order.

`dual_core` instantiates two of these harts on one `i_clk`. Each has its own
reset, register file, ROB, predictor, I/D caches, backing-memory ports and
retirement lane. The single-core `hart` top remains available.

This is a separate research project on `feature/ooo-rv32i`. The repository-root
Makefile builds the original in-order processor. OOO and multicore execution
are outside the earlier Project 8 submission rules.

## Measured performance

Same cold-cache sort program and memory configuration: **2.1364 → 1.1661 CPI**,
with **45.41% fewer cycles**. Across all 25 assembly programs, weighted CPI
fell from **2.1531 to 1.6531**. Both runs use instruction latency 2, data latency
9, initiation interval 1, and enabled caches.

Two independent sort jobs on the two cores retire 3,828 instructions in 2,232
elapsed cycles: **1.7151 aggregate IPC**. Each core's CPI remains 1.1661. A
second core provides throughput for another job; software must supply the
parallel work. See [measurements](docs/performance.md) for before/after data.

## Run

Requires Python 3, Icarus Verilog with SystemVerilog support, and `vvp`.
From the repository root:

```sh
make -C project9-ooo check             # source checks, single-core + dual-core tests
make -C project9-ooo cpi               # all 25 assembly programs, fixed timing
make -C project9-ooo cpi CPI_CASE=assembly-sort
make -C project9-ooo dual-cpi          # two simultaneous sort jobs
make -C project9-ooo test-predict-off  # verify static-prediction fallback
make -C project9-ooo debug CASE=ooo-load-bypass
```

`cpi` writes `build/cpi.json`; `dual-cpi` writes `build/dual-cpi.json`. The debug
command writes a VCD waveform and a text event trace. It verifies that the
instruction at PC `0x08` executes before the older blocked PC `0x04`, with
retirement still in program order. Tests execute compiled RV32I instruction
images from `tests/asm/*.hex` and instruction streams generated in Python.

Individual runs and timing configurations are available through
`tb/run_tests.py`, `tb/run_cpi.py`, and `tb/run_dual_tests.py`; each supports
`--help`. CPI counts from reset release through terminal retirement, including
initial fills and final data-cache drain. Verification-only settling cycles
are excluded. Aggregate IPC uses elapsed cluster cycles, not summed core cycles.

## Module boundaries

| File | Responsibility |
| --- | --- |
| `rtl/dual_core.sv` | Two explicit hart instances, indexed ports, independent halt/reset |
| `rtl/hart.v` | Single hart, I/D cache adapters, separate drain-status connection |
| `rtl/ooo_types.sv` | Packed instruction, operand, prediction and result records |
| `rtl/ooo_frontend.sv` | BTB/hybrid/RAS prediction, fetch buffer, stale-response discard |
| `rtl/ooo_decode.sv` | Decoder and immediate generator adaptation |
| `rtl/ooo_rename.sv` | Architectural RF, speculative map, operand resolution |
| `rtl/ooo_scheduler.sv` | Eight stations and oldest-ready selection |
| `rtl/ooo_issue_entry.sv` | Waiting operand values/tags and completion wakeup |
| `rtl/ooo_rob.sv`, `rtl/ooo_rob_entry.sv` | Ordered allocation, result storage and retirement head |
| `rtl/ooo_execute.sv` | ALU, branch, effective address and alignment checks |
| `rtl/ooo_memory.sv` | Fall-through cache hits and held stalled transactions |
| `rtl/ooo_retire.sv` | Precise commit, prediction recovery and terminal drain |
| `rtl/common/` | Shared datapath, predictor and cache implementation |
| `tb/test_memory.sv` | Shared verification-only latency/backpressure model |

Typed records, explicit state ownership, a canonical source manifest and
retirement-based checking support debugging. Production RTL uses no
`generate`, `genvar` or procedural `for` constructs. All state uses `i_clk`.

`rtl/files.f` lists all production sources. `make lint` elaborates both tops and
checks source conventions. A Yosys build with `read_slang` can run structural
synthesis checks:

```sh
make -C project9-ooo synth YOSYS=yowasp-yosys             # dual_core
make -C project9-ooo synth YOSYS=yowasp-yosys TOP=hart
```

The dual-core structural check passed with zero frontend warnings and zero
structural problems. Fmax and technology-mapped area remain unmeasured; fewer
cycles do not establish a higher clock frequency. The course's Verilog-only
`ece552 validate` command is not this project's SystemVerilog checker.

## Memory and software boundary

Memory operations issue at ROB head, including the edge committing their
immediate predecessor. A younger load cannot bypass an uncommitted older
store. Wrong-path stores cannot escape. Traps and EBREAK retire precisely,
after older buffered writes drain; trap handlers are not implemented.

The two cores use **private memory spaces**. Port index 0/1 identifies the
hart. Connect each lane to its own instruction/data memory and load each
instruction memory with that core's program. `RESET_ADDR0` and `RESET_ADDR1`
select entry points; `i_rst[0]` and `i_rst[1]` reset cores independently.
`o_halted[0]`/`[1]` latch either terminal halt or trap. There is no coherent
shared-memory fabric or automatic partitioning of a single program.

Each hart is single-threaded and single-issue with the existing RV32I decoder's
instruction support. ROB-backed renaming uses no separate physical register
free list. Branch recovery remains at retirement. D-cache stage read-ahead is
disabled because this backend has no fixed Execute/Memory stage pair.

See [architecture/debug contracts](docs/architecture.md),
[verification](docs/verification.md), and the short [change log](CHANGELOG.md).
Shared sources began as snapshots of commit
`97322278afb8fa757ca42a15d588fab5dbf08d4d`; the data-memory adapter now has an
additional state-only drain-status output for this backend. Shared fixes need
to be applied deliberately to both projects.
