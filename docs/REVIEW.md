# Review — RTL Formal Verification

Deep review performed on the extracted repository
(`dist/repos-v2/rtl-formal`), Windows, Python 3.13.5, no network, no installs,
no git. Every command below was run in this session; exit codes are the ones
the shell reported.

## 1. What was checked, and what could not be

| Question | Answer |
|---|---|
| Does the export match the audited snapshot? | yes, `python verify.py` PASS |
| Do the Python sources compile and import? | yes, all 8 non-`verify.py` files |
| Do the Python properties hold? | yes, 33/33 |
| Does the pytest suite pass? | 90 passed, 1 failed (missing sibling module) |
| Do the Coq proofs compile? | **not determined** — `coqc` is not installed |
| Do the NuSMV models check? | **not determined** — `nusmv` is not installed |
| Is there RTL here to correspond to? | no Verilog/VHDL in the repository |

The honest headline: **this review re-verified the artifact around the proofs,
not the proofs.** The 455 Coq declarations were inspected (statements, proof
shape, admit scan), but not one was elaborated by a proof checker in this
environment.

## 2. Command ledger

Run from the repository root unless noted. "Observation" quotes the actual
output.

| # | Command | Exit | Observation |
|---|---|---:|---|
| 1 | `python --version` | 0 | `Python 3.13.5` |
| 2 | `python verify.py` | 0 | `ok provenance` / `ok python-compile` / `ok readme-links` / `PASS` |
| 3 | `python qis_formal/verify_target.py` | 1 | `FileNotFoundError: [WinError 2]` — the hard-coded `C:\Rocq-Platform~9.0~2025.08\bin\coqc.exe` does not exist; the script raises before writing `VERIFIED_TARGET.json` |
| 4 | `coqc --version` | 1 | `'coqc' is not recognized as an internal or external command` |
| 5 | `nusmv -version` | 1 | `'nusmv' is not recognized as an internal or external command` |
| 6 | `make verify` | 1 | `'make' is not recognized …` (no `make` on this host) |
| 7 | `python -m pytest tests_qis_formal -q` | 2 | collection error: `FileNotFoundError … WeaveSummer\.dsh_tmp`; the ancestor workspace has a `pyproject.toml` `[tool.pytest.ini_options]` and a dangling `.dsh_tmp` link — environment artifact |
| 8 | `python -m pytest tests_qis_formal -q --basetemp=…` (clean copy in `%TEMP%`) | 1 | `1 failed, 90 passed in 0.35s`; the failure is `TestCrossValidation::test_cross_validate_qis2_binary` → `ModuleNotFoundError: No module named 'qis_debugger'` |
| 9 | `python -c "import qis_formal"` | 0 | version `0.2.0`, 20 exported names |
| 10 | `python qis_formal/reference.py` | 1 | `UnicodeEncodeError: 'gbk' codec can't encode character '\u2713'` — console encoding, not logic |
| 11 | `python -X utf8 qis_formal/reference.py` | 0 | `通过率: 33/33 = 100.0%` |
| 12 | `python -X utf8 -m qis_formal.coq_verify` | 0 | 60 theorems, 25 definitions, 2 inductives in `QIS_Formal_Core.v`, `0 errors, 0 warnings`; `coqc 不在 PATH 中, 跳过真实编译` |
| 13 | `python -X utf8 -m qis_formal.coq_cross_verify` (clean copy) | 0 | `性质验证: 53/53`, `证明 tactic 验证: 59/59`, writes `coq_cross_verify_report.json` |
| 14 | `python -X utf8 -m qis_formal.full_stack_verify` | 1 | `⚠ 验证完成, 2/5 个组件存在失败`; steps 1–2 report `rc=2, 0/0` because `qis_llvm_backend/test_qsl_to_qis2_e2e.py` and `qis_llvm_backend/qis_lto_validate.py` are not in this repository |
| 15 | `python verify.py` (after all runs) | 0 | still `PASS` |
| 16 | `python -c "import yaml; yaml.safe_load(open('.github/workflows/ci.yml'))"` | 0 | workflow parses; 3 jobs, 16 steps, all `run:` blocks extracted and inspected |
| 17 | `bash coq_Compile_proof_targets_in_dependency_order.sh` with a stub `coqc` on `PATH` | 0 | `compiled 12/12 proof targets` — the CI loop and its dependency order are correct; with the real `coqc` absent the same script exits 1 (`FAIL` per file) |
| 18 | `bash coq_Prove_that_no_target_file_admits_its_obligations.sh` | 0 | `no admit/Admitted in proof targets` |
| 19 | `bash coq_Compile_the_two_files_outside_the_declared_target_advisory.sh` (stub `coqc`) | 0 | both files accepted by the loop |
| 20 | `bash -c "sed -n 's/^#   //p' Makefile"` | 0 | all nine `make` targets print their one-line description |

