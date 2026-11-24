# Architecture — RTL Formal Verification

This document maps what the repository models, how the models depend on each
other, which classes of property are proved, how the Coq and RTL worlds are
supposed to correspond, and how the test harness drives everything.

Scope reminder: the repository contains no Verilog/VHDL. "RTL" in the name is
the *subject* of the models — the QIS pipeline and control FSMs — not their
implementation. The implementation lives in the larger WeaveSummer tree and is
referenced from comments only.

## 1. Layer map

```
                       ┌──────────────────────────────┐
  specification        │ spec/QIS_Formal_text_spec.v  │  44 decls
  (human + machine)    │ instruction spec text,       │
                       │ functional register file     │
                       └──────────────┬───────────────┘
                                      │ (independent: own Wave/RegisterFile)
  ┌───────────────────────────────────┴───────────────────────────────────┐
  │                        ISA semantics                                 │
  │                                                                       │
  │  QIS_Formal_Core.v            60 decls   base types, 16 instrs        │
  │        │                                                               │
  │        ├──► QIS_Full_ISA_Coq.v        112 decls  +26 instrs, SEC fam   │
  │        │          │                                                    │
  │        │          └──► QIS_Extension_Instructions_Coq.v  72 decls      │
  │        │                4 new instrs + reversibility classes          │
  │        └──► QIS_Hybrid_Coq.v          22 decls  6 HYBRID instrs        │
  │                                                                       │
  │  QIS_Qext_Semantics.v         14 decls  nat-lane QOP field semantics   │
  └───────────────────────────────────┬───────────────────────────────────┘
                                      │
  ┌───────────────────────────────────┴───────────────────────────────────┐
  │                     system / control models                          │
  │                                                                       │
  │  QIS_5Domain_Invariance.v     40 decls  5-domain state, FSM_5D,       │
  │        │                                Lyapunov descent, energy       │
  │        └──► PEMQT_Domain_Folding_Coq.v  12 decls  7→1 PCU folding      │
  │                                                                       │
  │  QIS_FSM_v4.v                  8 decls  12-state FSM (generated)      │
  │  QIS_Energy_Budget.v           6 decls  12-step energy budget          │
  │  QIS_Contract_Predicates.v     6 decls  interface charge / abstention  │
  └───────────────────────────────────┬───────────────────────────────────┘
                                      │
  ┌───────────────────────────────────┴───────────────────────────────────┐
  │              contracts and refinement (compiler side)                │
  │                                                                       │
  │  QSL_Failure_Contract.v        6 decls  layered failure contract       │
  │  QSL_Lowering_Refinement.v    23 decls  emitted sequence == spec       │
  │  QIS_Refinement_v4.v          30 decls  coupling matrix v4, decay      │
  └───────────────────────────────────┬───────────────────────────────────┘
                                      │
  ┌───────────────────────────────────┴───────────────────────────────────┐
  │                    temporal abstractions (NuSMV)                      │
  │  nusmv/fsm_5d_model.smv         6 LTLSPEC                             │
  │  nusmv/bennett_clock_model.smv  4 LTLSPEC + 1 INVAR                   │
  │  nusmv/pcu_pipeline_model.smv   4 LTLSPEC + 2 INVAR                   │
  └───────────────────────────────────┬───────────────────────────────────┘
                                      │
  ┌───────────────────────────────────┴───────────────────────────────────┐
  │                    executable mirror and harness                     │
  │  qis_formal/reference.py       33 properties, 18 instruction semantics │
  │  qis_formal/coq_cross_verify.py 53 python-encoded properties           │
  │  qis_formal/coq_verify.py       structural parser (+ optional coqc)    │
  │  qis_formal/full_stack_verify.py aggregator (monorepo-wide)            │
  │  verify.py                      hash / compile / link self-check       │
  │  tests_qis_formal/              pytest suite                           │
  └───────────────────────────────────────────────────────────────────────┘
```

Arrows are `Require Import` dependencies, all resolved by `.vo` files in the
same directory. Files without arrows are self-contained. Because of the
arrows, compilation is **order-sensitive**: core → full ISA → extension,
and 5-domain → PEMQT folding.

## 2. Core semantics (`QIS_Formal_Core.v`, 60 declarations)

Everything else reuses its types:

