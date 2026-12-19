# How much should a personal forecast trust earlier observations?

[Offline explorer](https://raw.githubusercontent.com/mrlzla/nutriform/main/docs/hierarchy.html) · [Glucose parameters](ADAPTIVE_GLUCOSE.md) · [Prediction intervals](ADAPTIVE_BANDS.md) · [Daily intake](ADAPTIVE_INTAKE.md)

**Keep the existing personal forecasts as the default.** Separately fitting the strength of each group of personal adjustments made little difference to glucose error. The clearest gain came from estimating how uncertain an individual forecast is. Using earlier errors from the same recording brought the fraction of observations falling inside the nominal 80% interval closer to 80% across studies. This often required wider intervals.

We tested three prediction tasks using existing public participant records. Each outer test excluded a complete study from parameter estimation and calibration. The person being predicted could supply earlier completed observations. Each study has its own measurement protocol, and study averages below give each study equal weight. These are retrospective analyses of previously inspected datasets. The study exclusions protect against fitting on the scored outcomes, while reusing the same studies for model development still limits generalization.

| Prediction | Studies and data | Earlier method | Hierarchical model |
| --- | --- | ---: | ---: |
| Two-hour mean glucose change, mg/dL | Four free-living studies, 148 people, 7,939 updated meals | 21.66 | 21.60 |
| Sampled peak change, mg/dL | Same meals | 28.48 | 28.59 |
| Second standardized breakfast, mean change in mg/dL | Three studies, 842 people, 1,527 pairs | 9.29 | 9.63 |
| Next-day intake, kcal/day | Two ward trials, 36 participant records, 971 days with history | 323.67 | 383.13 |

Values are mean absolute errors (MAE). Lower is better. The comparators are the existing personal slope model for free-living meals, the fitted repeat regression for standardized meals and the running average in the current diet period for intake. The glucose studies use different baselines and eligibility rules, so errors should be compared **within a row**. The analyses estimate statistical parameters for these tasks. They do not identify physiological rate constants for digestion, insulin secretion or plaque progression.

## Free-living meals

The four studies were [AZT1D](https://data.mendeley.com/datasets/gk9m674wcx/1), [BUT-CGM](https://physionet.org/content/but-cgm/1.0.0/), [CGMacros](https://physionet.org/content/cgmacros/1.0.0/) and [HUPA-UCM](https://data.mendeley.com/datasets/3hbcscwz44/1). There were 8,092 meals including 153 recording starts. The targets are changes from the preceding 30-minute glucose mean.

The [grouped model](ADAPTIVE_GLUCOSE.md) starts at a population forecast, then learns a separate adjustment per recording. Three estimated penalties control how strongly the intercept, glucose and carbohydrate slopes, and context slopes stay near the population estimate. All 36 combinations were compared on the training studies by holding each out in turn. The runner-up was within one paired study-level standard error of the winner in all eight outer study and outcome comparisons. Several settings explain the data about equally well. The fitted sleep and activity coefficients cannot establish causal effects.

### How reliable are the 80% intervals?

The band model reserves approximately one quarter of source participants for calibration before fitting. The local package uses 109 people for fitting and 39 for calibration. The point-only comparison above uses all available outer training participants. See the [split and scoring definitions](ADAPTIVE_BANDS.md) and [full comparison against the previous personal forecast](hier-coverage.csv). The previous model uses all source participants with internal study exclusions to estimate its residual scale. This comparison therefore tests the complete procedures.

| Endpoint | Method | Observed coverage | Mean width | Interval score |
| --- | --- | ---: | ---: | ---: |
| Mean | Previous personal model | 84.0% | 73.14 | 101.79 |
| Mean | Hierarchical adaptive | 78.1% | 65.31 | 101.09 |
| Mean | Personal error rank | 81.1% | 74.62 | 101.83 |
| Peak | Previous personal model | 83.4% | 93.21 | 127.66 |
| Peak | Hierarchical adaptive | 78.2% | 85.92 | 128.45 |
| Peak | Personal error rank | 81.0% | 95.87 | 131.12 |

Width and score are in mg/dL. A missed observation adds ten times its distance from the nearer endpoint to the width. A lower score rewards both precision and coverage. The adaptive band improved this score over the same hierarchical point forecast with fixed width in every updated study and target. The advantage largely disappeared against the previous personal method.

**Exploratory follow-up.** We added the personal error rank after seeing how much the adaptive coverage varied across these cohorts. Each completed meal supplies the absolute forecast error divided by the scale at that meal. After at least ten completed meals, the forecast uses the earlier standardized errors at ascending rank `ceil(0.8 × (n + 1))`, multiplied by the current scale. Before then it uses the source-calibrated adaptive band. Each recording starts fresh. The table covers all updated meals, including those before the switch. [Local replay implementation](../NutriForm/Validation/LocalCoverage.lean)

| Study | Mean adaptive → personal rank | Peak adaptive → personal rank |
| --- | ---: | ---: |
| AZT1D | 70.2% → 80.8% | 71.5% → 79.8% |
| BUT-CGM | 92.7% → 84.3% | 88.8% → 83.7% |
| CGMacros | 82.8% → 82.0% | 79.0% → 81.7% |
| HUPA-UCM | 66.8% → 77.5% | 73.5% → 78.9% |

Restricting to the 6,562 meals with at least ten earlier observations gives 82.2% and 82.4% coverage for the rank method. The method needs a new independent study. Serial dependence, changes in behavior, and sparse or repetitive histories can produce unreliable widths. The intervals are marginal for each target, with no individual or simultaneous guarantee.

## Standardized repeat challenges

We reused the [Food & You, Stanford and Duke breakfast pairs](REPEATED_MEALS.md). The [Lean fit](../NutriForm/Validation/AdaptiveRepeat.lean) estimates how much variation persists for the same person eating the same meal. All foods and sites can contribute to the persistent component. Interpreting it as a purely personal trait would overstate what two observations can identify.

For each endpoint let `x` be starting glucose minus 100 mg/dL and `y` be the two-hour mean change, sampled peak rise, or positive incremental area. The model is

```text
y = μ + b x + persistent response + visit error
```

Each source study contributes equal weight, divided equally among its participants, then their pairs. The slope `b` is the weighted mean of `Δx Δy` divided by the weighted mean of `Δx²`. Residual changes identify the visit variance `s² = E[(Δy − b Δx)²]/2` under independent visit errors with constant variance. A zero denominator or zero residual variance rejects the fit. For the adjusted pair midpoint `m`, set `μ = E[m]` and estimate the stable variance `t²` by `Var(m) − s²/2`, floored at zero. The [parameter file](hier-repeat-parameters.csv) retains the raw estimate. Baseline glucose also enters the response by subtraction, so this slope can absorb measurement error.

With `n` earlier observations of the same meal, the personal weight is `w = n t² / (s² + n t²)`. The estimate adds `w` times the earlier average deviation from the population model to today's population estimate. The Gaussian predictive half-width is `1.64485 × sqrt(s² + (1 − w)t²)` for a nominal 90% interval. It includes a new visit's noise and uncertainty about the stable response. It omits parameter and study-transfer uncertainty. The normal distribution can extend beyond physically possible endpoints.

| Excluded study | People | Fitted one-visit weight ± SE | Earlier → hierarchical mean MAE | 90% coverage |
| --- | ---: | ---: | ---: | ---: |
| Food & You | 810 | 0.795 ± 0.102 | 8.33 → 8.30 | 94.1% |
| Stanford | 24 | 0.749 ± 0.119 | 12.04 → 12.54 | 72.2% |
| Duke | 8 | 0.784 ± 0.113 | 7.49 → 8.04 | 100% |

Parameter SEs use a stratified jackknife. Delete one source participant with all their foods, keep the same total weight for each study, and sum the within-study jackknife variances. Test error SEs instead use paired changes in participant-average error conditional on the fitted models. The small sites have considerable influence under equal study weighting. The all-source package gives the earlier adjusted response a weight of 0.782 after one visit and 0.878 after two. Those weights depend on this population and measurement definition.

[All 21 comparisons](hier-repeats.csv) include two additional checks. On third visits, the same source parameters apply to the average of visits one and two. The earlier fit improved from 7.86 to 7.70 mg/dL in Food & You and worsened from 10.58 to 11.18 in Duke. For differences between two foods, both initial outcomes must finish before either repeat. We refit on the other study's contrasts with zero center so reversing a pair reverses its forecast. Mean difference error fell from 13.34 to 12.69 mg/dL across studies, while simply copying the earlier difference scored 12.31. Ranking remained inconsistent. The copy interval uses the source 90th percentile of first-to-second gaps, even for the third-visit sensitivity check.

## Daily intake

The [NIH processing](https://osf.io/khqug/) and [macronutrient](https://osf.io/zdwqb/) trials supplied 1,007 measured ward days. A separate person effect can carry across a diet switch, while a period-specific effect starts over. The fitted day-to-day residual SD was about 453–456 kcal/day. One source trial estimated zero additional period variance. Nominal 90% coverage after earlier observations was 89.8% and 86.7%, falling to 50% and 60% on the first day after the diet switch. The [ward report](ADAPTIVE_INTAKE.md) gives parameter sensitivity and simpler comparisons. Observed intake is a different quantity from calorie requirements.

## Run or reproduce

From the repository root, the packaged commands work without participant archives. The first uses the [synthetic history format](PERSONAL.md#glucose-history). For a repeated breakfast use `starting_glucose=response` for one or two earlier visits followed by today's starting glucose. Glucose is in mg/dL. The `iauc` response uses mg·min/dL. The same meal and sampling definition are assumed.

```sh
lake build nutriform
nf=.lake/build/bin/nutriform
"$nf" personal hierarchy forecast examples/synthetic-meals.tsv
"$nf" personal hierarchy repeat mean 100=25 105
"$nf" personal hierarchy repeat mean 100=25 102=16 105
"$nf" personal hierarchy --help
```

These are research estimates. Keep personal data outside Git. Do not use the output to choose medication doses or set an energy intake target.

To reproduce the public study comparisons, follow the [CGM and feeding preparation steps](PERSONAL.md#reproduce-the-results) and run `python3 -B scripts/prepare_repeated_meals.py`. The commands below print aggregate tables or deployment coefficients. The explorer uses the saved aggregate tables in `docs/`.

```sh
for report in glucose glucose-parameters bands coverage repeats repeat-parameters intake intake-parameters; do
  "$nf" personal hierarchy "$report"
done
"$nf" personal hierarchy calibrate
"$nf" personal hierarchy repeat-calibrate
python3 -B scripts/hierarchy_report.py
python3 -B -m unittest discover -s scripts -p 'test_hierarchy.py'
lake test
```