Note on (8): the same suite cannot be run in place in *this* workspace for the
reason in (7). The copy run is the meaningful one, and its single failure is a
repository defect, not an environment one.

### Static counts run against the sources

| Check | Result |
|---|---|
| `.v` files | 24 — 14 substantive + 10 `scratch/` probes |
| `Theorem`/`Lemma`/`Corollary` declarations | 455 (417 in the 12-file target + 8 in `QIS_FSM_v4.v` + 30 in `QIS_Refinement_v4.v`) |
| Proof closers | 454 `Qed` + 3 `Defined` = 457, matching 457 `Proof` keywords (one `Defined` closes a theorem in `QIS_5Domain_Invariance.v`; two close record definitions) |
| `admit` / `Admitted` / `Axiom` / `Parameter` / `Conjecture` in the 14 files | **0** (comments stripped before scanning) |
| `Admitted` anywhere in the tree | 1, in `qis_formal/scratch/test_lemmas3.v:35` (scratch probe) |
| `Hypothesis` in the 14 files | 1, `QSL_Lowering_Refinement.v:20` `Hypothesis Hm : 0 < m`, a `Section` parameter |
| `LTLSPEC` / `INVAR` in `nusmv/` | 14 / 3 |
| `.py` files | 9 |

## 3. Which proofs actually compile

**None, in this review.** `coqc` is absent, so no `.v` file was elaborated.
What exists is the project's own recorded result:

`qis_formal/VERIFIED_TARGET.json` (committed, produced by `verify_target.py`
under `The Rocq Prover, version 9.0.1`) claims:

| File | compiles | declarations | `Qed` (artifact) | admits | axioms |
|---|---|---:|---:|---:|---:|
| `QIS_Formal_Core.v` | true | 60 | 60 | 0 | 0 |
| `QIS_Full_ISA_Coq.v` | true | 112 | 112 | 0 | 0 |
| `QIS_Extension_Instructions_Coq.v` | true | 72 | 26 | 0 | 0 |
| `QIS_5Domain_Invariance.v` | true | 40 | 38 | 0 | 0 |
| `QIS_Hybrid_Coq.v` | true | 22 | 21 | 0 | 0 |
| `QIS_Energy_Budget.v` | true | 6 | 1 | 0 | 0 |
| `QIS_Contract_Predicates.v` | true | 6 | 1 | 0 | 0 |
| `QIS_Qext_Semantics.v` | true | 14 | 0 | 0 | 0 |
| `PEMQT_Domain_Folding_Coq.v` | true | 12 | 12 | 0 | 0 |
| `QSL_Failure_Contract.v` | true | 6 | 5 | 0 | 0 |
| `QSL_Lowering_Refinement.v` | true | 23 | 17 | 0 | 0 |
| `spec/QIS_Formal_text_spec.v` | true | 44 | 18 | 0 | 0 |
| **totals** | **12/12** | **417** | **311** | **0** | **0** |

Two caveats on that table:

* It is a **claim carried in the repository**, not reproduced here. Treat it as
  "last recorded run", with the provenance of that run unknown to this review.
* The `Qed` column is an artifact of the counter, not evidence of missing
  proofs. `verify_target.py` counts `^\s*Qed\.` (line-anchored) while many
  proofs close on the same line, e.g. `QIS_Qext_Semantics.v` writes
  `Proof. reflexivity. Qed.` throughout, which the pattern never matches.
  An unanchored scan finds 454 `Qed` + 3 `Defined` for 455 declarations, i.e.
  every declaration is closed. The artifact's own note about stripping
  comments is correct but does not cover this second counting bug.

Not covered by any artifact: `QIS_FSM_v4.v` (8) and `QIS_Refinement_v4.v` (30).
Neither is in `verify_target.py`'s `TARGET`, so "12/12 verified files" silently
excludes 38 theorems.

## 4. Gaps and defects

Ordered by what would most change a reader's confidence.

