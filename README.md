# RTL Formal Verification

[![CI](https://github.com/yuhang997613/rtl-formal/actions/workflows/ci.yml/badge.svg)](https://github.com/yuhang997613/rtl-formal/actions/workflows/ci.yml) [![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

> One repository, one subproject — part of a [29-repository research portfolio](https://github.com/yuhang997613?tab=repositories).

Rocq/Coq models and proofs for the QIS instruction set, the PEMQT control
machinery, and the QSL failure/lowering contracts, plus three NuSMV temporal
models of the same control logic and a dependency-free Python harness that
mirrors the Coq semantics as an executable reference.

## What this is

This repository is the *formal* side of the QIS stack. Each `.v` file defines
an operational semantics (a register file, an instruction, an FSM step, a
contract) and then proves properties about it: program-counter progress,
write-set isolation, state preservation, bounded results, reversibility
classification, arithmetic refinement of the lowering sequence, Lyapunov
descent, and "no silent acceptance" for the compiler layers. The proofs are
ordinary Coq scripts — no `admit`, no `Admitted`, no `Axiom` in the files the
project declares as its verification target (one `Hypothesis` is used as a
section parameter, see [docs/REVIEW.md](docs/REVIEW.md)).

The `nusmv/` directory holds LTL models of three temporal controllers. They are
specification artifacts: nothing in the repository model-checks them, and no
`nusmv` binary was available during this review.

## Why it exists

RTL for this stack is written and simulated elsewhere; what is needed here is a
*checkable* statement of what the RTL is supposed to do, and a way to catch the
case where an instruction silently drops a bit, a pipeline stage loses
progress, or a lowering step emits an instruction sequence that does not equal
its mathematical specification. The Coq files provide the statements, the
Python mirror (`qis_formal/reference.py`, `qis_formal/coq_cross_verify.py`)
makes the same semantics executable for cross-checking, and `verify.py` keeps
the exported tree byte-identical to what was audited.

## Quick start

No third-party Python packages are required for the repository self-check.

```bash
# 1. Repository self-check: provenance hashes, Python compile, README links.
python verify.py

# 2. Executable reference semantics: 33 properties.
python -X utf8 -m qis_formal.reference     # -X utf8 avoids a GBK console crash

# 3. Test suite (see the note below about the one test that needs a sibling repo).
python -m pytest tests_qis_formal -q

# 4. Compile the Coq proof targets (requires coqc / Rocq; absent in this review).
cd qis_formal
coqc -q QIS_Formal_Core.v
coqc -q QIS_Full_ISA_Coq.v
coqc -q QIS_Extension_Instructions_Coq.v
coqc -q QIS_5Domain_Invariance.v
coqc -q QIS_Hybrid_Coq.v
coqc -q QIS_Energy_Budget.v
coqc -q QIS_Contract_Predicates.v
coqc -q QIS_Qext_Semantics.v
coqc -q PEMQT_Domain_Folding_Coq.v
coqc -q QSL_Failure_Contract.v
coqc -q QSL_Lowering_Refinement.v
coqc -q spec/QIS_Formal_text_spec.v
```

Order matters: `QIS_Full_ISA_Coq.v` requires `QIS_Formal_Core.vo`,
`QIS_Extension_Instructions_Coq.v` requires both, and
`PEMQT_Domain_Folding_Coq.v` requires `QIS_5Domain_Invariance.vo`.

`make verify`, `make test`, `make properties`, `make coq` wrap the same
commands (see [Makefile](Makefile); `make` is not installed everywhere).
`make coq` fails loudly when `coqc` is absent instead of skipping the proofs.

## CI

[.github/workflows/ci.yml](.github/workflows/ci.yml) runs three jobs:

| Job | Blocking | Content |
|---|---|---|
| `verify` | yes | `verify.py`, the pytest suite (minus the one case that needs `qis_debugger`), the 33 reference properties, package import |
| `coq` | advisory | installs Coq via `apt-get`, compiles the twelve targets in dependency order, runs the two non-target files, and fails if a target contains `admit`/`Admitted` |
| `nusmv` | advisory | best-effort NuSMV install, `check_ltlspec` on the three models, or a notice that the toolchain is absent |

The Coq and NuSMV jobs are `continue-on-error`: the toolchain of record is
Rocq 9.0.1 rather than the runner's Coq, and NuSMV is not dependably packaged,
so their failures are signals rather than gates. Neither job could be executed
during this review (no network, no Coq, no NuSMV); the workflow's shell steps
were dry-run with a stub `coqc` and are documented as unverified in
[docs/REVIEW.md](docs/REVIEW.md) §6.

## Proof inventory

Fourteen substantive Coq files, 455 `Theorem`/`Lemma`/`Corollary`
declarations, plus ten throwaway probes in `qis_formal/scratch/` that are not
part of any target.

| File | Declarations | Proof shape | In `VERIFIED_TARGET.json` target | Compile status in this review |
|---|---:|---|---|---|
| `qis_formal/QIS_Formal_Core.v` | 60 | 60 `Qed` | yes | not recompiled (no `coqc`); artifact claims PASS |
| `qis_formal/QIS_Full_ISA_Coq.v` | 112 | 112 `Qed` | yes | not recompiled; artifact claims PASS |
| `qis_formal/QIS_Extension_Instructions_Coq.v` | 72 | 72 `Qed` | yes | not recompiled; artifact claims PASS |
| `qis_formal/QIS_5Domain_Invariance.v` | 40 | 39 `Qed` + 1 `Defined` | yes | not recompiled; artifact claims PASS |
| `qis_formal/QIS_Hybrid_Coq.v` | 22 | 22 `Qed` | yes | not recompiled; artifact claims PASS |
| `qis_formal/QIS_Energy_Budget.v` | 6 | 6 `Qed` | yes | not recompiled; artifact claims PASS |
| `qis_formal/QIS_Contract_Predicates.v` | 6 | 6 `Qed` | yes | not recompiled; artifact claims PASS |
| `qis_formal/QIS_Qext_Semantics.v` | 14 | 14 `Qed` (evaluation proofs) | yes | not recompiled; artifact claims PASS |
| `qis_formal/PEMQT_Domain_Folding_Coq.v` | 12 | 12 `Qed` | yes | not recompiled; artifact claims PASS |
| `qis_formal/QSL_Failure_Contract.v` | 6 | 6 `Qed` (one record built by `Defined`) | yes | not recompiled; artifact claims PASS |
| `qis_formal/QSL_Lowering_Refinement.v` | 23 | 23 `Qed` | yes | not recompiled; artifact claims PASS |
| `qis_formal/spec/QIS_Formal_text_spec.v` | 44 | 44 `Qed` | yes | not recompiled; artifact claims PASS |
| `qis_formal/QIS_FSM_v4.v` | 8 | 8 `Qed` | **no** | not recompiled; no artifact claim |
| `qis_formal/QIS_Refinement_v4.v` | 30 | 30 `Qed` | **no** | not recompiled; no artifact claim |
| **total** | **455** | 454 `Qed` + 1 `Defined` theorem (plus 2 `Defined` record proofs) | 417 of 455 | **0 recompiled here** |

The two files outside the declared target (`QIS_FSM_v4.v`, 8 declarations;
`QIS_Refinement_v4.v`, 30 declarations) are self-contained and compile-order
independent; they are simply not listed in `qis_formal/verify_target.py`. That
script's `TARGET` list, not the directory, defines "verified target".

`Admitted` appears once in the tree, in `qis_formal/scratch/test_lemmas3.v`
(a scratch probe), never in a target file.

### Representative theorem statements

Statements quoted from the sources, lightly re-wrapped. `rf` is the
`RegisterFile` record, `pc`/`gpr`/`acc`/`psi_re` are its projections.

| Theorem | File | Statement (abridged) |
|---|---|---|
| `QWT_advances_pc` | `QIS_Formal_Core.v` | `forall rf rd rs1, pc (QWT_semantics rf rd rs1) = pc rf + 1` |
| `QWT_preserves_psi_re` | `QIS_Formal_Core.v` | `forall rf rd rs1, psi_re (QWT_semantics rf rd rs1) = psi_re rf` |
| `QWT_sets_rd` | `QIS_Formal_Core.v` | `gpr_get … rd = u32_wrap (gray_mult (gray_encode (gpr_get rf rs1)))` |
| `gpr_set_get_eq` | `QIS_Formal_Core.v` | in-bounds write then read returns the value |
| `u32_wrap_lt_mask` | `QIS_Formal_Core.v` | `forall x, u32_wrap x < MASK32` |
| `BEQ_taken` / `BEQ_not_taken` | `QIS_Formal_Core.v` | taken branch sets `pc = u32_wrap imm`, untaken advances by 1 |
| `QENT_commutative` / `QENT_involutive` | `QIS_Formal_Core.v` | XOR operand symmetry and self-inverse |
| `JAL_sets_rd` | `QIS_Full_ISA_Coq.v` | link register receives `u32_wrap (pc rf + 1)` |
| `LD_addr_bounded` | `QIS_Full_ISA_Coq.v` | `0 <= emram_addr x < 256` |
| `all_instructions_advance_pc` | `QIS_Full_ISA_Coq.v` | conjunction over every v3.2 non-control instruction |
| `QKD_DETECT_flags_blinding_attack` | `QIS_Full_ISA_Coq.v` | `gpr rs1 >= BB84_QBER_THRESHOLD -> rd = u32_wrap 10` |
| `all_39_instructions_classified` | `QIS_Extension_Instructions_Coq.v` | conjunction of every `rev_*` classification |
| `WNORM_irreversible_value_witness` | `QIS_Extension_Instructions_Coq.v` | `wnorm_sign 2 = wnorm_sign 3 /\ 2 <> 3` (witnesses irreversibility) |
| `hyb_all_advances_pc` | `QIS_Hybrid_Coq.v` | `forall op, pc (hyb_exec op …) = pc rf + 1` |
| `energy_conservation_5d` | `QIS_5Domain_Invariance.v` | sum of the five `*_in` energies equals sum of the five `*_out` energies |
| `lyapunov_decreasing` | `QIS_5Domain_Invariance.v` | `0 <= V0 -> decay_seq V0 (S N) <= decay_seq V0 N` |
| `equilibrium_uniqueness` | `QIS_5Domain_Invariance.v` | zero Lyapunov value forces equal electro/thermal/quantum coordinates |
| `task_rom_inverse` / `rom_task_inverse` | `PEMQT_Domain_Folding_Coq.v` | `rom_to_task` and `task_to_rom` are mutually inverse |
| `folding_cell_reduction` | `PEMQT_Domain_Folding_Coq.v` | folded cells `<= 15%` of unfolded, under `140*R <= N` |
| `switch_latency_bound` | `PEMQT_Domain_Folding_Coq.v` | `switch_latency r1 r2 <= 2` |
| `compliant_has_no_silent_acceptance` | `QSL_Failure_Contract.v` | a complying `LayerContract` never both requires and accepts an input |
| `blame_is_self_attributed` | `QSL_Failure_Contract.v` | failures are attributed to the layer that produced them |
| `dot_lowering_correct` | `QSL_Lowering_Refinement.v` | emitted `MUL`+`ADD` sequence equals the dot-product spec modulo `m` |
| `mac_dot_depends_on_incoming_accumulator` | `QSL_Lowering_Refinement.v` | MAC chains are not composable (existential counterexample) |
| `fsm_cycle_12` | `QIS_FSM_v4.v` | `Nat.iter 12 next s = s` for every state |
| `legacy_Q_is_sink` | `QIS_Refinement_v4.v` | the legacy coupling matrix gives `Q` no outgoing edge |
| `decay_reaches_zero` | `QIS_Refinement_v4.v` | `decay M0 (Z.to_nat M0) = 0` |
| `BARRIER_terminates` | `spec/QIS_Formal_text_spec.v` | some `n` drains the barrier |
| `NOP_repeat_advances_pc` | `spec/QIS_Formal_text_spec.v` | `pc (repeat n NOP_semantics rf) = pc rf + Z.of_nat n` |

## Toolchain

| Tool | Needed for | Status in this review |
|---|---|---|
| Rocq/Coq 9.0.1 (`coqc`) | compiling all `.v` proofs | **absent** (`FileNotFoundError`), proofs not recompiled |
| NuSMV (`nusmv`) | model-checking `nusmv/*.smv` | **absent**, LTL properties not checked |
| Python 3.13.5 | `verify.py`, harness, tests | present |
| pytest 8.3.4 | `tests_qis_formal/` | present |
| `make` | `Makefile` shortcuts | absent |

The project's own toolchain of record is Rocq 9.0.1 (Rocq-Platform 2025.08);
`qis_formal/verify_target.py` hard-codes a Windows install path
(`C:\Rocq-Platform~9.0~2025.08\bin\coqc.exe`) and honours a `COQC` environment
variable override. Files use `From Stdlib Require Import …`, so Coq >= 8.17 is
required and Rocq 9 is the tested line.

## Honest verification status

Everything below was run in this review; full transcripts and exit codes are in
[docs/REVIEW.md](docs/REVIEW.md).

| Check | Command | Result |
|---|---|---|
| Repository self-check | `python verify.py` | **PASS**, exit 0 — 38/38 provenance hashes match, 8 Python files compile (`verify.py` excludes itself), README links resolve |
| Executable reference | `python -X utf8 -m qis_formal.reference` | 33/33 properties, exit 0 (without `-X utf8` it dies on a GBK console with `UnicodeEncodeError`, exit 1) |
| Test suite, clean copy | `python -m pytest tests_qis_formal -q` | **90 passed, 1 failed** — `test_cross_validate_qis2_binary` needs the sibling module `qis_debugger`, which is not in this repository |
| Test suite, in this workspace | `python -m pytest tests_qis_formal -q` | collection error, exit 2 — an ancestor directory has a `pytest` config and a dangling `.dsh_tmp` link; environment artifact, not repository content |
| Coq structure | `python -X utf8 -m qis_formal.coq_verify` | 60 theorems / 25 definitions / 2 inductives in `QIS_Formal_Core.v`, 0 errors, `coqc` skipped, exit 0. **Structural only — no compilation** |
| Coq × Python mirror | `python -X utf8 -m qis_formal.coq_cross_verify` | 53/53 Python-encoded properties, exit 0. This checks a Python restatement, not Coq |
| Full-stack aggregator | `python -X utf8 -m qis_formal.full_stack_verify` | **exit 1**, 2/5 components fail: steps 1–2 invoke `qis_llvm_backend/*` scripts that do not exist in this repository |
| Coq proofs | `coqc -q <file>` | **not run — `coqc` is not installed** |
| LTL properties | `nusmv` + `check_ltlspec` on `nusmv/*.smv` | **not run — `nusmv` is not installed** |

What that means, stated plainly:

* `verify.py` proves the export is intact and the Python compiles. It says
  nothing about whether the proofs still check.
* The committed `qis_formal/VERIFIED_TARGET.json` records 12/12 files compiling
  under Rocq 9.0.1 with 417 declarations and 0 admits. That is the *project's*
  claim, carried in the repository; this review could not reproduce it and does
  not restate it as verified.
* No LTL property in `nusmv/` has a machine-checked result attached anywhere in
  this repository.

## Limitations

* **No RTL source in the repository.** Despite the name, there is no Verilog /
  VHDL and no processor model here — only Coq models and NuSMV abstractions.
  Correspondence to RTL is asserted in comments (for example
  `QIS_Qext_Semantics.v` says it matches `qis_rtl/qis_qext.v`; the
  `QIS_Formal_Core.v` header lists the files that agree on `psi_count = 16`).
  Those links are not mechanically checked, and the referenced RTL files are
  not part of this repo.
* **Abstract models, not extracted hardware.** `RegisterFile` uses unbounded
  `Z` with explicit `u32_wrap`; timing, stalls, and area are out of scope.
* **The test suite is not self-contained.** `test_cross_validate_qis2_binary`
  imports `qis_debugger` from the parent monorepo and fails when it is absent.
* **`tests_qis_formal/test_cross_validation.py`** is a script-style driver over
  `.qis2` binaries that also live outside this repository; its `main()` is not a
  pytest test.
* **`full_stack_verify` is a monorepo aggregator.** Two of its five steps call
  `qis_llvm_backend/` scripts; in a standalone checkout those steps always
  fail and the committed `full_stack_report.json` records exactly that
  (`all_passed: false`, 2/5).
* **Report artifacts are not reproducible here.** `verify_target.py` crashes
  before writing anything when `coqc` is missing, and it writes over the
  tracked `VERIFIED_TARGET.json`; `coq_cross_verify.py` and
  `full_stack_verify.py` similarly rewrite tracked reports.
* **Script comments carry version drift.** For example
  `QIS_5Domain_Invariance.v` says it contains 37 declarations (it has 40), and
  `QIS_Extension_Instructions_Coq.v` describes `QIS_Formal_Core.v` as having 53
  core theorems (it has 60). The counts in this README were recomputed from the
  sources.

## Documentation

* [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) — model layers, property
  classes, Coq-to-RTL correspondence, NuSMV layer, test harness.
* [docs/REVIEW.md](docs/REVIEW.md) — every command with its exit code, which
  proofs actually compile, gaps, verdict.
* [docs/LAYOUT.md](docs/LAYOUT.md) — annotated file tree.

## Provenance

Extracted from the WeaveSummer monorepo at commit
`a68ec4a0ce57ee1e455592095faafa563aa9da41`. Every exported file's source path,
source hash and export hash is recorded in [PROVENANCE.json](PROVENANCE.json);
`verify.py` enforces that the working tree still matches. Files whose
`sha256` differs from their `source_sha256` are report artifacts regenerated
after extraction, by design.

## License

MIT, see [LICENSE](LICENSE).
