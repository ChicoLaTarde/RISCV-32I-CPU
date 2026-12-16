# Verification — 2026-12-16

`make check`: **800 single-core runs passed; 49,344 retired instructions** matched the
sequential ISA oracle. Every run also checked retirement memory metadata and
the complete 64 KB final backing-memory image.

Each configuration ran the same 100 programs, including all 25 existing
assembly fixtures, randomized instruction streams and directed backend cases.
The readiness randomization is deterministic and reproducible.

| ID | Caches | Instruction latency | Data latency | Initiation interval | Random ready |
| --- | --- | --- | --- | --- | --- |
| 0 | off | 0 | 0 | 1 | off |
| 1 | off | 0 | 23 | 1 | off |
| 2 | off | 1 | 1 | 1 | off |
| 3 | off | 4 | 13 | 3 | on |
| 4 | on | 0 | 0 | 1 | off |
| 5 | on | 2 | 9 | 1 | off |
| 6 | on | 4 | 17 | 5 | on |
| 7 | on | 7 | 3 | 2 | on |

Directed coverage includes RAW/WAW/WAR dependencies, source/destination
overlap, x0, ROB full/wrap, simultaneous commit/rename, byte/halfword loads and
stores, 64 KB addresses, wrong-path stores/traps/halts, alignment faults,
JAL/JALR, backward branches, nonzero reset PC, and reset during pending work.

The `ooo-load-bypass` case under configuration 1 explicitly checks that the
younger independent instruction at PC `0x08` issues before the blocked older
instruction at PC `0x04`. Both retire in program order and match the ISA model.
The suite observed **100 simultaneous ALU/memory completion cycles** and
**19,083 full-window cycles**. These counts are functional coverage, not
performance measurements.

Predictor-disabled fallback: **200 additional runs / 12,336 instructions**
passed under the two quick configurations. BTB-tag alias recovery and buffered
byte-store drain pressure are included in the 100-program suite.

Dual-core verification: **132 runs / 71,204 instructions** matched two separate
ISA oracles and private 64 KB backing memories. Each of four timing setups ran
33 program pairs, including all 25 assembly fixtures on each core. Directed
pairs check distinct data at identical addresses, unequal program lengths,
one-core halt/trap, delayed startup, independent reset, different reset vectors,
and buffer drain while the other core is halted. There were **10,307 cycles**
with simultaneous retirement from both cores.

Icarus elaboration with `-g2012 -Wall`: no warnings. Production source checks
passed for all 29 files, including the complete manifest, explicit nets, one
clock, and absence of `generate`/procedural `for` constructs.

Yosys with the slang frontend successfully elaborated the cached
`dual_core`: zero frontend errors/warnings; `check -assert` found zero
structural problems after process lowering and optimization. The generic
netlist had 5,866 cells and 54,664 inferred memory bits. These are unmapped RTL
statistics, not standard-cell area or FPGA resource/timing estimates.

Reproduce the structural check with a Yosys build that includes `read_slang`:

```sh
make synth YOSYS=yowasp-yosys
```

No technology-mapped synthesis, timing closure, formal proof, UVM environment,
hardware bring-up or course-autograder qualification has been performed.