* `MASK32 := 2 ^ 32`, `u32_wrap x := Z.land x (MASK32 - 1)`;
* `Record Wave { real_part; imag_part : Z }`;
* `Record RegisterFile` with ten fields — `gpr`, `psi_re`, `psi_im` as
  `list Z`, plus `pc`, `acc`, `barrier_cnt`, `entropy_s/t/m`, `status`. The
  header documents the 16-PSI SSOT decision and lists the RTL/Python files that
  agree on it;
* `gpr_get_aux` / `gpr_set_aux` as total, out-of-bounds-safe fixpoints, with
  `update_gpr` / `update_pc` record updaters;
* one `*_semantics` function per instruction, each a pure `RegisterFile ->
  RegisterFile` (or `-> Z` for predicates), i.e. a single-instruction
  operational step with no time or stalls.

Proved here: register-file algebra (`gpr_set_get_eq`, `gpr_set_length`,
`gpr_set_get_neq`), wrap arithmetic (`u32_wrap_idempotent/nonneg/lt_mask`),
Gray-code facts, XOR facts, and for each instruction the triple
*advances PC*, *writes only `rd`*, *preserves PSI*. Control-flow instructions
get their own PC lemmas (`BEQ_taken`, `BEQ_not_taken`, `JMP_sets_pc`).

## 3. Full ISA (`QIS_Full_ISA_Coq.v`, 112 declarations)

Adds 26 instruction semantics (QQ, QFT, WCONV, WATT, MUL, LD, ST, BNE, JAL,
WPOOL, MSP, MRT, MMA, TTC/TTM/TTQ taps, POP_POE/PTR/PQC decoders, MAX, the
six SEC instructions) and repeats the triple per instruction, plus range
lemmas (`LD_addr_bounded`, `MMA_bounded`, `POP_*_bounded`) and aggregate
theorems such as `all_instructions_advance_pc` and
`all_instructions_preserve_psi`, which conjoin every instruction of the v3.2
snapshot.

The security family is modelled as *specification* predicates, not
cryptography: `SEC_HMAC_sets_rd` multiplies by a constant,
`SEC_INTENT_blocks_on_any_gap` is a bitmask test, `PQC_KEM` reduces modulo
`KYBER_Q = 3329`, `PQC_SIGN` compares against `DILITHIUM_TAU * DILITHIUM_Q`,
`QKD_DETECT` returns `10` or `285` against `BB84_QBER_THRESHOLD = 11`.

## 4. Extension family and reversibility (`QIS_Extension_Instructions_Coq.v`, 72)

Two things live here:

1. Four late instructions — `WNORM_semantics`, `EMQ_RABI_semantics`,
   `EMQ_CPMG_semantics`, `PASS_semantics` — with the same progress /
   write-set / PSI-preservation triple, plus value-level witnesses such as
   `EMQ_CPMG_involutive_value` and `WNORM_irreversible_value_witness`.
2. The **reversibility classification**: `Inductive rev_class := RC_R | RC_S |
   RC_I` (reversible bijection, side-effecting, information-theoretically
   irreversible), a `rev_<INSTR>` constant per instruction, one theorem per
   instruction (`QWT_reversibility`, `MAC_reversibility`, …), aggregate
   theorems `all_39_instructions_classified` and
   `all_39_instructions_preserve_psi`, and irreversibility witnesses that
   exhibit two distinct inputs with the same output (`MAX_irreversible_value_witness`,
   `POP_POE_irreversible_value_witness`, `QKD_DETECT_irreversible_value_witness`).

## 5. Hybrid family (`QIS_Hybrid_Coq.v`, 22)

Six v3.3 HYBRID instructions (`HYB_HADD`, `HYB_HMUL`, `HYB_HMAC`,
`HYB_HPACK`, `HYB_HUNPACK`, `HYB_H2LOG`) over a *superdigit* encoding:
`MASK30`, `sd_lane x k := Z.land (Z.shiftr x (6 * k)) 63`, five 6-bit lanes in
a 30-bit domain. The proofs are again progress / write-set / PSI preservation,
plus `hyb_all_advances_pc`, `hyb_all_preserves_psi`, `h2log_sem_zero`, and an
all-`RC_I` classification lemma. The header states the models mirror
`qslc/src/sim.rs` and the `qis_rtl/qis_pipeline.v` hybrid block.

## 6. System and control models