1. **No proof was checked in this environment.** `coqc` absent; `verify.py`
   never touches `.v` files (it only hashes them and compiles Python). A broken
   proof would pass the repository self-check today.
2. **`verify_target.py` is not runnable out of the box.** Hard-coded Windows
   Rocq path; without it the script raises `FileNotFoundError` before writing
   anything, and it overwrites the tracked `VERIFIED_TARGET.json` when it does
   run. On a clean Linux/CI checkout it cannot reproduce its own artifact
   without `COQC=$(command -v coqc)`.
3. **`coq_cross_verify.py` overstates what it does.** Its 53 "properties" are
   a Python re-implementation of `QIS_Formal_Core.v` checked numerically; the
   Coq file is only parsed for theorem names and line numbers. Its
   `validate_tactics` builds a list called `invalid` that is never appended to,
   so it returns `("ok")` unconditionally — the "59/59 proof tactic" figure is
   vacuous.
4. **`coq_verify.py` is a parser, not a checker.** It validates that each
   theorem block ends in `Qed` and that names referenced exist. Its optional
   `coqc` path is the only real check, and it was skipped.
5. **`full_stack_verify.py` is a monorepo aggregator.** Steps 1–2 call
   `qis_llvm_backend/*.py`, absent here. The committed
   `full_stack_report.json` honestly records the 2/5 failure, so the artifact
   is consistent — but the "full stack" claim is not a property of this repo.
6. **Test suite is not self-contained.** 90/91 pass in a clean copy; the
   failure is a hard `import qis_debugger` in the test body (the module wraps
   the call in nothing), so it errors instead of skipping. CI must deselect it
   or mark it, otherwise a fresh clone is red.
7. **`tests_qis_formal/test_cross_validation.py` has no pytest tests.** It is a
   script (`main()` returning 0/1) over `.qis2` files that live in the parent
   monorepo, so it is collected-but-empty here and does nothing.
8. **NuSMV models are unverified and orphaned.** 14 LTL properties, 3 `INVAR`s,
   no `nusmv` run recorded anywhere, no Python reference to `*.smv`, and
   several properties are documented as holding "by construction" with
   `invalid_state := FALSE` — weak as verification.
9. **No RTL in the repository.** The only machine-supported RTL link is
   `QIS_FSM_v4.v` being generated from `qis_fsm_5d_pipelined.v` by
   `tools/n8/*`, none of which ship here. Every other correspondence
   ("matches `qis_rtl/qis_qext.v`", "aligned with `qis_pkg.vh`") is a comment.
10. **Documentation drift inside the sources.** `QIS_5Domain_Invariance.v`
    states 37 declarations (40 actual); `QIS_Extension_Instructions_Coq.v`
    describes `QIS_Formal_Core.v` as having 53 theorems (60 actual);
    `QIS_Full_ISA_Coq.v` describes 39 instructions (v3.2) while the header of
    `QIS_Hybrid_Coq.v` refers to the v3.3 45-instruction SSOT. The README
    numbers here were recomputed, not copied.
11. **Console-encoding fragility.** `reference.py`, `coq_verify.py` and
    `coq_cross_verify.py` emit `✓`/`Σ` and crash on a GBK console unless run
    with `-X utf8` or `PYTHONIOENCODING=utf-8`. The defect is in the scripts;
    the workaround is a flag.
12. **Provenance divergence is intentional but undocumented.** Several
    reports have `sha256 != source_sha256` in `PROVENANCE.json` (for example
    `full_stack_report.json`, `VERIFIED_TARGET.json`,
    `coq_cross_verify_report.json`), meaning they were regenerated after
    extraction. `verify.py` accepts them because it compares the working tree
    to `sha256`, not to the source.
13. **Workflow hazard confirmed the hard way.** Running
    `full_stack_verify.py` in place rewrites the tracked
    `qis_formal/full_stack_report.json` **and** (through its step 5)
    `qis_formal/coq_cross_verify_report.json`, and turns `verify.py` red
    (`files modified after export`). During this review both files were restored
    byte-exactly — LF endings, raw sizes 3499 and 13100, SHA-256 equal to the
    `sha256` recorded in `PROVENANCE.json` — and `verify.py` returned to `PASS`;
    every later run of a report-writing script was done in a temporary copy.
    `verify.py` normalises CRLF before hashing, so it stays green even when the
    bytes differ by line endings — do not rely on that to detect this class of
    change. Reviewers should expect the same trap.

