# Can NutriForm rank different meals for one person?

See [repeated breakfasts and A/B experiments](REPEATED_MEALS.md) for identical meals, day-to-day glucose variation and held-out tests of food ranking.

**The expanded model could not reliably rank similar-carbohydrate meals.** Across 1,012 pairs from 103 people, it predicted which meal had the higher two-hour mean glucose response about 51% of the time. The earlier personal model did better. Use this extension to explore hypotheses and design measurements. A small difference between two forecasts is weak evidence for choosing either food.

[Download the offline explorer](https://raw.githubusercontent.com/mrlzla/nutriform/main/docs/meal-options.html) · [Local example](../examples/meal-options.tsv) · [Calibration and test scores](context-scores.csv) · [Paired rankings](context-pairs.csv) · [Data audit](MEAL_CONTEXT_DATA.md)

## Compare meals locally

From the repository root with the usual Lean toolchain, run the following. The packaged models and food catalog work without the study archives.

```sh
lake build nutriform
.lake/build/bin/nutriform personal compare examples/meal-options.tsv
.lake/build/bin/nutriform food find 'black beans'
.lake/build/bin/nutriform personal processing whole-to-blended-mixed-fruit 12
.lake/build/bin/nutriform personal exercise 120 30 20
```

The [synthetic example](context-example.csv) replays six invented meals, then compares seven alternatives from the same state. The first three have 150 g of cooked white rice, with chicken and then olive oil added. The fourth substitutes 90 g of cooked black beans for half the rice. These give about 42 g of total carbohydrate per meal. Protein, fat, fiber and energy differ. The remaining rows vary meal timing, previous activity or sleep. The earlier model's mean-response error band for this example has a radius of 24.9 mg/dL. That is much larger than the simulated differences. It is an individual error band for the earlier forecast, not an interval for a difference between two foods.

The explorer shows a [144-row grid](context-grid.csv) of Lean forecasts from that synthetic history. It also shows tests against actual recorded meals and controlled preparation and walking experiments. It contains no personal study records.

### Input contract

Save a copy of the exact tab-separated header in `examples/meal-options.tsv`. Keep private logs outside Git or in the ignored `data/build/` directory. Each file describes **one person's recording**. Completed meals go first, at least two hours apart. Each of the remaining rows describes an alternative. Alternatives can share a timestamp and can be listed in any order. They are never used as observations. Only completed outcomes update the state.

| Input | Meaning |
|---|---|
| `case` | A short label beginning with a letter or digit. Spaces, hyphens and underscores are allowed. Each alternative needs a unique label. |
| `minute`, `clock` | Elapsed minutes from the recording start and local minute of day from 0 to 1439. Keep both consistent when moving a meal. |
| `pre`, `trend` | Glucose mean in the preceding 30 minutes and that mean minus the previous half-hour mean, mg/dL. For hypothetical times these are assumptions. |
| `recipe` | Catalog portions joined with `+`, e.g. `us168878=75+us173735=90`. Each amount is grams of edible food in the condition described by its record. Set the four nutrient fields to `NA`. |
| `carbs`, `protein`, `fat`, `fiber` | Alternatively set `recipe` to `NA` and supply measured grams. Total carbohydrate must be positive. Protein and fat must both be quantified for a combination effect. Fiber is optional. Unknown, trace or below-limit amounts are never set to zero. |
| `exercise_minutes` | Active minutes in the **prior** hour, 0–60. The existing model also receives an activity flag at 10 minutes. |
| `sleep` | Recorded prior sleep, in hours. Sleep quality and sleep timing are unmeasured. |
| `gap_minutes` | Time since the previous logged meal, including meals without a valid glucose window, at least 120 minutes if known. This is not a verified fast. |
| `bolus` | Already recorded insulin units during the preceding hour through meal start, where available. The tool does not calculate or recommend doses. |
| `change`, `peak` | Completed observations use the two-hour CGM mean and highest recorded sample, each minus `pre`. Supply `NA` for **both** on an alternative. |

Use `NA` for missing optional measurements. The recipe calculator uses [catalog measurements](COMPOSITION.md) of total carbohydrate, protein, fat and fiber, scaled in Lean. It rejects records without total carbohydrate in grams rather than substituting available carbohydrate, net carbohydrate or sugars. It cannot infer cooking method, resistant starch, ingredient identity, food order, particle size or oil oxidation from the same macro totals. Use [specific processing comparisons](PERSONAL_PROCESSING.md) where applicable.

The result includes the earlier forecast (`prior_mean`, `prior_peak`) and experimental extension (`context_mean`, `context_peak`), all signed changes in mg/dL. The two `prior_*_radius` columns apply only to the earlier model. The `food_fiber_*_internal` outputs are a separate combination-plus-fiber estimate with only within-study fiber testing. The models fit the mean and sampled peak separately. Unconstrained values can be physiologically implausible. No output is a clinical recommendation.

## Excluded-study results

The base model uses starting glucose, glucose trend, carbohydrate and personal history, with previously fitted personal context terms. For this comparison we preserved all 8,092 original observations from 148 people, including 153 recording starts. Main forecasts are scored on the remaining 7,939 meals. The source definitions and the cutoff before each response are documented in the [preceding analysis](PERSONAL.md).

| Excluded study | People | Updated meals | Mean MAE, previous → expanded | Peak MAE, previous → expanded |
|---|---:|---:|---:|---:|
| [AZT1D](https://data.mendeley.com/datasets/gk9m674wcx/1) | 23 | 2,573 | 25.08 → 25.19 | 30.34 → 30.40 |
| [BUT-CGM](https://physionet.org/content/but-cgm/1.0.0/) | 58 | 1,897 | 11.89 → 12.89 | 19.24 → 20.51 |
| [CGMacros](https://physionet.org/content/cgmacros/1.0.0/) | 45 | 1,315 | 19.46 → 18.99 | 28.66 → 28.07 |
| [HUPA-UCM](https://data.mendeley.com/datasets/3hbcscwz44/1) | 22 | 2,154 | 30.23 → 31.06 | 35.68 → 36.40 |
| **Equal study weight** | | | **21.66 → 22.03** | **28.48 → 28.84** |

Units are mg/dL. Lower mean absolute error (MAE) is better. Each person has equal weight within a study. The combined forecast uses the inputs present in that recording. AZT1D contributes only timing and gaps to the new terms. A separate 1–200 g carbohydrate sensitivity test refit all models and increased average error by 0.46 for mean and 0.47 for peak. The full [116 comparisons](context-scores.csv) reuse people, measurements and controls. They do not represent 116 independent studies.

### Which extra measurements helped?

| Extra inputs, evaluated on matched observations | Test studies | Mean MAE | Peak MAE |
|---|---:|---:|---:|
| Protein, fat and their interactions with carbohydrate and each other | 2 | 15.67 → 15.97 | 23.95 → 24.38 |
| Gap, clock harmonics and time × carbohydrate | 4 | 21.66 → 21.68 | 28.48 → 28.31 |
| Prior active minutes and interaction with carbohydrate | 3 | 20.18 → 20.22 | 27.49 → 27.66 |
| Nonlinear sleep and interactions with time and carbohydrate | 2 | 21.02 → 21.32 | 27.38 → 27.75 |
| Fiber added to food combinations, internal only | 1 | 19.62 → 19.06 | 28.91 → 27.99 |

The timing extension reduced mean error in CGMacros but increased it elsewhere. The previous model already used clock time, sleep and activity where available. Testing these additional terms cannot establish that sleep, exercise or timing have no physiological effect. The measurement of movement differs between studies. The [input audit](MEAL_CONTEXT_DATA.md) details wearable coverage, meal aggregation and nutrient limitations.

Only CGMacros measured fiber. We learned the original and combination models from the other studies, then fitted the additional fiber coefficient on four fifths of CGMacros participants and evaluated the other fifth, rotating five times. Errors decreased on the 1,296 eligible observations. Fiber might track specific products or meal types. External generalization is unknown.

### A direct test of within-person ranking

The [pair test](../NutriForm/Validation/MealPairs.lean) starts after the first eligible meal and greedily matches the next unused meal within seven days from the same person and recording. Carbohydrate differs by at most 10 g, pre-meal glucose by at most 20 mg/dL, and protein or fat by at least 10 g. Both forecasts use the personal state **before the first meal**, with each meal's own measured starting conditions supplied. This is a retrospective conditional comparison. The second starting state could not be known prospectively at the first meal.

| Excluded study | Non-overlapping pairs | Mean order correct, previous → expanded | Peak order correct, previous → expanded |
|---|---:|---:|---:|
| BUT-CGM | 546 | 58.4% → 51.0% | 57.4% → 52.8% |
| CGMacros | 466 | 56.6% → 50.9% | 51.8% → 48.5% |

Each participant contributes their mean fraction of correct orderings. Ties count as half correct. No pair in a recording reuses either meal. Measured contrasts also differ in many uncontrolled ways. In both studies, the expanded model's contrast MAE exceeded that of predicting equal responses. See [all rankings and contrast errors](context-pairs.csv). The command displays estimates in input order without naming a best meal.

## Calibration

The [Lean model](../NutriForm/Validation/MealContext.lean) extends the previous forecast with four groups of terms. For logged amounts C, P and F, define `c = log((30+C)/80)`, `p = log((20+P)/40)` and `f = log((15+F)/30)`. Each group captures a different feature of the meal.

* Meal composition uses `p, f, c×p, c×f, p×f`. The simpler nutrient-only control uses `p, f`.
* Timing uses the log of the gap divided by 240 minutes, with gap capped at 24 hours. It also includes sine and cosine of twice the daily phase and products of c with sine and cosine of daily phase.
* Movement uses previous active minutes divided by 30 and its product with c.
* Sleep uses `s = (hours−7)/2` to form `s², s×c, s×cos(phase)`. The separate fiber check uses `b = log((5+fiber)/10)` and `b×c`.

The [validation loop](../NutriForm/Validation/ContextTransfer.lean) holds one study out and refits the earlier predictor and its tuning on the remaining studies. For each feature group, use source participants with at least two measured rows. Regress the errors of the earlier predictor on the corresponding features after subtracting **source-only** within-person means. Studies and people within studies have equal total weight. The ridge penalty is 30 after rescaling weights to mean one. At prediction, center each available group at its weighted source mean. Each missing group contributes no term. The earlier predictor continues updating from observed responses. A second recursive ridge model also updates the new slopes with penalty 30 from the residual after applying the population corrections. No candidate updates either model.

Groups are fitted separately to the same source residuals. Their sum can double-count shared information, which is why the combined forecast has its own test. The transforms, penalty and pair thresholds are modeling choices. The comparisons are retrospective. Coverage columns in the validation CSV use the previous model’s band scaling applied to past errors of the new forecast as a sensitivity check. They offer no individual coverage guarantee. The [local coefficients](../data/curated/studies/meal-context.tsv) are refitted using all four sources after testing.

## Preparation and post-meal exercise

These comparisons use matched reference measurements in specific units. They do not stack automatically on top of a mean rise or peak from the meal tool.

* [Processing](PERSONAL_PROCESSING.md) includes blending, milling, reheating, juicing and cooking examples. In the [15-person fruit crossover](https://doi.org/10.17632/3m82byt9s3.1), a preparation offset increased held-person error from 4.24 to 4.60 mg/dL. The rice reheating ratio reduced error in an excluded study from 11.40 to 5.46 mmol·min/L. The wheat milling ratio worsened it from 23.00 to 93.51 mmol·min/L. The foods, preparation and populations differed between studies. [All preparation endpoints](context-processing.csv)
* [Post-meal walking](EXERCISE_TIMING.md) uses absolute mean glucose over two hours with a matched no-walk reference. Its best exploratory rule reduced study-weighted error from 8.51 to 4.84 mg/dL across three contrasts in two studies. Those same studies were used to select the rule. Timing and duration adjustments performed worse. The tool returns the same estimate throughout the supported range and cannot recommend an optimal schedule. [Walking comparisons](context-exercise.csv)

## Reproduction

The prerequisite [sensor reader](SENSOR_PANEL.md) needs several GB for public archives. Only the aggregate results, fitted parameters and synthetic scenarios are versioned. The [independent tests](../scripts/test_meal_context.py) check all 16 combined mean and peak comparisons with direct prefix regressions, subset selection, timing and alternative-order checks, and exact stored exports.

```sh
lake build
lake test
python3 -B scripts/prepare_sensor_panel.py
python3 -B scripts/prepare_meal_history.py
python3 -B scripts/prepare_personal_glucose.py
python3 -B scripts/prepare_meal_context.py
python3 -B scripts/prepare_personal_processing.py --export-pairs
.lake/build/bin/nutriform personal processing calibrate
.lake/build/bin/nutriform personal context
.lake/build/bin/nutriform personal pairs
.lake/build/bin/nutriform personal context-fit
.lake/build/bin/nutriform personal processing
.lake/build/bin/nutriform personal exercise
python3 -B -m unittest discover -s scripts -p 'test_meal_context.py'
python3 -B scripts/meal_options_report.py --refresh
```

Running `python3 -B scripts/meal_options_report.py` without `--refresh` rebuilds the offline explorer at `data/build/meal-options.html` from saved results alone.