**`QIS_5Domain_Invariance.v` (40).** The 5-domain state
(`DomainState` with photo/electro/magnet/quantum/thermal coordinates), a
validity predicate with per-domain bounds, the 12-state `FSM5D`
(`S_IDLE … S_CHECKPOINT`, `fsm_step`), a 10-edge coupling matrix
(`coupling_nonzero`, no self-loops), an energy budget record with
`energy_conserved`, a Lyapunov function `lyapunov s e_target` and `V_5d`, a
decay sequence `decay_seq M N`, and a coupling-mode ordering
(`COUPLING_COARSE/FINE/FASTFEEDBACK`). Proved: 10-edge structure, 5-domain
energy conservation, non-negativity, one-step and N-step descent
(`lyapunov_decreasing`, `lyapunov_strict_decreasing_one_step`), finite
convergence, equilibrium uniqueness, stability radius, and budget checks that
preserve the energy invariant.

**`PEMQT_Domain_Folding_Coq.v` (12).** Seven task-specific PCUs fold into one
PCU plus seven ROM configuration tables: `TaskPCU` ↔ `ROMConfig` bijection
(`task_rom_inverse`, `rom_task_inverse`, `task_to_rom_injective`), coverage of
all seven ROMs, a cell-count inequality (`folding_cell_reduction`, ≤ 15 % of
the unfolded count under `140 * R <= N`), and a 2-cycle switch-latency bound
(`switch_same_config = 0`, `switch_diff_config = 2`, `switch_latency_bound`),
plus a semantic-equivalence statement relating an unfolded state and a folded
state through `fps_active_rom` / `get_task_state`.

**`QIS_FSM_v4.v` (8).** A 12-state FSM generated from RTL: the header names
`runs/fsm/fsm.json` and `tools/n8/fsm_extract.py` reading
`qis_fsm_5d_pipelined.v`, regenerated by `tools/n8/gen_fsm_coq.py` (none of
which ship here). Proved: 12 distinct states, no self-loops, 12-cycle closure,
orbit length, orbit deduplication, orbit coverage, the 4/8 stage split, and the
P→E→M→Q→Th coupling order.

**`QIS_Energy_Budget.v` (6).** A 12-step energy trace as a list of
`(consumed, budget)` pairs, with `step_ok` soundness, monotonicity of consumed
vs budgeted totals, the concrete `fsm12_within_budget` (17 ≤ 22), and
`overspend_rejected`.

**`QIS_Contract_Predicates.v` (6).** Interface-level emission predicates:
per-target charge with `Lossless`/`Approx`/`Irrev` policies, an abstention
gate (`gate_open`) with two theorems stating that a closed gate emits nothing
and charges nothing, and `eligible_le`.

## 7. Contracts and refinement

**`QSL_Failure_Contract.v` (6).** A layer contract is a record of six layers,
an input type, an output type, a diagnosis type, and four obligations
(`fails_when_required`, `succeeds_when_allowed`, `position_obligation`,
`owns_its_failures`). The central theorem
`compliant_has_no_silent_acceptance` proves that no complying contract both
requires an input to fail and accepts it; `blame_is_self_attributed`,
`obligations_are_layer_local`, `source_failures_carry_positions`, and
`vacuous_layer_has_no_obligations` cover the rest. This is the only place where
the model talks about *compiler* correctness rather than instruction
semantics.

**`QSL_Lowering_Refinement.v` (23).** Inside `Section Wrapping` with
`Variable m : Z` and `Hypothesis Hm : 0 < m` (discharged by section
generalisation, so every theorem is conditioned on `0 < m`), it proves
wraparound absorption laws and then that the emitted instruction sequences
equal their mathematical specifications: `dot_lowering_correct` (dot product),
`lerp_lowering_correct`, `cross_lowering_correct`, `materialisation_is_identity`,
`zero_seed_is_zero`, a 32-bit instantiation (`dot_lowering_correct_32`), and a
negative result — `mac_dot_depends_on_incoming_accumulator` — showing MAC
chains are not composable.

**`QIS_Refinement_v4.v` (30).** The v4 coupling matrix: it keeps the legacy
10-edge matrix as `K_legacy`, *proves its structural defect*
(`legacy_Q_is_sink`, `legacy_ring_broken`, `legacy_not_strong`), then proves
the new `K` has the P→E→M→Q→Th ring, 10 edges, no self-loops, no sinks, and
strong connectivity (`K_strongly_connected`). A per-domain state with
`valid`, `V`, `step`, `stepn` yields a closed-form geometric decay
(`decay_geom`, `decay_reaches_zero`, `V_finite`) and a mode-dominance result
(`fast_dominates_fine`, `mode_pointwise_domination`), with
`updates_match_rtl` pinning the per-mode update counts 4/2/1.

