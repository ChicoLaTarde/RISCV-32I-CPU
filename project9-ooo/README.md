# Single-core RV32I — four-wide execution and retirement

One core with **four decode/rename/dispatch lanes**, a **32-entry ROB and issue
window**, **four issue slots**, four integer/branch execution units, one ordered
load/store unit, and **four in-order retirement lanes**. All state uses `i_clk`.
RV32I registers and ALUs stay 32 bits; a decode bundle contains up to four
32-bit instructions (128 bits total).

The front end reads up to four instructions from an existing 16-byte I-cache
line. It truncates the bundle after a predicted taken branch and preserves
prediction metadata for each instruction. Word-wide backing-memory ports are
unchanged; cache-disabled and legacy-cache operation fetch one word at a time.
Four decoders feed a matching four-wide rename, issue and commit path.

## Measured CPI

Sort: **0.9723 → 0.9039**. Independent arithmetic loop: **0.5176 → 0.2776**.
The 25-program weighted CPI improves **1.5174 → 1.4799** under identical memory
settings. Gains depend on available parallel work; Fmax is still unmeasured.
See [performance measurements](docs/performance.md) for controlled comparisons.

## CPU diagram

![Single-core four-wide OOO CPU](docs/cpu-architecture.svg)

[Editable draw.io schematic](docs/cpu-architecture.drawio) ·
[PNG preview](docs/cpu-architecture.png) · [Vector SVG](docs/cpu-architecture.svg)

## Run and measure

Requires Python 3, Icarus Verilog with SystemVerilog support, and `vvp`.
From the repository root:

```sh
make -C project9-ooo check
make -C project9-ooo cpi
make -C project9-ooo cpi CPI_CASE=assembly-sort
make -C project9-ooo backend-compare CPI_CASE=wide-alu-throughput
make -C project9-ooo test-predict-off
make -C project9-ooo debug CASE=ooo-load-bypass
```

The default build and tests instantiate **one hart**. The former dual-core
wrapper and tests are preserved only in `archive/dual-core` as historical
snapshots; they are excluded from production sources and current targets.

`cpi` compares with the previous two-issue report and writes `build/cpi.json`.
`backend-compare` measures two- versus four-slot backends in the same 32-entry
core, holding fetch, memory timing and cache configuration fixed.
`width-compare` also supports the one-wide fallback. The supplied
assembly fixtures and generated instruction streams are checked against a
sequential ISA oracle before reporting performance.

CPI counts from reset release through terminal retirement, including initial
fills and final data-cache drain. It divides by the total number of retired
instructions across all four retirement lanes. Verification-only settling cycles
are excluded. Fmax and mapped area are unmeasured; cycle savings do not imply
an unchanged clock period.

## Interfaces and modes

`hart` is the top level. Defaults are `WIDE_EN=1` and `BACKEND_WIDTH=4`.
`BACKEND_WIDTH=2` limits issue and commit to two; `WIDE_EN=0` limits fetch,
dispatch, issue and commit to one. All modes retain the 32-entry OOO window.
The existing 128-bit cache-hit fetch packets and four decode/rename lanes
remain connected in the two- and four-slot modes.

**Testbenches must consume all four `o_retire_lanes` records.** Each `retire_t`
contains a valid bit and complete architectural register, PC, trap and memory
information. Lane order is oldest to youngest. The original scalar retirement
ports describe lane 0 only; use `WIDE_EN=0` with a scalar-only monitor.
The supplied testbench checks every valid record and duplicate producer tags.

Prediction uses the hybrid bimodal/gshare chooser, tagged BTB and return stack.
Only committed, nonfaulting control flow trains prediction. Two controls do
not retire together, keeping predictor updates ordered. Any retirement lane
can redirect or terminate; older results commit before younger work is squashed.

Memory operations remain commit-ordered. A memory instruction can enter the
LSU when it reaches the head after this edge's commits. Wrong-path stores
cannot escape. Cache hits complete at issue; stalled requests are held stable.
Four execution results and an older memory response can complete together.
Each slot has the existing 32-bit RV32I ALU/branch capability. Slot 0 can also
issue the single ordered memory operation; slots 1–3 accept non-memory work.
Oldest-ready selection uses a balanced 32-candidate age tournament per slot.

## Modules

| File | Responsibility |
| --- | --- |
| `rtl/hart.v` | One core, I/D cache adapters, scalar and four-lane retirement |
| `rtl/ooo_types.sv` | Fetch/uop, operand, result, producer and retire records |
| `rtl/ooo_frontend.sv` | Four-instruction line packets, prediction snapshots, prefix consume |
| `rtl/ooo_decode.sv` | Decoder adaptation; four parallel instances in `ooo_core` |
| `rtl/ooo_rename.sv` | Four-lane rename, intra-bundle RAW/WAW resolution |
| `rtl/ooo_register_file.sv` | Eight read ports, four ordered commit writes; x0 fixed |
| `rtl/ooo_scheduler.sv` | Thirty-two stations; general slot plus three non-memory slots |
| `rtl/ooo_oldest_select.sv` | Balanced age tournament; five compare levels per selection |
| `rtl/ooo_issue_entry.sv` | Operand tags/values; five completion wakeup lanes |
| `rtl/ooo_rob.sv`, `rtl/ooo_rob_entry.sv` | Four allocations, four commits, thirty-two entries |
| `rtl/ooo_execute.sv` | ALU/branch/address logic; four instances |
| `rtl/ooo_memory.sv` | One ordered transaction with fall-through hit completion |
| `rtl/ooo_retire.sv` | Four-lane ordered commit, recovery and terminal drain |
| `rtl/common/` | Shared decoder, immediate, ALU, predictor and cache blocks |

Production RTL uses no `generate`, `genvar` or procedural `for` constructs.
The canonical `rtl/files.f` manifest drives builds, tests and synthesis. A
Yosys build with the slang frontend can run generic structural checks:

```sh
make -C project9-ooo synth YOSYS=yowasp-yosys
```

This is a separate research processor; superscalar OOO execution is outside
the earlier Project 8 single-issue/in-order submission rules. Privileged trap
handlers, speculative memory replay and RV32M are not implemented.

See [architecture/debug contracts](docs/architecture.md),
[performance](docs/performance.md), [verification](docs/verification.md), and
[the short change log](CHANGELOG.md).
