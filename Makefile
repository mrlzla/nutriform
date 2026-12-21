PYTHON ?= python3
export OPENBLAS_NUM_THREADS := 1
export OMP_NUM_THREADS := 1

.PHONY: build test test-lean test-python prepare-mediation check-mediation

build:
	lake build

test: test-lean test-python

test-lean: build
	lake test

test-python: build
	$(PYTHON) -B -m unittest discover -s scripts -v

# Downloads are opt-in. The first three steps populate the feeding archive,
# Framingham cache and Edinburgh measurements used by the panel builder.
prepare-mediation: prepare-feeding prepare-diets
	$(PYTHON) -B scripts/prepare_mediation_extra.py
	$(PYTHON) -B scripts/prepare_mediation.py
	$(PYTHON) -B scripts/prepare_causal_crossover.py
	$(PYTHON) -B scripts/prepare_paper_checks.py
	$(PYTHON) -B scripts/prepare_mediation_ward.py
	$(PYTHON) -B scripts/prepare_mediation_clamp.py

# Fail closed when the data-dependent checks would otherwise be skipped.
check-mediation: build
	@for file in mediation/panel.tsv mediation-ward/panel.tsv mediation-clamp/windows.tsv; do \
		test -s "data/build/$$file" || { echo "Missing $$file. Run make prepare-mediation first." >&2; exit 1; }; \
	done
	$(PYTHON) -B -m unittest discover -s scripts -p 'test_mediation*.py' -v
	$(PYTHON) -B -m unittest discover -s scripts -p 'test_regression.py' -v
	$(PYTHON) -B scripts/mediation_report.py
	cmp docs/mediation.html data/build/mediation.html

.PHONY: prepare-glucose check-glucose

# Downloads use the shared sensor source cache. The second and third
# preparers verify that their prefixes still match the earlier timelines.
prepare-glucose:
	$(PYTHON) -B scripts/prepare_meal_history.py
	$(PYTHON) -B scripts/prepare_personal_glucose.py
	$(PYTHON) -B scripts/prepare_meal_context.py

check-glucose: build
	@for file in history personal context; do \
		test -s "data/build/sensor-panel/$$file.tsv" || { echo "Missing $$file.tsv. Run make prepare-glucose first." >&2; exit 1; }; \
	done
	PYTHONPATH=scripts $(PYTHON) -B -m unittest -v test_personal test_meal_context test_glucose_regression \
		test_hierarchy.NumericalChecks.test_inner_search_is_source_only \
		test_hierarchy.NumericalChecks.test_personal_ridge_solutions \
		test_hierarchy.ReplayTests.test_forecast test_hierarchy.ReplayTests.test_cgm

.PHONY: check-nonlinear

# Require the complete transfer panels before running the live certificate tests.
check-nonlinear: build
	@for file in incident-diabetes/diabetes.tsv nhanes/vascular.tsv artery/events.tsv \
		artery/CAC_pro.tsv artery/PLA_pro.tsv clamp-ir/suppression.tsv clamp-ir/disposal.tsv \
		challenge-dynamics/curves.tsv intervention-ir/meals.tsv feeding/personal_mass.tsv; do \
		test -s "data/build/$$file" || { echo "Missing $$file. See docs/NONLINEAR.md." >&2; exit 1; }; \
	done
	PYTHONPATH=scripts $(PYTHON) -B -m unittest -v test_logistic \
		test_physiology.Physiology.test_egp_exclusions \
		test_physiology.Physiology.test_day_fit_night_score
	$(MAKE) replay-nonlinear

replay-nonlinear: build
	@set -e; nf=.lake/build/bin/nutriform; \
		out=$$(mktemp -d data/build/replay.XXXXXXXX); trap 'rm -rf "$$out"' EXIT; \
		for task in tracer disposal adipose; do \
			"$$nf" ir physiology "$$task" > "$$out/$$task.csv"; \
		done; \
		cmp "$$out/tracer.csv" docs/tracer-suppression.csv; \
		cmp "$$out/disposal.csv" docs/tracer-disposal.csv; \
		cmp "$$out/adipose.csv" docs/adipose-long.csv; \
		"$$nf" personal mass > "$$out/mass.csv"; \
		cmp "$$out/mass.csv" docs/personal-mass.csv; \
		NUTRIFORM_REPORT_DIR="$$out" "$$nf" ir physiology export-peptide; \
		for file in dynamics-fits dynamics-scores dynamics-time-holdout; do \
			cmp "$$out/challenge-$$file.csv" "docs/challenge-$$file.csv"; \
		done

.PHONY: prepare-vascular check-vascular

prepare-vascular:
	$(PYTHON) -B scripts/prepare_vascular_cohorts.py

check-vascular: build
	@test -s data/build/nhanes/vascular.tsv || { echo "Run make prepare-vascular first." >&2; exit 1; }
	$(PYTHON) -B -m unittest discover -s scripts -p 'test_vascular_*.py' -v

# Full local verification. Unlike source-only CI, any skipped test is a failure.
.PHONY: check-data replay-nonlinear
check-data: test-lean
	$(PYTHON) -B scripts/check_prepared.py
	$(PYTHON) -B scripts/mediation_report.py
	cmp docs/mediation.html data/build/mediation.html
	$(MAKE) replay-nonlinear

# Shared release dependencies. The source archives are only fetched by
# preparation targets. Serial execution avoids overlapping cache writes.
.NOTPARALLEL:
.PHONY: prepare-feeding prepare-diets prepare-trials prepare-tracers prepare-pancreas \
        prepare-intervention prepare-artery prepare-diabetes prepare-nonlinear
prepare-feeding:
	$(PYTHON) -B scripts/prepare_feeding_panel.py
	$(PYTHON) -B scripts/physiology_audit.py --prepare > data/build/physiology-audit.csv

prepare-diets:
	$(PYTHON) -B scripts/prepare_causal_diet.py

prepare-trials: prepare-feeding prepare-diets
	$(PYTHON) -B scripts/prepare_causal_panel.py

prepare-tracers:
	$(PYTHON) -B scripts/prepare_tracer_ir.py

prepare-pancreas: prepare-feeding prepare-tracers
	$(PYTHON) -B scripts/prepare_pancreas.py

prepare-intervention: prepare-feeding prepare-tracers
	$(PYTHON) -B scripts/prepare_intervention_ir.py

prepare-artery:
	$(PYTHON) -B scripts/prepare_artery.py

NLSY79 ?= data/build/incident-diabetes/source/nlsy79.zip
prepare-diabetes:
	$(PYTHON) -B scripts/prepare_incident_diabetes.py --nlsy "$(NLSY79)"

prepare-nonlinear: prepare-diabetes prepare-vascular prepare-artery prepare-intervention
	$(PYTHON) -B scripts/prepare_challenge_dynamics.py
	$(PYTHON) -B scripts/prepare_personal_mass.py

.PHONY: reconcile-sources
reconcile-sources:
	$(PYTHON) -B scripts/reconcile_sources.py

.PHONY: prepare-omega-joint
prepare-omega-joint:
	$(PYTHON) -B scripts/prepare_omega_joint.py
