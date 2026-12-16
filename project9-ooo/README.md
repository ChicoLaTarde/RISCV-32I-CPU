# Single-core, four-wide out-of-order RV32I

One core with **four decode/rename/dispatch lanes**, a **16-entry ROB and issue
window**, **two issue slots**, two integer/branch execution units, one ordered
load/store unit, and **two in-order retirement lanes**. All state uses `i_clk`.
RV32I registers and ALUs stay 32 bits; a decode bundle contains up to four
32-bit instructions (128 bits total).

The front end reads up to four instructions from an existing 16-byte I-cache
line. It truncates the bundle after a predicted taken branch and preserves
prediction metadata for each instruction. Word-wide backing-memory ports are
unchanged; cache-disabled and legacy-cache operation fetch one word at a time.
Four decoders therefore have a real instruction supply and a matching rename
path, rather than unused extra decoder instances.

## Run and measure

Requires Python 3, Icarus Verilog with SystemVerilog support, and `vvp`.
From the repository root:

```sh
make -C project9-ooo check
make -C project9-ooo cpi
make -C project9-ooo cpi CPI_CASE=assembly-sort
make -C project9-ooo width-compare CPI_CASE=wide-alu-throughput
make -C project9-ooo test-predict-off
make -C project9-ooo debug CASE=ooo-load-bypass
```

The default build and tests instantiate **one hart**. The former dual-core
wrapper and tests are preserved only in `archive/dual-core` as historical
snapshots; they are excluded from production sources and current targets.

`cpi` compares with the previous optimized single-core report and writes
`build/cpi.json`. `width-compare` runs the same current RTL in one-wide and
wide modes, holding memory timing and cache configuration fixed. The supplied
assembly fixtures and generated instruction streams are checked against a
sequential ISA oracle before reporting performance.

CPI counts from reset release through terminal retirement, including initial
fills and final data-cache drain. It divides by the total number of retired
instructions across both retirement lanes. Verification-only settling cycles
are excluded. Fmax and mapped area are unmeasured; cycle savings do not imply
an unchanged clock period.

## Interfaces and modes

`hart` is the top level. `WIDE_EN=1` is the default. `WIDE_EN=0` limits dispatch,
issue and retirement to one instruction per cycle, while retaining the
16-entry window and the same cache/predictor configuration.

**Wide-mode testbenches must consume both `o_retire_lanes` records.** Each
packed `retire_t` contains a valid bit and the complete architectural register,
PC, trap and memory information. Lane 0 is older than lane 1. The original
scalar `o_retire_*` ports describe lane 0 only; use `WIDE_EN=0` with a legacy
scalar-only retirement monitor. The supplied testbench handles both modes.

Prediction uses the hybrid bimodal/gshare chooser, tagged BTB and return stack.
Only committed, nonfaulting control flow trains prediction. Two controls do
not retire together, keeping predictor updates ordered. Either retirement lane
can redirect or terminate; older results commit before younger work is squashed.

Memory operations remain commit-ordered. A memory instruction can enter the
LSU when it reaches the head after this edge's commits. Wrong-path stores
cannot escape. Cache hits complete at issue; stalled requests are held stable.
Two ALU results and an older memory result can complete together.

## Modules

| File | Responsibility |
| --- | --- |
| `rtl/hart.v` | One core, I/D cache adapters, scalar and two-lane retirement |
| `rtl/ooo_types.sv` | Fetch/uop, operand, result, producer and retire records |
| `rtl/ooo_frontend.sv` | Four-instruction line packets, prediction snapshots, prefix consume |
| `rtl/ooo_decode.sv` | Decoder adaptation; four parallel instances in `ooo_core` |
| `rtl/ooo_rename.sv` | Four-lane rename, intra-bundle RAW/WAW resolution |
| `rtl/ooo_register_file.sv` | Eight read ports, two ordered commit writes; x0 fixed |
| `rtl/ooo_scheduler.sv` | Sixteen stations, oldest-ready general slot plus ALU-only slot |
| `rtl/ooo_issue_entry.sv` | Operand tags/values; three completion wakeup lanes |
| `rtl/ooo_rob.sv`, `rtl/ooo_rob_entry.sv` | Four allocations, two commits, sixteen entries |
| `rtl/ooo_execute.sv` | ALU/branch/address logic; two instances |
| `rtl/ooo_memory.sv` | One ordered transaction with fall-through hit completion |
| `rtl/ooo_retire.sv` | Ordered paired commit, recovery and terminal drain |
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
