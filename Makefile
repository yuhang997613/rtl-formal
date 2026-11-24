# rtl-formal -- task shortcuts.
#
# `python verify.py` is the only gate that must stay green: it checks provenance
# hashes, Python compilation and README links. Everything Coq-related needs a
# Rocq/Coq binary and fails loudly when one is missing rather than skipping.
#
#   make verify      provenance + python + links            (no toolchain needed)
#   make test        pytest, without the case that needs qis_debugger
#   make test-all    pytest, unfiltered (one failure is expected off-monorepo)
#   make properties  33 executable reference properties
#   make check       verify + test + properties
#   make coq         compile the 12 declared proof targets (needs coqc)
#   make coq-all     additionally compile QIS_FSM_v4.v and QIS_Refinement_v4.v
#   make full        5-step monorepo aggregator (2 steps fail outside the monorepo)

PY      ?= python
COQC    ?= coqc
PYTEST  ?= $(PY) -m pytest

# Order matters: QIS_Full_ISA_Coq.v requires QIS_Formal_Core.vo,
# QIS_Extension_Instructions_Coq.v requires both, PEMQT requires 5Domain.
PROOFS = \
	QIS_Formal_Core.v \
	QIS_Full_ISA_Coq.v \
	QIS_Extension_Instructions_Coq.v \
	QIS_5Domain_Invariance.v \
	QIS_Hybrid_Coq.v \
	QIS_Energy_Budget.v \
	QIS_Contract_Predicates.v \
	QIS_Qext_Semantics.v \
	PEMQT_Domain_Folding_Coq.v \
	QSL_Failure_Contract.v \
	QSL_Lowering_Refinement.v \
	spec/QIS_Formal_text_spec.v

EXTRA_PROOFS = QIS_FSM_v4.v QIS_Refinement_v4.v

DESELECT = tests_qis_formal/test_qis_formal.py::TestCrossValidation::test_cross_validate_qis2_binary

.PHONY: verify test test-all properties check coq coq-all full clean help

help:
	@sed -n 's/^#   //p' Makefile

verify:
	$(PY) verify.py

test:
	$(PYTEST) tests_qis_formal -q --deselect "$(DESELECT)"

test-all:
	$(PYTEST) tests_qis_formal -q

properties:
	$(PY) -X utf8 -m qis_formal.reference

check: verify test properties

coq:
	@command -v $(COQC) >/dev/null 2>&1 || { \
		echo "coqc not found on PATH (set COQC=/path/to/coqc)"; exit 1; }
	cd qis_formal && for f in $(PROOFS); do \
		echo "== $$f"; $(COQC) -q "$$f" || exit 1; \
	done

coq-all: coq
	@command -v $(COQC) >/dev/null 2>&1 || exit 1
	cd qis_formal && for f in $(EXTRA_PROOFS); do \
		echo "== $$f"; $(COQC) -q "$$f" || exit 1; \
	done

full:
	$(PY) -X utf8 -m qis_formal.full_stack_verify

clean:
	rm -f qis_formal/*.vo qis_formal/*.vos qis_formal/*.vok \
	      qis_formal/*.glob qis_formal/*.aux qis_formal/spec/*.vo \
	      qis_formal/spec/*.glob qis_formal/spec/*.aux
	rm -rf qis_formal/__pycache__ tests_qis_formal/__pycache__ .pytest_cache
