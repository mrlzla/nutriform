# NutriForm evidence and reproduction guide

[Omega-6, EPA and cardiovascular events](OMEGA_CVD.md) · [Download the coronary evidence explorer](https://raw.githubusercontent.com/mrlzla/nutriform/main/docs/omega-heart.html)

[Six mechanism tests](MECHANISM_TESTS.md) · [Omega interactions](OMEGA_RESPONSE.md) · [Sodium and potassium](SALT_RESPONSE.md)

[Expanded 56-cohort analysis](EXPANDED.md) · [Download the interactive explorer](https://raw.githubusercontent.com/mrlzla/nutriform/main/docs/expanded.html) · [Source checks](SOURCE_GATE.md)

[Evidence reliability and robust calibration](RELIABILITY.md) · [Study inventory](EVIDENCE_INVENTORY.md) · [Comparator reversals](DIRECTION_STRESS.md)

Start with the [seven health questions](CLAIMS.md), the [evidence table](EVIDENCE.md) and the [scope of the Lean proofs](ARCHITECTURE.md). Study reports link to their aggregate CSVs. Participant records stay in the local data directory.

[Internal paper checks](PAPER_CONSISTENCY.md) · [Simulated reporting errors and forecast sensitivity](PAPER_STRESS.md)

## Find a report

| Question | Reports |
|---|---|
| What changes glucose or insulin sensitivity? | [Glucose](GLUCOSE.md) · [Fructose](FRUCTOSE.md) · [Orange juice](ORANGE_INTERACTION.md) · [HFCS](HFCS_INTERACTION.md) · [Physiology](PHYSIOLOGY.md) · [Clamp transfer](CLAMP_TRANSFER.md) |
| What predicts later disease? | [Peak versus exposure](LONGITUDINAL.md) · [Diabetes](INCIDENT_DIABETES.md) · [ApoB](APOB.md) · [Serial plaque](SERIAL_PLAQUE.md) · [Mortality](VASCULAR_RISK.md) |
| What do diet comparisons establish? | [Hall](HALL.md) · [Diet](DIET.md) · [Protein](PROTEIN.md) · [Oils](OILS.md) · [Processing](PROCESSING_HEALTH.md) · [Appetite](APPETITE_DYNAMICS.md) |
| How well does personalization work? | [Glucose](PERSONAL.md) · [Hierarchy](HIERARCHY.md) · [Bands](ADAPTIVE_BANDS.md) · [Repeated meals](REPEATED_MEALS.md) · [Exercise](EXERCISE_TIMING.md) · [Prior day](PRIOR_DAY.md) · [Body mass](PERSONAL_MASS.md) |
| How do the studies test mechanisms? | [Interventions](INTERVENTIONS.md) · [Assignment](CAUSAL.md) · [Mediation](MEDIATION.md) · [Adipose tissue](ADIPOSE_LONG.md) · [Pancreatic markers](PANCREAS_TRANSFER.md) |
| How reliable is the computation? | [Regression accuracy](REGRESSION.md) · [Nonlinear fits](NONLINEAR.md) · [Forecast uncertainty](FORECAST.md) · [Estimator checks](ESTIMATOR_CHECKS.md) · [Lean validation module guide](../NutriForm/Validation/README.md) |

## Reproduce a subset

Follow the [toolchain and environment setup](../README.md#build-and-reproduce). The preparation targets fetch external source files when needed. Run them from the checkout root and allow space for the source archives. They do not update published results.

| Inputs | Preparation | Verification |
|---|---|---|
| Ordered mediation records | `make prepare-mediation` | `make check-mediation` |
| Glucose histories and context | `make prepare-glucose` | `make check-glucose` |
| Vascular surveys and mortality | `make prepare-vascular` | `make check-vascular` |
| Diabetes, vascular, arterial, tracer, intervention, peptide and mass panels | `make prepare-nonlinear` | `make check-nonlinear` |
| Trial effects, pancreatic assays and adipose visits | `make prepare-trials prepare-pancreas prepare-intervention` | `python3 -B -m unittest discover -s scripts -p 'test_study_registry.py'` |

The diabetes preparer requires the [NLSY79 Basic Download](INCIDENT_DIABETES.md). Pass `NLSY79=/path/to/nlsy79.zip` to Make to override the default location under `data/build/incident-diabetes/source/`. Preparation covers the listed panels. Other research commands can require additional data described in the corresponding reports.

## Full prepared-data checks

`make test` supports a clean checkout and permits skips for unavailable cohorts. `make check-data` runs the Lean build, audit and tests, then runs every Python test module in a six-worker pool. Any skip, empty test module or failure makes the job fail. It also regenerates the mediation explorer and compares the nonlinear outputs with the published snapshots. A failed comparison requires investigation before any snapshot is replaced. File names and line numbers in TSV diagnostics count the header as line 1.

### Linux nightly job

The [runner](../scripts/nightly-checks.sh) tests a fresh archive of the locally recorded `origin/main` commit. Local HEAD must match that commit. It never fetches a branch or merges a pull request. Push or fast-forward the host checkout to update what is tested. Uncommitted edits are excluded. The runner uses the checkout's existing `.venv` and Lean packages and copies prepared TSVs into a private temporary directory. It does not rerun source downloads or publish results.

The configured user cron entry runs at **03:15 Europe/Warsaw**. The host must be on at that time. A nonblocking lock prevents overlap. The test command has a 90-minute timeout. A failure updates the private status file and writes to the local system log. No external notifications are configured.

```sh
cat "$HOME/.local/state/nutriform/status"
cat "$HOME/.local/state/nutriform/last-success"
crontab -l | grep nutriform-nightly
```

Status includes a revision and a dated log path. Dated logs older than 30 days are removed on later runs. To run immediately from the repository root, invoke `"$HOME/.local/libexec/nutriform-nightly" "$PWD"`. To update the installed runner after reviewing a script change, use `install -m 700 scripts/nightly-checks.sh "$HOME/.local/libexec/nutriform-nightly"`. To disable the schedule, remove the line containing `nutriform-nightly` with `crontab -e`.
