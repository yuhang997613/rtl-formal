# Layout — RTL Formal Verification

49 files, ~0.4 MiB of text: 38 exported files listed in `PROVENANCE.json` plus
11 repository-level files (`README.md`, three files under `docs/`, `verify.py`,
`Makefile`, `LICENSE`, `PROVENANCE.json`, `.gitignore`, `.gitattributes`,
`.github/workflows/ci.yml`). The tree splits into four layers: proof sources
(`qis_formal/`), temporal models (`nusmv/`), Python harness and tests, and the
audit scaffolding.

Line counts are from the current tree.

```
rtl-formal/
├── README.md                       252 lines   what / why / proof inventory / status
├── LICENSE                          MIT
├── Makefile                         79 lines    verify, test, test-all, properties, check,
│                                                 coq, coq-all, full, clean, help
├── verify.py                       116 lines   provenance + py_compile + README links
├── PROVENANCE.json                 38 file hashes (source + export) — do not edit
├── .gitattributes / .gitignore      byte-exact checkout, Python caches ignored
├── .github/workflows/ci.yml        151 lines   3 jobs: verify (blocking), coq + nusmv (advisory)
├── docs/
│   ├── ARCHITECTURE.md             336 lines   layers, property classes, RTL correspondence
│   ├── REVIEW.md                   250 lines   command ledger, gaps, verdict
│   └── LAYOUT.md                   105 lines   this file
├── nusmv/                           3 models, 14 LTL properties, 3 INVARs
│   ├── fsm_5d_model.smv             150 lines   12-state FSM_5D, 6 LTLSPEC
│   ├── bennett_clock_model.smv       84 lines   4-phase reversible clock, 4 LTLSPEC + 1 INVAR
│   └── pcu_pipeline_model.smv       139 lines   4 PCUs × 7 stages, 4 LTLSPEC + 2 INVAR
├── qis_formal/                      Coq sources + Python harness
│   ├── __init__.py                   74 lines   package exports (20 names, __version__ 0.2.0)
│   ├── reference.py                1051 lines   18 instruction semantics, 33 properties, main()
│   ├── coq_verify.py                492 lines   structural parser for one .v file (+ optional coqc)
│   ├── coq_cross_verify.py          882 lines   53 Python-encoded properties over a Coq restatement
│   ├── full_stack_verify.py         312 lines   5-step aggregator (2 steps need the monorepo)
│   ├── verify_target.py              62 lines   per-file coqc + admit/Axiom counters
│   ├── QIS_Formal_Core.v            901 lines   60 decls  base types + 16 instructions
│   ├── QIS_Full_ISA_Coq.v          1562 lines  112 decls  +26 instructions, SEC family
│   ├── QIS_Extension_Instructions_Coq.v 784   72 decls  4 instructions + reversibility classes
│   ├── QIS_Hybrid_Coq.v             407 lines   22 decls  6 HYBRID lane-packed instructions
│   ├── QIS_5Domain_Invariance.v     899 lines   40 decls  5-domain state, FSM_5D, Lyapunov
│   ├── PEMQT_Domain_Folding_Coq.v   281 lines   12 decls  7-PCU → 1-PCU + 7 ROM folding
│   ├── QIS_FSM_v4.v                 130 lines    8 decls  generated 12-state FSM
│   ├── QIS_Refinement_v4.v          392 lines   30 decls  coupling matrix v4 + decay
│   ├── QIS_Energy_Budget.v           40 lines    6 decls  FSM_12 energy trace
│   ├── QIS_Contract_Predicates.v     50 lines    6 decls  interface charge / abstention
│   ├── QIS_Qext_Semantics.v          69 lines   14 decls  QENERGY/QRN/QLOAD/QRD/FFT twiddles
│   ├── QSL_Failure_Contract.v       143 lines    6 decls  layered failure contract
│   ├── QSL_Lowering_Refinement.v    231 lines   23 decls  emitted sequence == spec
│   ├── spec/
│   │   └── QIS_Formal_text_spec.v   537 lines   44 decls  instruction spec text + proofs
│   ├── scratch/                    10 throwaway probes, not part of any target
│   │   ├── test_lemmas.v            21 lines
│   │   ├── test_lemmas2.v            3 lines
│   │   ├── test_lemmas3.v           38 lines   contains the tree's only `Admitted.`
│   │   ├── _test_br.v               21 lines
│   │   ├── _test_div_api.v          28 lines
│   │   ├── _test_land.v              7 lines
│   │   ├── _test_watt.v             26 lines
│   │   ├── _test.v                   4 lines
│   │   ├── _search_land.v            3 lines
│   │   └── _search_lemmas.v          4 lines
│   ├── VERIFIED_TARGET.json         12-file compile claim (Rocq 9.0.1) — artifact, not proof
│   ├── coq_cross_verify_report.json 53-property Python mirror result — artifact
│   └── full_stack_report.json       5-step aggregate, `all_passed: false` — artifact
└── tests_qis_formal/
    ├── test_qis_formal.py           432 lines   91 pytest cases (types, semantics, fuzz, edge)
    └── test_cross_validation.py     160 lines   script driver vs `qis_debugger` (absent here)
```

## Where to start

| Goal | Read |
|---|---|
| Understand the model in ten minutes | `qis_formal/QIS_Formal_Core.v` header + `RegisterFile` record (lines 1–100) |
| See what is actually proved | the proof inventory in `README.md`, then `docs/REVIEW.md` §3 |
| Re-run the artifact check | `python verify.py` |
| Understand the reasoning behind the numbers | `docs/ARCHITECTURE.md` §8 (property classes) |
| Check the proofs | compile the twelve files in the order listed in `README.md` (needs `coqc`) |

## Conventions visible in the tree

* **One concept per file, Chinese doc comments, English identifiers.** Headers
  are long block comments that state the goal, the dependency, the compile
  command, and the declaration count. Treat those counts as unverified (two of
  them are stale — see `docs/REVIEW.md` §4.10).
* **`*_semantics` functions are pure state transitions.** Every instruction is
  a `RegisterFile -> RegisterFile` (or `-> Z`) function; properties are then
  plain equations about those functions.
* **Report JSONs are generated, not authored.** `VERIFIED_TARGET.json`,
  `coq_cross_verify_report.json` and `full_stack_report.json` are written by
  their scripts and will be overwritten on a run. They are tracked so the last
  recorded result is visible in the diff.
* **`raw` byte discipline.** `.gitattributes` sets `* -text` so checkouts keep
  bytes; `verify.py` normalises CRLF before hashing so Windows checkouts still
  match.
* **`scratch/` is not code.** Ten small probes used while developing the core
  lemmas (one still has `Admitted.`). Nothing imports them; nothing counts them.
  They are kept because the export is byte-frozen.

## Not in this repository

Named by comments, absent from the tree: `qis_rtl/qis_qext.v`, `qis_qext2.v`,
`qis_pipeline.v`, `qis_pcu_v2.v`, `qis_fsm_5d_pipelined.v`, `cru_chip.v`,
`fan.v`, `qis_pkg.vh`, `qslc/src/sim.rs`, `tools/n8/*`, `runs/fsm/fsm.json`,
`qis_llvm_backend/*`, `qis_debugger.py`, and every `.qis2` binary the
cross-validation scripts expect. Those absences are why `full_stack_verify.py`
exits 1 and why one pytest case fails.