**`spec/QIS_Formal_text_spec.v` (44).** A second, independent formalisation —
functional `gpr : Z -> Z` and `psi : Z -> Wave` with `zset`/`wset` — that acts
both as the human-readable instruction spec and as its own proof
(`QWT_bounded`, `WNORM_magnitude`, `BARRIER_terminates`,
`MAC_accumulates`, `semantics_are_deterministic`, …). It is deliberately not
built on `QIS_Formal_Core.v`; the two are compared by inspection and by the
Python mirror, not by a refinement theorem.

## 8. Property classes

| Class | Shape | Representative theorem | Where |
|---|---|---|---|
| Progress | `pc (step rf) = pc rf + 1` | `QWT_advances_pc`, `all_instructions_advance_pc` | Core, Full ISA, Extension, Hybrid, spec |
| Write isolation | `rd <> j -> gpr (step rf) j = gpr rf j` | `gpr_set_get_neq`, `PASS_preserves_other`, `register_file_integrity` | Core, Extension, spec |
| Preservation | `psi_re (step rf) = psi_re rf`, `acc`/`gpr` analogues | `QWT_preserves_psi_re`, `MAC_only_touches_acc` | Core, Full ISA, Hybrid, spec |
| Boundedness | range of a result | `u32_wrap_lt_mask`, `LD_addr_bounded`, `POP_PTR_bounded` | Core, Full ISA, spec |
| Reversibility | classification + witness | `all_39_instructions_classified`, `WNORM_irreversible_value_witness` | Extension, Hybrid, spec |
| Control flow | taken/untaken PC | `BEQ_taken`, `BEQ_not_taken`, `JAL_sets_rd` | Core, Full ISA |
| FSM structure | cycle length, orbit, no self-loop | `fsm_cycle_12`, `fsm_no_self`, `fsm_split_4_8` | FSM_v4, 5Domain |
| Invariant / energy | conservation, non-negativity | `energy_conservation_5d`, `budget_check_preserves_energy_conservation_5d` | 5Domain |
| Convergence | Lyapunov descent, closed form | `lyapunov_decreasing`, `convergence_finite`, `decay_geom`, `decay_reaches_zero` | 5Domain, Refinement_v4 |
| Refinement | emitted sequence = spec modulo `m` | `dot_lowering_correct`, `lerp_lowering_correct`, `cross_lowering_correct` | Lowering |
| Contract | no silent acceptance, blame locality | `compliant_has_no_silent_acceptance`, `blame_is_self_attributed` | Failure_Contract |
| Specification mirror | evaluation-level equalities (`reflexivity`) | `qenergy_two_lanes`, `qrn_halve`, `qrd_keep_single` | Qext_Semantics |
| Hardware folding | bijection, cell reduction, latency | `task_rom_inverse`, `folding_cell_reduction`, `switch_latency_bound` | PEMQT |

## 9. Coq ↔ RTL correspondence

Three mechanisms are used, in decreasing strength:

1. **Generated model.** `QIS_FSM_v4.v` is machine-generated from an RTL
   extraction (`qis_fsm_5d_pipelined.v` → `runs/fsm/fsm.json` →
   `tools/n8/gen_fsm_coq.py`). This is the strongest link — but the generator,
   the JSON, and the RTL are all outside this repository, so the link cannot be
   audited here.
2. **Transcribed constants and formulas.** Instruction semantics are
   hand-transcribed from the RTL / compiler single source of truth: the
   `QIS_Formal_Core.v` header lists `pcu_definition.py`, `qis_pcu_v2.v`,
   `cru_chip.v`, `chip_sim.py`, `fan.v` as agreeing on `psi_count = 16`;
   `QIS_Qext_Semantics.v` says it matches `qis_rtl/qis_qext.v` and
   `qis_qext2.v`; `QIS_Hybrid_Coq.v` cites `qslc/src/sim.rs` and
   `qis_rtl/qis_pipeline.v`; `QIS_Refinement_v4.v` pins `updates` to the RTL
   counts 4/2/1. These are comments, not proofs.
