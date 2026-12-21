# NutriForm

[Omega-6, EPA and cardiovascular events](docs/OMEGA_CVD.md) · [Download the coronary evidence explorer](https://raw.githubusercontent.com/mrlzla/nutriform/main/docs/omega-heart.html)

[Six mechanism tests and study exclusions](docs/MECHANISM_TESTS.md) · [Omega-6 and omega-3](docs/OMEGA_RESPONSE.md) · [Download the interactive explorer](https://raw.githubusercontent.com/mrlzla/nutriform/main/docs/mechanism.html)

[Expanded 56-cohort analysis](docs/EXPANDED.md) · [Download the interactive explorer](https://raw.githubusercontent.com/mrlzla/nutriform/main/docs/expanded.html) · [Source checks](docs/SOURCE_GATE.md)

NutriForm checks conditional arguments about human health in Lean 4. Start with the [Hall carbohydrate-necessity argument](docs/HALL.md), explore the [seven health questions](docs/CLAIMS.md) or inspect the [architecture and proof contracts](docs/ARCHITECTURE.md).

[Original 27-cohort calibration](docs/RELIABILITY.md) · [Original study explorer](https://raw.githubusercontent.com/mrlzla/nutriform/main/docs/reliability.html)

[Study reports and prepared-data checks](docs/README.md) · [Validation module map](NutriForm/Validation/README.md)

## What is verified

The claim checker, Hall argument, glucose bounds and finite menu search have proofs about their executable definitions under explicit assumptions. The numerical models also have targeted guarantees.

- The [sensitivity checker](NutriForm/Validation/SensitivityProofs.lean) bounds the rounding error in both mediation components to half a millionth for the stored coefficients and entered correlation.
- The [multiplicity screen](NutriForm/Validation/MediationScreenProofs.lean) adjusts the 94 mediation p-values exactly and proves that the adjustment is the Benjamini–Hochberg or Benjamini–Yekutieli step-up rule. All 376 component p-values are [certified](NutriForm/Validation/StudentTailProofs.lean) within 10⁻¹³ of the closed-form Student t tail at their computed statistics.
- The [recursive glucose update](NutriForm/Validation/GlucoseUpdateProofs.lean) is the Sherman–Morrison step. Without decay it reproduces the batch ridge fit, and an audit checks every held-out update against the exact step.
- [Conclusion records](docs/CONCLUSIONS.md) are written by Lean, with SHA-256 digests from an implementation checked against the NIST examples and the cslib-frontier specification.
- The [forecast proofs](NutriForm/Validation/ReplayProofs.lean) cover the two-hour update window, participant separation in hierarchical glucose calibration, and study exclusion during mediation transfer.
- [Regression accuracy](docs/REGRESSION.md) is verified for mediation least squares and the outer glucose population fits. All 1,346 published coefficients were within 10⁻⁸ of their unique real optima for the supplied numerical inputs.
- [Nonlinear verification](docs/NONLINEAR.md) covers 28 logistic fits and 83,004 held-out model predictions. The certified absolute limits are 10⁻⁸ per coefficient and 10⁻⁷ per probability. The report also explains dose-response grids, C-peptide fits, and body-mass and adipose models.
- [Estimator and uncertainty checks](docs/ESTIMATOR_CHECKS.md) cover calcium intervals, OCT transitions, meal order, turnover, model selection, mortality recalibration and intake updates. The two intake audit commands replayed 2,014 online systems and 1,007 held-out days.
- The [shared solvers](NutriForm/Statistics.lean) return finite coefficients with the expected dimensions when they succeed.

Excluded-study tests assess prediction quality separately. Numerical accuracy alone cannot establish causal interpretation or clinical usefulness.

## Build and reproduce

Use the pinned Lean toolchain. From a fresh checkout with Elan installed, run

```sh
lake exe cache get
make build
.lake/build/bin/nutriform --help
.lake/build/bin/nutriform personal forecast examples/synthetic-meals.tsv
```

The compiled program runs without Python. Packaged forecasts and sensitivity queries use the committed data. Rebuilding participant panels requires separate downloads and Python preprocessing. For tests, use Python 3.12 in a virtual environment outside this checkout.

```sh
python3.12 -m venv ../nutriform-venv
. ../nutriform-venv/bin/activate
python -m pip install -r requirements.txt
make test
```

CI runs these tests on a clean checkout. On a host with all prepared panels, `make check-data` rejects any skipped tests. See [nightly verification](docs/README.md#linux-nightly-job) for the schedule and private logs. Tests that require unavailable participant data are marked as skipped. To reproduce the mediation analysis, run `make prepare-mediation` to download and prepare the studies, then `make check-mediation` to require all three panels and compare results with the reference tables and explorer. For the four glucose cohorts, use `make prepare-glucose` followed by `make check-glucose`. The source archives require several gigabytes. For the nonlinear transfer panels, follow the [study-specific preparation links](docs/NONLINEAR.md#scope-and-reproducibility) and run `make check-nonlinear`. Other pipelines have preparation instructions in their linked reports.

The Lake binary locates `data/` from its installed path. A relocated binary can use `NUTRIFORM_DATA_ROOT=/absolute/path/to/data`. Relative input paths resolve from your current directory. Lean exports go to `data/build/reports/` by default, or to `NUTRIFORM_REPORT_DIR`. Commands that print CSV still write to standard output. Review generated files before updating published snapshots in `docs/`.

[Conclusion records](docs/CONCLUSIONS.md) link the seven original answers, 94 mediation paths and 22 plaque forecasts to their source revisions, data hashes, assumptions and excluded-study tests.

## Causal mediation and later insulin sensitivity

[Sequential measurements and study exclusions](docs/MEDIATION.md) · [Download the interactive explorer](https://raw.githubusercontent.com/mrlzla/nutriform/main/docs/mediation.html) · [Surgery clamp follow-up](docs/MEDIATION_CLAMP.md)

Across 94 [exploratory mediation tests](docs/MEDIATION.md), 68 slopes tipped at |ρ| below 0.30, five had no arm overlap and none passed a 5% Benjamini–Yekutieli correction. Measured intermediates reduced prediction error in 12 of 24 whole-study comparisons. The treatment was randomized in the diet and exercise trials. Intermediate measurements can still share unmeasured causes with later outcomes. Explore how the modeled indirect component changes under a different assumption about that confounding.

```sh
lake build nutriform
.lake/build/bin/nutriform ir mediation sensitivity Bath lower_carb 28 nefa homa 0.3
```

## Causal intervention models

[Randomized assignments and excluded-study tests](docs/CAUSAL.md) · [Download the interactive comparison](https://raw.githubusercontent.com/mrlzla/nutriform/main/docs/causal.html) · [Linked measurements](docs/causal-joint.csv)

Short-term fasting glucose differences transferred better than HOMA1-IR differences between the NIH and Bath trials. The comparison below uses a hypothetical cohort mean fasting glucose of 95 mg/dL. It prints a separate estimate for each trial protocol. These fits are exploratory and cannot prescribe a diet for an individual.

```sh
lake build nutriform
.lake/build/bin/nutriform ir causal contrast glucose 95
.lake/build/bin/nutriform ir causal --help
```

## Longitudinal insulin resistance

[Results, sources and limitations](docs/INTERVENTIONS.md) · [Download the interactive comparison](https://raw.githubusercontent.com/mrlzla/nutriform/main/docs/intervention.html) · [Synthetic follow-up history](examples/synthetic-intervention.tsv)

Across three held-out diet studies, history, early diet and weight change improved average fasting HOMA1-IR error from 0.566 to 0.472. Adding adipose and pancreatic markers together raised it to 0.512. The separate [surgery analysis](docs/SURGERY_IR.md) follows measured clamp sensitivity through 52 weeks. The [liver and muscle fat](docs/ECTOPIC_TRANSFER.md), [lipid signaling](docs/LIPID_SIGNALS.md), [fatty acid suppression](docs/ADIPOSE_LONG.md) and [pancreatic](docs/PANCREAS_TRANSFER.md) reports give component results and measurement limits.

```sh
lake build nutriform
.lake/build/bin/nutriform ir physiology followup examples/synthetic-intervention.tsv
```

## Physiological estimates of insulin resistance

[Results, sources and limitations](docs/PHYSIOLOGY.md) · [Download the interactive comparison](https://raw.githubusercontent.com/mrlzla/nutriform/main/docs/physiology.html) · [Tracer measurements](docs/TRACER_IR.md)

On 55 paired tests from two Stanford studies, adding a fasting insulin index and glucose recovery reduced average error for steady-state plasma glucose from 55.64 to 46.02 mg/dL. Estimates remain imprecise. The separate [clamp](docs/CLAMP_TRANSFER.md) and [C-peptide](docs/CHALLENGE_DYNAMICS.md) tests showed substantial differences across studies.

Try the packaged research estimate with synthetic venous 75 g oral glucose test values at 0, 30 and 120 minutes in mg/dL and fasting insulin in µU/mL.

```sh
lake build nutriform
.lake/build/bin/nutriform ir physiology estimate 95 150 125 9
```

## How much should a personal forecast trust earlier observations?

[Study results and methods](docs/HIERARCHY.md) · [Download the interactive comparison](https://raw.githubusercontent.com/mrlzla/nutriform/main/docs/hierarchy.html) · [Synthetic meal history](examples/synthetic-meals.tsv)

The hierarchical models estimate how much to learn from personal glucose and intake records. Average glucose errors changed little across four excluded studies. Using a person's earlier errors made 80% interval coverage more consistent across studies, often at the cost of wider intervals. The existing commands remain the defaults.

```sh
lake build nutriform
.lake/build/bin/nutriform personal hierarchy forecast examples/synthetic-meals.tsv
.lake/build/bin/nutriform personal hierarchy repeat mean 100=25 102=16 105
```

## Repeated breakfasts and personal experiments

[Methods and held-out results](docs/REPEATED_MEALS.md) · [Download the interactive explorer](https://raw.githubusercontent.com/mrlzla/nutriform/main/docs/repeated.html) · [Synthetic A/B example](examples/paired-meals.tsv)

Across 1,527 repeated challenges from 842 people, the fitted model improved second-visit glucose forecasts in all three excluded cohorts compared with copying the earlier response. Food ranking got worse in both cohorts with comparable pairs. The [meal sequence](docs/MEAL_SEQUENCE.md), [gastric emptying](docs/GASTRIC_FOOD.md) and [prior-day sleep and activity](docs/PRIOR_DAY.md) comparisons have separate validation results.

```sh
lake build nutriform
.lake/build/bin/nutriform personal repeats predict mean 25 100 105
.lake/build/bin/nutriform personal experiment analyze examples/paired-meals.tsv
```

## Personal meal comparisons

[Methods and results](docs/MEAL_OPTIONS.md) · [Download the interactive meal explorer](https://raw.githubusercontent.com/mrlzla/nutriform/main/docs/meal-options.html) · [Input example](examples/meal-options.tsv)

Compare recipes, meal timing, recent activity and sleep using the same personal history. The expanded model did worse overall than the previous forecast in held-out CGM studies and ranked similar-carbohydrate meals close to chance. The tool shows both estimates. [Food preparation](docs/PERSONAL_PROCESSING.md) and [walking after meals](docs/EXERCISE_TIMING.md) use separate reference measurements from controlled experiments.

```sh
lake build nutriform
.lake/build/bin/nutriform personal compare examples/meal-options.tsv
.lake/build/bin/nutriform personal processing whole-to-blended-mixed-fruit 12
.lake/build/bin/nutriform personal exercise 120 30 20
```

## Personalized longitudinal model

[Model and validation](docs/PERSONAL.md) · [Download the interactive results](https://raw.githubusercontent.com/mrlzla/nutriform/main/docs/personal.html)

Learn from completed meals and daily measurements. Across four excluded CGM studies, personal response slopes reduced two-hour mean error from 22.81 to 21.66 mg/dL compared with updating only the offset. The first few meals showed little benefit. The two feeding studies gave mixed results for scale weight, intake and blood markers.

Try the bundled synthetic examples without downloading the participant archives. Keep private logs outside Git.

```sh
lake build nutriform
.lake/build/bin/nutriform personal forecast examples/synthetic-meals.tsv
.lake/build/bin/nutriform personal daily 1550 23 examples/synthetic-days.tsv
```

These research forecasts have no validated role in selecting insulin doses or setting calorie targets.

## Larger cohort studies

[Methods and results](docs/PROSPECTIVE.md) · [Download the interactive explorer](https://raw.githubusercontent.com/mrlzla/nutriform/main/docs/prospective.html)

Earlier meals improved glucose forecasts on average in each of four excluded studies. A shared cohort adjustment matched or beat personal updating in one of them. The longer-term tests cover 12,525 people in two diabetes surveys and 24,427 adults followed for cardiovascular mortality. These are separate analyses with different endpoints.

Save the HTML file and open it locally, or run `python3 -B scripts/prospective_report.py` to regenerate it from aggregate results. The [meal histories](docs/meal-history.csv), [eating behavior experiments](docs/EATING_BEHAVIOR.md), [sensor comparisons](docs/SENSOR_PANEL.md), [diabetes analysis](docs/INCIDENT_DIABETES.md) and [mortality scores](docs/long-risk.csv) can be inspected without downloading participant files. New participant-level data and raw literature downloads remain in local caches outside Git.

## Earlier models and tests

The [participant-level validation report](docs/FEEDING_PANEL.md) covers two public dietary crossovers, three exercise trials, dynamic water and tissue changes, appetite, FTO interactions and prediction intervals. Run `python3 -B scripts/feeding_report.py` to generate the local explorer at `data/build/feeding.html`.

The [six adaptation models](docs/ADAPTIVE_PROCESSING.md) cover energy expenditure, appetite hormones, protein, mitochondrial function, dietary glycation and inflammation. Their report includes the excluded-study results and runnable scenarios.

See the [seven food processing mechanisms](docs/UPF.md) for excluded-study tests of meal intake, frying products and intestinal markers. The [longitudinal health analysis](docs/PROCESSING_HEALTH.md) covers body composition, insulin sensitivity, ApoB, inflammation and cardiovascular outcomes. Read the [food and satiety comparisons](docs/PROCESSING_SATIETY.md) and [mitochondrial evidence](docs/PROCESSING_MITO.md) for the corresponding measurements.

```sh
lake exe cache get
lake build
lake test
lake exe nutriform diet validate
lake exe nutriform diet validate folds
lake exe nutriform diet validate vascular
lake exe nutriform diet validate upf
lake exe nutriform diet validate upf-health
lake exe nutriform diet validate adaptation
lake exe nutriform diet validate longitudinal-panel
python3 -B scripts/feeding_report.py
python3 -B scripts/upf_report.py
lake exe nutriform diet apob 20=100 25=80 40=60
lake exe nutriform diet cholesterol
lake exe nutriform diet oils 25
lake exe nutriform diet optimize
lake exe nutriform diet compare beef-rice-butter beef-rice-sunflower 2000 3
lake exe nutriform ir
lake exe nutriform ir dynamic
lake exe nutriform ir validate
lake exe nutriform ir validate juice
lake exe nutriform ir validate sugars
lake exe nutriform ir validate interactions
lake exe nutriform ir validate mechanisms
lake exe nutriform ir validate meals
lake exe nutriform ir validate regulation
lake exe nutriform ir validate longitudinal
lake exe nutriform ir curve mg 120 0=90 30=150 60=90 120=90
lake exe nutriform ir meals oj 100 14 120
lake exe nutriform ir kinetics pomace 60 replace 7 0.5
lake exe nutriform ir matrix
lake exe nutriform ir fit
lake exe nutriform ir transfer 600
lake exe nutriform necessity
lake exe nutriform claims
lake exe nutriform claims 1
lake exe nutriform claims evaluate 1
lake exe nutriform claims validate
lake exe nutriform claims reliability directions
lake exe nutriform claims reliability expanded
lake exe nutriform claims reliability survival
lake exe nutriform claims reliability selection
```

**[Seed oils and ultra-processed foods](docs/OIL_CONTEXT.md)** · Run `lake exe nutriform diet validate oil-context history` for the US timeline or `trials` for randomized food-processing comparisons. The report includes linked dietary and mortality records, two-day checks and later-cycle prediction scores.

**[Claim evaluation](docs/CLAIMS.md)** · Use `lake exe nutriform claims evaluate` to see the seven answers and `python3 scripts/claims_report.py` to generate an offline explorer at `data/build/claims.html`. Compare evidence requirements, effect margins and held-out predictions. The [original evidence index](docs/EVIDENCE.md) remains available.

**[Uncertainty and external model comparison](docs/FORECAST.md)** · Run `python3 scripts/uncertainty_report.py` to explore forecast error and prediction interval coverage in `data/build/uncertainty.html`. Use `lake exe nutriform diet validate uncertainty tissue` for clinical trial comparisons. The guide covers the public participant data, other endpoints, and local recalibration.

**[Arterial parameter identification](docs/KINETICS.md)** · Compare original and fitted kinetics on excluded studies with `lake exe nutriform diet validate kinetics tissue` or `turnover`. With the public participant files prepared, `calcium` and `lesions` run the CT and matched lesion analyses.

**[Six arterial mechanisms and participant-level tests](docs/ARTERY.md)** · Run `lake exe nutriform diet validate artery` for the published trial tests. After `python3 scripts/prepare_artery.py`, use `lake exe nutriform diet validate artery participants` for the independent CT studies, paired lesion imaging and external event ranking.

**[Repeated ApoB and serial coronary imaging](docs/SERIAL_PLAQUE.md)** · Run `lake exe nutriform diet validate serial-plaque` to compare plaque burden, cap thickness and lipid content on excluded studies. Use `python3 scripts/serial_plaque_report.py` to explore individual predictions in `data/build/serial-plaque.html`.

**[Why outcomes vary at similar ApoB](docs/VASCULAR_RISK.md)** · A participant-level analysis of NHANES evaluates blood pressure, smoking, glycemia, BMI, CRP and HOMA-IR. It compares early and later survey cycles, including pairs matched on measured ApoB. A separate test checks transfer across three blood-pressure trials.

**[Arterial plaque, cumulative ApoB, dairy and oil oxidation](docs/VASCULAR.md)** · Eight paired tests cover coronary imaging, trial event estimates, cheese versus butter, fecal fat and two frying-oil assays. Run `python3 scripts/vascular_report.py` after building to generate the interactive study comparisons in `data/build/vascular.html`.

**[Cholesterol audit](docs/CHOLESTEROL.md) and [sunflower oil processing](docs/OILS.md)** · Check the revised LDL equations, separate linoleic and high-oleic oils, and compare industrial refining with repeated frying.

**[Whole-diet model and excluded-study results](docs/DIET.md)** · Compare 24 endpoint-specific tests, rotate study exclusions, explore 61 menu templates or [supply your own](data/diets/example.txt). The optimizer compares food composition. The simulator tracks nitrogen, fat and ketone transfers. The biomarker forecasts have mixed transfer performance.

**[Glucose spikes and longitudinal outcomes](docs/LONGITUDINAL.md)** · Adding a sampled peak to glucose AUC gave no reliable improvement in a small external test of later insulin resistance. The diabetes and cardiovascular comparisons distinguish measured peaks from fixed-time glucose markers.

**[Glucose peaks, exposure and appetite](docs/REGULATION.md)** · Compare peak rise, positive area and signed area on participant-level glucose curves. Run `python3 scripts/curve_explorer.py` after building to open the comparison offline in `data/build/glucose-curves.html`. The report also tests gut hormone, meal-size and time-of-day models.

**[Meal timing, combinations and individual responses](docs/MEALS.md)** · Food order helped predict the acute bread-and-juice response. Changing the drink time alone barely moved two-week predictions. Inspect the energy compensation estimates and the failed individual prediction test.

**[Dose, viscosity and calibration uncertainty](docs/MECHANISMS.md)** · Compare the new mechanisms with the previous model on excluded human studies. Inspect a second orange juice cohort, a factorial test of GI and fiber and participant-level sensitivity of the HFCS forecasts.

**[Nutrient interactions on excluded studies](docs/INTERACTIONS.md)** · The glucose × fructose term helped in the orange juice and sucrose pilot. Separate curved responses transferred better on average to two HFCS challenges. Compare fiber and hesperidin models and inspect which vitamin and mineral interactions the trial recipes can support.

**[Food composition and vitamins](docs/COMPOSITION.md)** · Search 15,249 food and study records. Use `food show uk14-327 140 vitamins` for a serving, `food compare jp07040 100 jp07042 100 fiber` for fiber fractions, or `food challenge` for the orange juice test. Run `python3 scripts/food_explorer.py` after building to generate the offline viewer in `data/build/food-explorer.html`. [Sources and licence notices](data/foods/README.md).

**[Sugar, processing and adaptation results](docs/TRANSFER.md)** · The new opt-in pathways improve selected liver-fat and glucose-peak predictions. The juice insulin-sensitivity comparison barely changes. Run `python3 scripts/transfer_report.py` to build the offline scorecard in `data/build/sugar-transfer.html` and the underlying CSV. All model calculations run in Lean.

**[Validation report](docs/VALIDATION.md)** · The fitted settings improved one held-out metric but performed worse under leave-one-study-out testing. The original model remains the default. The report separates liver fat, insulin sensitivity and post-meal responses.

| Try after `lake exe nutriform` | What it checks |
|---|---|
| [`diet validate`](docs/DIET.md) | Compare training and excluded-study errors. Select `folds`, `details`, `csv` or `rows`. |
| `diet optimize 2000 80 25 10 2.4` | Find trade-offs at 2,000 kcal using example protein, fiber, SFA and B12 constraints. |
| `diet show tofu-beans-sunflower 2000 80` | Inspect scaled ingredient portions, nutrient totals and experimental readouts. |
| `diet simulate low-carb 2000 3 200 0.1 0.2 50` | Stress-test storage capacity and fuel routing over three days. |
| `food find 'orange juice'` | Search by food name and get stable source-specific IDs. |
| `food show lab100 300 all` | Read a trial bottle's full reported nutrient profile. |
| `food process us169097 100 cook=270@85` | Compare nutrient retention and concentration under a stated yield. |
| `food isolate lab100 300 fiber=0.05 hesperidin=0.001 c=0.0001` | Compare hypothetical timing effects while keeping sugars fixed. |
| [`ir validate sugars`](docs/TRANSFER.md) | Compare six versions on excluded fructose, glucose, HFCS and juice endpoints. Append `csv` to export. |
| [`ir validate interactions`](docs/INTERACTIONS.md) | Select `matsuda`, `orange`, `fiber`, `hfcs` or `recipes`. Use `csv` to export all held-out predictions. |
| [`ir validate mechanisms`](docs/MECHANISMS.md) | Select `dose`, `fiber`, `factorial`, `uncertainty` or `transfer`. Use `csv` for repeated uncertainty scenarios. |
| [`ir validate meals`](docs/MEALS.md) | Select `timing`, `order`, `pairing`, `energy` or `individual`. Append `csv` to the base command for all prediction rows. |
| [`ir validate regulation`](docs/REGULATION.md) | Select `curves`, `hormones`, `satiety`, `clock`, `samples` or `csv`. |
| [`ir validate longitudinal`](docs/LONGITUDINAL.md) | Compare fasting glucose and AUC with and without peak rise. Select `resistance`, `diabetes`, `cardio` or `csv`. |
| `ir regulate oj 100 2 60 energy aligned` | Run two days with 100 g/day of drink carbohydrate in three preloads one hour before food. |
| `ir meals oj 100 14 120` | Simulate 100 g/day of carbohydrate from orange juice, split across three servings two hours after meals for 14 days. The optional last argument overrides the displacement fraction. |
| `ir kinetics hfcs55 125 add 7` | Simulate three servings per day and report delayed carbohydrate, unabsorbed fructose and energy balance. |
| [`ir fructose 30`](docs/FRUCTOSE.md) | Account for a 30 g dose. Omit the dose for tracer-study checks. |
| [`ir matrix`](docs/MATRIX.md) | Check whole fruit, pomace, juice and the exploratory flavanone models. |
| `ir process hpp 25` | Inspect pressure processing, composition and four half-hour carbohydrate delivery bins. |
| [`ir adapt`](docs/ADAPTATION.md) | Compare daily carryover against memory-free responses and exercise a recovery schedule. |
| `ir course oj 50 replace 7 walk 30 70 6 3` | Simulate seven feeding days followed by three recovery days, with sleep and walking. |
| [`ir validate`](docs/VALIDATION.md) | Fit the six-hour model to one feeding study and score the two excluded studies. |
| `ir validate folds` | Leave out one entire study per fit. |
| `ir validate juice` | Fit an HFCS dose response and test its transfer to a separate orange juice and sucrose pilot. |
| `ir drinks 50 replace 0.05` | Explore a hypothetical fructose pathway at matched daily carbohydrate. |
| `ir routine 1 70 30 8.5` | Compare sitting, two walking speeds, resistance work and cycling with a given sleep opportunity. |
| `ir breaks` | Test activity-break predictions in an excluded crossover study. |
| [`ir dynamic`](docs/DYNAMICS.md) | Compare six-hour dynamics of glucose, insulin, glycogen, lipid turnover and adaptive fuel use across five diets. |
| `ir dynamic trace 14 400 500/9 500/9 2000 14` | Follow 14 feeding days and 14 recovery days. Replace `trace` with `csv` to export the daily observations. |
| [`ir feed 14 600 0`](docs/FEEDING.md) | Compare matched-energy glucose, saturated fat, unsaturated fat and mixed sugars at maintenance. Change the final 0 to 600 for full retention. |
| `ir fit` | Fit two liver-lipid mechanisms to the same three controlled feeding results. |
| `ir transfer 600` | Check whether the calibrated mechanisms agree on a pure-glucose scenario. |
| [`ir`](docs/INSULIN.md) | Compare liver output, peripheral uptake and glucose infusion under three hypotheses linking energy storage to insulin resistance. |
| `ir paired` | Can identical glucose infusion rates conceal different tissue responses? |
| `ir study 25 6` | Test whether the Brøns fasting results conflict with a fixed liver response under two stated error bounds. |
| `necessity 77 2` | Does Hall's six-day counterexample survive the supplied loss and carbohydrate-change errors? |
| `reconcile 60 65` | Can both fat-balance and DXA estimates fit one underlying mean loss given the two error bounds in grams? |
| `check cv-events ci 1` | Is the reported cardiovascular event risk ratio interval entirely at or above one? |
| `check cv-death ci 1` | Does the same conclusion hold for cardiovascular mortality? |
| `check meat-total randomized 1` | Does a cohort qualify as a randomized study? This query should fail with a design gap. |
| `glucose 75 15 10 50` | Does a synthetic mass-balance observation force at least 50 g of absorption? |
| `uv 2 3` | How much ambient UV exposure corresponds to two minutes at UV Index 3? |
| `macros` | How do two objective functions change the choice from the same synthetic menu? |
| `keto 1 2 1 3` | Does a stipulated ranking on two lipid changes survive uncertainty? |

Run `python3 scripts/dynamics_report.py` after building to generate the interactive feeding and recovery chart in `data/build/dynamics.html`. This offline viewer uses the Lean CLI for every simulation.

The proofs are conditional on entered values and assumptions. The curated examples are drafts. No CLI command establishes an individual diet, clinical risk or safe sun-exposure time.

## License

NutriForm is released under the [Apache License 2.0](LICENSE). The SHA-256 specification in [SHA256Spec.lean](NutriForm/Hash/SHA256Spec.lean) is adapted from [cslib-frontier](https://github.com/cslib-community/cslib-frontier), also Apache 2.0, and keeps its copyright notice. Study data and published papers keep their own terms. The preparation scripts download them from their original sources and do not redistribute participant records.
