# Personalized longitudinal metabolic forecasts

See [hierarchical forecasts](HIERARCHY.md) for updated comparisons of glucose, daily intake and prediction intervals.

See [repeated breakfasts and A/B experiments](REPEATED_MEALS.md) for identical meals, day-to-day glucose variation and held-out tests of food ranking.

See [personal meal comparisons](MEAL_OPTIONS.md) for recipe inputs, timing, physical activity, sleep, processing and the paired ranking test.

**The largest consistent benefit was in predicting an individual's glucose response after earlier meals.** Updating multiple coefficients reduced study-averaged error by 5.0% for the two-hour mean and 5.8% for the sampled peak compared with the earlier personal offset. Most of the gain came after several observations. For daily intake, scale weight and laboratory markers, simple forecasts were often harder to beat.

[Download the offline explorer](https://raw.githubusercontent.com/mrlzla/nutriform/main/docs/personal.html) · [Glucose results](personal-glucose.csv) · [Intake](PERSONAL_INTAKE.md) · [Weight](PERSONAL_MASS.md) · [Combined forecasts](personal-trajectory.csv) · [Markers](PERSONAL_MARKERS.md)

[Numerical accuracy checks](REGRESSION.md) cover the weighted ridge coefficients before rounding. [The certificate table](glucose-regression-certificates.csv) includes both targets for all four study exclusions and the pooled deployment fit.

## Local use

The shipped coefficients allow local replay without downloading any study participants' records. From the repository root, run the following after building NutriForm. Both examples contain invented observations to demonstrate the format. They do not enter calibration or scoring.

```sh
lake build nutriform
.lake/build/bin/nutriform personal forecast examples/synthetic-meals.tsv
.lake/build/bin/nutriform personal daily 1550 23 examples/synthetic-days.tsv
```

For private data, use a local path outside the repository or the ignored `data/build/` directory. Each file represents one person. The executable reads the file locally, reconstructs the state in chronological order and prints the next forecast. It does not write personal observations or save a profile. To update the forecast, complete the pending row and append the next one. Use the exact tab-separated headers from the examples.

### Glucose history

The [sensor study registry](../data/curated/studies/sensor-studies.tsv) assigns each reader a study name and sets the order of the study columns in the hierarchical parameter report. Lean embeds it during the build. Python checks the four registered readers against the same table. Use `make prepare-glucose` to recreate the chronological, personal and meal-context panels from the public recordings. This fetches large source archives if absent. Then `make check-glucose` checks the fits, forecasts and release comparisons. The separate matched-window and feeding studies below have their own inputs.

The [meal template](../examples/synthetic-meals.tsv) has one row per eligible logged meal in one recording. Trailing blank lines are ignored. Blank lines between observations are rejected with a line number. The last row contains only inputs. Use `NA` in both of its response fields.

| Column | Meaning |
|---|---|
| `minute` | Elapsed minutes from the first record, at least 120 minutes between rows |
| `pre` | Mean CGM glucose in the 30 minutes before the meal, mg/dL |
| `trend` | That mean minus the mean 30–60 minutes before the meal, mg/dL |
| `carbs` | Positive reported carbohydrate grams in the meal |
| `clock` | Local minute of day from 0 to 1439 |
| `activity` | 1 for at least 10 active minutes in the preceding hour, 0 otherwise, or `NA` if unavailable |
| `sleep` | Previous recorded sleep in hours, or `NA` |
| `bolus` | Already recorded bolus units in the preceding hour up to the meal, or `NA` |
| `change`, `peak` | Mean and highest recorded glucose in the next 120 minutes, each minus `pre`, in mg/dL |

Both forecast modes check that `pre`, `pre − trend`, `pre + change` and `pre + peak` are positive and at most 600 mg/dL when available. They require peak ≥ change, sleep in (0, 16] hours and recorded bolus in [0, 40] units. Reported carbohydrate above 250 g triggers a units warning. Amounts above 1,300 g exceed the prepared panel maximum and are rejected. These are input checks for this dataset. They do not define clinical targets, and forecasts remain unconstrained.

This is a research forecast of signed changes. The two targets have separate fits and may disagree. The tool flags a peak below the predicted mean. The band is omitted for a first meal. The outputs do not establish clinical thresholds or support insulin dosing. The peak and mean have different noise and scale. Their errors do not tell us which causes long-term disease.

### Daily history

The [daily template](../examples/synthetic-days.tsv) covers one uninterrupted diet period. The two arguments preceding the file path are entry resting expenditure in kcal/day and fat mass in kg. Provide 4–13 consecutive mornings starting with day 1. Include the current morning weight and leave that day's food and ratings as `NA`. The last day is a prediction request.

For completed days, provide morning weight in kg, total intake in kcal, protein and carbohydrate *fractions* of energy, fiber in g per 1,000 kcal, energy density in kcal/g after subtracting the recorded water amount, and sodium in mg. Hunger and fullness use 0–100 ratings, or `NA` for both. The command displays two independently fitted scenarios, one per source trial, for the current day's intake and weight change over horizons that fit within 14 days. The two forecasts do not constitute a statistical interval. The calorie figures are estimates of what people ate, not intake recommendations.

## Glucose calibration and excluded-study tests

The [input preparation](../scripts/prepare_personal_glucose.py) uses the [same time windows](PROSPECTIVE.md#1-learning-from-a-persons-earlier-meals) as the previous model. All 8,092 rows matched the earlier ledger on study, local participant and recording keys, elapsed time, pre-meal level, trend, carbohydrate and mean response. These observations come from 148 people across four public studies. The 153 recording starts have no personal history. All main comparisons use the same remaining **7,939 meals**. Later eating within the outcome window does not retroactively exclude the meal.

| Entire study excluded | People | Updated meals | Mean MAE, offset → slopes | Peak MAE, offset → slopes |
|---|---:|---:|---:|---:|
| [AZT1D](https://data.mendeley.com/datasets/gk9m674wcx/1) | 23 | 2,573 | 27.46 → 25.08 | 33.64 → 30.34 |
| [BUT-CGM](https://physionet.org/content/but-cgm/1.0.0/) | 58 | 1,897 | 12.26 → 11.89 | 19.47 → 19.24 |
| [CGMacros](https://physionet.org/content/cgmacros/1.0.0/) | 45 | 1,315 | 20.70 → 19.46 | 30.46 → 28.66 |
| [HUPA-UCM](https://data.mendeley.com/datasets/3hbcscwz44/1) | 22 | 2,154 | 30.81 → 30.23 | 37.39 → 35.68 |
| **Equal study weight** | | | **22.81 → 21.66** | **30.24 → 28.48** |

All errors are in mg/dL. The frozen population model scored 26.14 for the mean and 33.88 for the peak. The offset model is the [previously tested correction](../NutriForm/Validation/MealHistory.lean) for mean glucose and the same rule refitted to peak glucose. The new rule lowered mean-response error for 113 people and peak error for 103. The count of people and the equal-study averages answer different questions.

### What changes in the model?

1. Fit a population ridge model using the pre-meal glucose level, recent trend and log-transformed carbohydrate dose. Weight studies equally and people equally within each study. Strictly exclude the target study from every population fit and parameter choice.
2. Starting at zero, learn personal adjustments to the intercept and the three slopes. The context version also learns sine and cosine terms for clock time, an activity indicator, centered sleep duration and a bolus term. A missing channel contributes no term for that meal. Only HUPA-UCM includes all four context domains together. The original devices and definitions vary substantially. See [sensor provenance](SENSOR_PANEL.md).
3. For each new meal, first predict using the current state. Only after the two-hour observation window closes, add the new information. The code rejects overlapping windows and resets the personal state for a separate recording. Multiple recordings from one individual remain grouped when scoring.
4. Tune the earlier offset using the existing source-only procedure. Use its prior count, with a minimum of one and a fallback of 50 for a frozen rule, for the new intercept penalty. Choose the slope penalty from 3, 15 or 75, with or without context, with or without a seven-day decay half-life. The twelve candidates compete on the remaining three studies by excluding each in turn. Selection uses mean absolute error after the first meal. Both primary targets selected context with no decay in all four outer folds.

The [recursive update](../NutriForm/Validation/PersonalGlucose.lean) uses personal coefficients θ and inverse information matrix P. For the adjusted feature vector x, predict `population + xᵀθ`. With `v = Px` and `d = 1 + xᵀv`, the update adds `v × (observed − prediction) / d` to θ and subtracts `vvᵀ/d` from P. The prior is diagonal with entries reciprocal to the penalties. With no decay this is equivalent to refitting ridge regression to all earlier personal residuals. The optional time decay multiplies θ by `ρ = 2^(−elapsed_minutes/10080)` and moves P toward its initial value with weight `1−ρ²`. These are predictive coefficients. They do not identify tissue insulin sensitivity, pancreatic secretion or metabolic fluxes.

### How soon did it help?

| Earlier eligible meals | Mean error, offset → new | Peak error, offset → new |
|---|---:|---:|
| None | 29.06 → 29.06 | 33.91 → 33.91 |
| 1–3 | 26.26 → 26.33 | 34.91 → 35.43 |
| 4–9 | 24.04 → 23.48 | 31.44 → 30.14 |
| 10 or more | 21.66 → 20.42 | 29.07 → 26.79 |

These are retrospective windows. People contribute different numbers of meals and study conditions differ. The results do not define a universal minimum history length. Standard errors in the [full ledger](personal-glucose.csv) use the SD of paired person-level gains divided by the square root of the number of people. They omit uncertainty from selecting and fitting models.

**Sensitivity.** Restricting reported carbohydrates to 1–200 g and refitting all stages still improved the four-study mean error from 22.13 to 21.27 and peak error from 29.55 to 28.17. In HUPA-UCM, mean error instead rose from 28.68 to 28.88. In the full sample, reducing the updated model to the four core terms yielded mean and peak errors of 21.97 and 28.91. Adding context modestly improved those averages. Recency weighting raised them to 22.10 and 28.97. These variants share coefficients' penalty choices with the primary fit. They cannot isolate the effect of one lifestyle variable.

### Uncertainty

The [transfer code](../NutriForm/Validation/PersonalTransfer.lean) takes the weighted 80th percentile of absolute prediction errors in the selected source folds as a reference radius. The personal radius multiplies this by the person's running mean absolute error divided by the source MAE, stabilized with ten source-equivalent observations. Only earlier errors enter the scale. The ten-observation rule was an exploratory addition after inspection of fixed-band coverage.

The interval score is width plus ten times the distance outside the bounds. Personal bands improved the mean-response score from 113.79 to 101.79 and the peak score from 137.22 to 127.66. Mean-response coverage ranged from **75% to 94%** by study and peak coverage from **77% to 91%**. The target of 80% is descriptive. Tuning and calibration reuse source folds, and population shifts, measurement noise and missing context remain.

## Linking daily intake, body weight and blood markers

The [NIH processing trial](https://osf.io/khqug/) and [NIH low-fat versus ketogenic trial](https://osf.io/zdwqb/) provide 20 and 16 participants with two consecutive 14-day periods. Both directions use a complete study for fitting and the other for evaluation. All 1,008 morning records align by study, participant, day, resting expenditure and the presence and value of 1,007 measured intake days. Only needed aggregate parameters are packaged. The participants in the CGM studies cannot be linked to these feeding studies.

* **Intake.** The [online intake model](PERSONAL_INTAKE.md) updates from previous energy, composition and ratings. Across days after entry its errors were 368 kcal/day in LCLF and 368 in UPF versus 524 and 389 for the frozen model. The person's mean on the current diet performed better at 314 and 333. Earlier ratings gave little consistent gain.
* **Scale weight.** The [mass model](PERSONAL_MASS.md) maintains slow tissue, glycogen-associated mass, sodium-related water, a temporary scale offset and an effective maintenance adjustment. Seven-day error was 0.83 versus 1.02 kg for repeating the last weight in LCLF. In UPF it was 0.78 versus 0.65 kg. Only scale weight was validated. These small trials do not identify individual tissue changes.
* **Combined trajectory.** The [linked calculation](../NutriForm/Validation/PersonalTrajectory.lean) issues a morning forecast using completed-day food logs and the current weighing. One projection repeats the current diet's observed average. The other repeats the estimated next-day intake, scaling carbohydrate and sodium in the same proportions. Actual food replaces these scenarios before the next update. At a seven-day horizon the linked forecast increased error from 0.832 to 0.878 kg in LCLF and from 0.778 to 0.813 kg in UPF. It was worse at all tested horizons. The local tool displays both, with the direct average first.
* **Blood tests.** The [marker update](PERSONAL_MARKERS.md) includes first-period measurements when forecasting second-period fasting HOMA-IR, high-sensitivity CRP and Matsuda index. The update beat the previous entry-assay model in six of six comparisons, but carrying forward the previous marker value won four of six. Individual comparisons used only 11–18 complete cases. The markers use prior laboratory observations. They are not inferred from a CGM peak.

The public experiments have no washout between the two diet periods and share a research center. These are repeated measurements under supervised feeding. Their performance does not establish accuracy for free-living people or long-term cardiovascular and diabetes outcomes.

## Reproduce the results

The explorer can be regenerated from published aggregate results using `python3 -B scripts/personal_report.py`. Open `data/build/personal.html`. The research commands below require source archives. Raw data and individual histories belong under ignored `data/build/` paths. Python prepares inputs, builds the offline explorer and independently checks arithmetic. Lean fits the models, updates their states and scores the forecasts.

```sh
python3 -B scripts/prepare_sensor_panel.py
python3 -B scripts/prepare_meal_history.py
python3 -B scripts/prepare_personal_glucose.py
python3 -B scripts/prepare_feeding_panel.py
python3 -B scripts/prepare_personal_intake.py
python3 -B scripts/prepare_personal_mass.py
python3 -B scripts/audit_personal_markers.py
lake build
lake test
.lake/build/bin/nutriform personal glucose
.lake/build/bin/nutriform personal intake
.lake/build/bin/nutriform personal mass
.lake/build/bin/nutriform personal trajectory
.lake/build/bin/nutriform personal markers
.lake/build/bin/nutriform personal calibrate
.lake/build/bin/nutriform personal daily-fit
python3 -B -m unittest discover -s scripts -p 'test_personal.py'
```

[Glucose](personal-glucose.csv) · [Intake](personal-intake.csv) · [Weight](personal-mass.csv) · [Combined trajectory](personal-trajectory.csv) · [Laboratory markers](personal-markers.csv)

The [packaged glucose coefficients](../data/curated/studies/personal-glucose.tsv) are subsequently fitted on all four sources. They are for offline replay. Their accuracy on a new fifth study is unknown. The [daily coefficients](../data/curated/studies/personal-days.tsv) retain the two separate source fits. The [independent tests](../scripts/test_personal.py) compare the actual study exports, including recalibration, against the saved releases and check personal corrections using direct prefix fits or independently propagated information matrices.
