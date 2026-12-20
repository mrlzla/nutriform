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
prepare-mediation:
	$(PYTHON) -B scripts/prepare_feeding_panel.py
	$(PYTHON) -B scripts/prepare_causal_diet.py
	$(PYTHON) -B scripts/prepare_mediation_extra.py
	$(PYTHON) -B scripts/prepare_mediation.py
	$(PYTHON) -B scripts/prepare_mediation_ward.py
	$(PYTHON) -B scripts/prepare_mediation_clamp.py

# Fail closed when the data-dependent checks would otherwise be skipped.
check-mediation: build
	@for file in mediation/panel.tsv mediation-ward/panel.tsv mediation-clamp/windows.tsv; do \
		test -s "data/build/$$file" || { echo "Missing $$file. Run make prepare-mediation first." >&2; exit 1; }; \
	done
	$(PYTHON) -B -m unittest discover -s scripts -p 'test_mediation.py' -v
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