## 5. What is genuinely good

* The proof statements are specific and non-trivial: reversibility classes are
  paired with irreversibility *witnesses*; `mac_dot_depends_on_incoming_accumulator`
  is a negative result; `QSL_Failure_Contract` proves a real property
  (no silent acceptance) rather than restating a definition;
  `QIS_Refinement_v4.v` proves the *old* design broken before proving the new
  one correct.
* The proof scripts use `lia`/`reflexivity`/`rewrite` sensibly, are `Qed`-closed
  throughout the target, and carry no `Admitted` escape hatches.
* The provenance/report discipline (hashes, machine-written JSON with counts and
  a comment-stripping note) is better than typical.
* The Python mirror (`reference.py`) is an independent restatement with 33
  properties, 1000-iteration fuzz loops and edge cases, and it agrees with the
  Coq formulas on paper for the instructions it covers.

## 6. CI and Makefile (added by this review)

Before this pass the repository had a single CI step (`python verify.py`) and a
two-line `Makefile`. Both now cover the harness and the toolchain.

`.github/workflows/ci.yml` — three jobs:

| Job | Blocking | What it does |
|---|---|---|
| `verify` | yes | `python verify.py`; pytest minus the `qis_debugger` case; the same suite unfiltered as advisory evidence; `python -X utf8 -m qis_formal.reference`; package import |
| `coq` | **advisory** | `apt-get install coq` (allowed in CI), prints `coqc --version`, compiles the 12 targets in dependency order, then the 2 non-target files, then fails if `admit`/`Admitted` appears at the start of a line in a target |
| `nusmv` | **advisory** | best-effort `apt-get install nusmv`, then `check_ltlspec` on the three models; emits a notice and skips when NuSMV is unavailable |

The two advisory jobs are `continue-on-error: true` on purpose: the project's
toolchain of record is Rocq 9.0.1, while `ubuntu-latest` ships an older Coq, and
NuSMV is not reliably packaged. A red advisory job is a signal, not a merge
blocker; the blocking job needs nothing but Python.

`Makefile` — `verify`, `test`, `test-all`, `properties`, `check`, `coq`,
`coq-all`, `full`, `clean`, plus a self-documenting `help` target. `make coq`
fails with `coqc not found on PATH (set COQC=/path/to/coqc)` rather than
silently skipping, which was the main behavioural gap in the old setup. The
Makefile assumes a POSIX shell (GNU make on Linux/macOS/WSL); `make` is absent
on this host, so it was validated statically (tab indentation, target list,
`help` recipe) and by executing each recipe's underlying command directly.

Honesty note: the workflow was **not executed on GitHub** (no runner, no
network). Its YAML was parsed with PyYAML, every `run:` block was extracted, and
the three shell steps that need `coqc` were dry-run under Git Bash with a stub
`coqc` that prints its arguments and exits 0 — result `compiled 12/12 proof
targets`, and the same script exits 1 when `coqc` is genuinely missing. That
proves the control flow and the file list, not that Coq accepts the proofs.

## 7. Verdict

**Verdict: usable formal-model artifact, unverified proofs, honest-but-partial
harness.**

* As a *model*: credible and unusually specific. The 455 declarations describe
  instruction semantics, control FSMs, coupling/energy invariants, contract
  obligations and lowering refinements, and the text spec is a second
  independent formalisation.
* As a *verification result*: unproven in this review. The repository's own
  artifact claims 12/12 files checking under Rocq 9.0.1; that claim is
  plausible (no admits, closed proofs, consistent dependencies) but was not
  reproduced, and it omits 2 of the 14 files. Anyone relying on it should run
  `coqc` on the twelve files in the documented order.
* As *RTL verification*: the name overpromises. There is no RTL, no extraction,
  no refinement relation, and the LTL models are unchecked abstractions.

Recommended next actions, in order: (1) make the Coq build a first-class target
that fails loudly when `coqc` is missing instead of silently skipping; (2) put
`QIS_FSM_v4.v` and `QIS_Refinement_v4.v` into the target or into a documented
"not covered" list; (3) fix `verify_target.py`'s `Qed` counter and its
hard-coded path; (4) delete or fix the vacuous tactic validator; (5) make the
`qis_debugger` test skip when the module is absent; (6) either model-check the
SMV files in CI or demote them to `examples/`.
