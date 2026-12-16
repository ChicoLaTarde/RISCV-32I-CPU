# Four-slot execution verification — 2026-12-16

**1,652 runs / 181,720 retired instructions** matched the sequential RV32I
oracle and complete 64 KB final backing-memory images.

| Mode | Programs | Timing configurations | Runs | Instructions checked |
| --- | --- | --- | --- | --- |
| Four execution/commit slots | 118 | 8 | 944 | 103,840 |
| Two execution/commit slots | 118 | 2 | 236 | 25,960 |
| One-wide fallback | 118 | 2 | 236 | 25,960 |
| Four slots, predictor off | 118 | 2 | 236 | 25,960 |

All 25 assembly fixtures are included. The two quick configurations are 1 and
5 in the matrix below. The 32-entry window is retained in each mode.

| ID | Caches | Instruction latency | Data latency | Interval | Random ready |
| --- | --- | --- | --- | --- | --- |
| 0 | off | 0 | 0 | 1 | off |
| 1 | off | 0 | 23 | 1 | off |
| 2 | off | 1 | 1 | 1 | off |
| 3 | off | 4 | 13 | 3 | on |
| 4 | on | 0 | 0 | 1 | off |
| 5 | on | 2 | 9 | 1 | off |
| 6 | on | 4 | 17 | 5 | on |
| 7 | on | 7 | 3 | 2 | on |

The four-slot matrix observed **8,298 four-issue cycles**, **8,150 four-commit
cycles**, and **44 five-completion cycles**. Maximum issue and commit were
both four. It also observed 11,974 full-window cycles and 268 cycles in which
an older memory response completed alongside execution work. The two-slot
mode observed maximum issue/commit of two; the one-wide mode observed one.

Directed coverage includes:

- Four simultaneous writers to one architectural register, with youngest commit priority.
- Intra-bundle RAW/WAW, WAR capture, x0, same-cycle completion-to-dispatch forwarding.
- Faults, halts and redirects in commit lanes 0 through 3; correct older-prefix commit.
- Thirty-two-entry pressure, wraparound, full-window reuse and partial admission.
- Legal issue roles, resolved operands and no duplicate producer completions.
- Ordered byte/halfword/word loads/stores, 64 KB addresses and buffered-store drain.
- Branch tag aliasing, wrong-path stores, nonzero reset PC and reset in flight.

The load-bypass test still proves younger independent work can execute ahead
of an older blocked instruction. The checker consumes all four retirement
records in order and compares instruction/PC, used source values, writes,
next PC, traps/halts, memory metadata and final bytes. Decoder or issue events
are never substituted for architectural retirement counts.

Icarus `-g2012 -Wall` elaboration passes. All 30 production files pass explicit
net, single-clock, complete-manifest and no-`generate`/`for` source checks.
Slang/Yosys process lowering, optimization and `check -assert` report zero
frontend warnings and zero structural problems for the single-core `hart`.
The unmapped netlist has 10,765 generic cells and 39,204 inferred memory bits;
these include implementation structures and are not cache-capacity or mapped
area measurements. Fmax, technology-mapped area, formal proof, UVM and hardware
bring-up remain unmeasured or unperformed.

```sh
make -C project9-ooo check
make -C project9-ooo test-predict-off
make -C project9-ooo synth YOSYS=yowasp-yosys
```

The default `check` runs source checks, the four-slot full matrix, and the
two-slot and one-wide quick sweeps. Predictor-off verification has its own
explicit target. CPI and width comparisons are recorded separately in
[performance](performance.md).