3. **Shared temporal abstraction.** The three NuSMV models restate the control
   FSMs (12-state FSM_5D, 4-phase Bennett clock, 5-stage/4-PCU pipeline) in
   LTL, presumably to be checked against the same RTL by simulation elsewhere.

What is **not** present: any Verilog/VHDL source, any extraction of RTL into
Coq, any refinement relation `RTL ⊑ Coq model`, any co-simulation harness, or
any link between a `.smv` file and a `.v` file. A reader should treat
"RTL formal verification" as "formal models *of* the RTL-level behaviour", with
correspondence argued by construction and review, not by a machine-checked
refinement.

## 10. Temporal layer (NuSMV)

| Model | State space | Properties | Assumptions |
|---|---|---|---|
| `fsm_5d_model.smv` | 12 states + 3 modes | 6 LTL: `G F IDLE`, mode rotation, cycle completeness, `feedback_active -> X state_updated`, `domain_switch -> F config_loaded`, `G !invalid_state` | total deterministic transition function; `invalid_state := FALSE` by construction |
| `bennett_clock_model.smv` | 4 phases | 4 LTL: `FORWARD→F COMPUTING→F REVERSE→F CLEANUP`, barrier safety `G(checkpoint_request -> X !reverse_in_progress)` | `INVAR checkpoint_request -> phase != COMPUTING` |
| `pcu_pipeline_model.smv` | 4 × 7-stage units | 4 LTL: `G(fetch -> X decode)`, `G(decode -> X regread)`, `G(barrier -> F all_synced)`, `G(halt -> F all_halted)` | `INVAR !(syncing & halting)`, `INVAR !(barrier & halt)`; `reset` and `stall` held deasserted |

The headers are explicit that several properties hold "by construction"
because the transition relations are total and deterministic, and that
`invalid_state` is hard-wired to `FALSE`. That makes the models useful as
executable specifications and weak as verification: an invariant that cannot
be violated by the model is not evidence about the RTL. None of these files is
referenced by any Python module, and no model-checking log is stored in the
repository.

## 11. Executable mirror and harness

```
verify.py ──► PROVENANCE.json hashes ──► py_compile ──► README links
     │
     └─ (no relation to proofs)

qis_formal/reference.py ──► 18 instruction semantics + 33 properties
     │                        (independent Python restatement)
     ├──► tests_qis_formal/test_qis_formal.py        (90 pytest cases)
     └──► tests_qis_formal/test_cross_validation.py  (needs qis_debugger, outside repo)

qis_formal/coq_cross_verify.py ──► parses QIS_Formal_Core.v, reimplements its
     │                             definitions in Python, runs 53 property
     │                             checks, and textually scans proof bodies
     └──► writes qis_formal/coq_cross_verify_report.json

qis_formal/coq_verify.py ──► structural parse of one .v file (Require /
     │                        Definition / Inductive / Theorem, proof closed
     │                        by Qed?) and optionally shells out to coqc
     └──► no file written; exit 0 when the structure looks consistent

qis_formal/full_stack_verify.py ──► runs 5 steps, 2 of which call
     │                               qis_llvm_backend/*.py (absent here)
     └──► writes qis_formal/full_stack_report.json, exit 1 when any step fails

qis_formal/verify_target.py ──► per-file coqc + declaration/admit/Axiom counts
     └──► writes qis_formal/VERIFIED_TARGET.json (crashes without coqc)
```

Two consequences worth stating:

* No component of the harness invokes `coqc` unless a Coq binary exists, and
  only `coq_cross_verify.py` and `coq_verify.py` derive anything from the Coq
  text — both by regex, not by elaboration. The harness proves *consistency of
  the Python restatement* and *structural plausibility of the Coq sources*.
* `coq_cross_verify.validate_tactics` never appends to its `invalid` list, so
  it returns `("ok")` for every proof; its "59/59 tactics" number is vacuous.
  See [REVIEW.md](REVIEW.md).

## 12. Trust boundary

A green `python verify.py` means: the export is byte-identical to the audited
snapshot, the Python files compile, and README links resolve. Nothing more.

A green `coqc` over the fourteen files would mean: every stated theorem is
proved from Coq's logic plus the listed `Require Import` libraries, with the
one section hypothesis in `QSL_Lowering_Refinement.v` discharged as a premise.
It would still say nothing about the RTL, the SMV models, or whether the
theorems state the property an engineer cares about.
