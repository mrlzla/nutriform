# Prediction bands for personalized glucose forecasts

The [comparison with earlier personal intervals](HIERARCHY.md#how-reliable-are-the-80-intervals) adds a recording-specific estimate after ten completed meals.

The adaptive nominal 80% bands lowered the interval score against both a frozen ridge band and a hierarchical fixed-width band for both glucose targets in all four held-out studies after at least one completed meal. Mean-response coverage across individual studies ranged from 66.8% to 92.7%. Peak coverage ranged from 71.5% to 88.8%. These ranges matter more for transfer to a new study than the average coverage near 80%. The [results ledger](hier-bands-results.csv) includes first-meal, updated and combined results.

The [executable band proofs](../NutriForm/Validation/BandProofs.lean) check the ceiling rank used after ten completed meals, membership of the cutoff in the observed scores, and the response-window timing for each accepted forecast. Both bands must have finite, ordered endpoints. These properties do not establish 80% coverage in a new recording.

## Local forecasts

From the `nutriform` directory, build the executable and load the synthetic example. The forecast reads the local history and [packaged coefficients and radii](../data/curated/studies/hier-bands.tsv). It runs offline and writes no history or profile.

```sh
lake build nutriform
.lake/build/bin/nutriform personal hierarchy forecast examples/synthetic-meals.tsv
```

Use the exact columns in the [meal template](../examples/synthetic-meals.tsv). Each file corresponds to one person's recording. Eligible meals are at least 120 minutes apart. Include both measured outcomes in completed rows and enter `NA` for both outcomes of the last row. The three optional input columns `activity`, `sleep` and `bolus` accept `NA`. The [input definitions](PERSONAL.md#glucose-history) explain units and time windows. A file containing only the pending meal yields population-centered estimates with source-calibrated uncertainty. With the two completed synthetic meals, the forecast is +22.8 mg/dL for the two-hour mean (−6.3 to +51.8) and +48.0 mg/dL for the sampled peak (+8.1 to +87.9), relative to the pre-meal mean.

The mean and peak use separate predictive models. The two bands are marginal, so 80% does not describe joint coverage. The inputs can include a bolus already recorded before the meal. These outputs are for research and cannot guide dosing.

## Fitting, calibration, and scoring

Each outer fold excludes the entire target study before any population fit, prior tuning or radius calibration. In each remaining study, sort the participant IDs and reserve the first and every fourth person thereafter, at zero-based positions 0, 4, 8 and so on. The split uses IDs alone. Every recording from a participant goes to the same partition. The [grouped shrinkage model](ADAPTIVE_GLUCOSE.md) fits its population ridge coefficients and tunes its three prior precisions using only the other participants. The tuning still performs inner study exclusions. Deployment repeats the same split across all four studies and uses 109 participants for fitting and 39 for calibration.

Calibration and test replay each recording in meal order. The prediction uses the pre-meal inputs and the state from previous meals whose two-hour outcome windows have finished. The state and running error reset for a new recording. In both sets, the calibration score or evaluation loss is computed from the current outcome only after the forecast is set. No test outcome contributes to the population fit, prior precision, or band quantile.

For the adaptive band, let `P` be the pre-meal inverse information matrix in residual-variance units, `x` the personal feature vector, `E` the sum of absolute errors on the `n` completed meals, and `m` the source tuning MAE. The scale is `sqrt(1 + xᵀPx) × (10 + E/m) / (10 + n)`. The leverage term adjusts for coefficient uncertainty at the new input. The error term favors the source scale when history is short. Estimate the 80th percentile of `abs(observed − forecast) / scale` from the independent calibration participants. The adaptive interval centers on the hierarchical estimate and uses that quantile times the pre-meal scale as its radius. The fixed version uses the same hierarchical point forecast and the calibration quantile of unscaled absolute errors. The simpler frozen ridge baseline uses the same population fit without personal updates and calibrates its own fixed radius.

Each calibration study receives equal weight, divided equally among its participants and then among a participant's meals. Test metrics average eligible meals within each person, then give eligible people in that study equal weight. The summary below gives the four studies equal weight. Coverage is the share of observed changes inside the reported bounds. Interval score is width plus ten times the distance outside the bounds, in mg/dL. A lower score rewards useful coverage at narrower width. The 80% quantile is empirical. Related meals within each participant, a single deterministic calibration split and cohort differences preclude a distribution-free coverage claim for a new setting.

## Results after one or more completed meals

| Target | Band | Coverage | Mean width (mg/dL) | Interval score (mg/dL) |
|---|---|---:|---:|---:|
| Two-hour mean | Frozen | 75.0% | 71.35 | 127.91 |
| Two-hour mean | Hierarchical fixed | 75.2% | 63.00 | 114.48 |
| Two-hour mean | Hierarchical adaptive | 78.1% | 65.31 | 101.09 |
| Sampled peak | Frozen | 75.5% | 91.79 | 154.91 |
| Sampled peak | Hierarchical fixed | 75.6% | 82.28 | 138.64 |
| Sampled peak | Hierarchical adaptive | 78.2% | 85.92 | 128.45 |

| Held-out cohort | Updated meals | Mean adaptive coverage | Mean width | Mean interval score | Peak adaptive coverage | Peak width | Peak interval score |
|---|---:|---:|---:|---:|---:|---:|---:|
| AZT1D | 2,573 | 70.2% | 66.08 | 115.43 | 71.5% | 80.98 | 139.94 |
| BUT-CGM | 1,897 | 92.7% | 56.25 | 63.18 | 88.8% | 79.70 | 93.56 |
| CGMacros | 1,315 | 82.8% | 63.32 | 90.41 | 79.0% | 86.31 | 128.86 |
| HUPA-UCM | 2,154 | 66.8% | 75.61 | 135.33 | 73.5% | 96.70 | 151.44 |

HUPA-UCM had the widest updated adaptive bands and the lowest mean-response coverage. The adaptive first-meal bands averaged 79.4% mean coverage and 85.3% peak coverage. Those results come from 153 recording starts and are more sensitive to individual predictions than the 7,939 updated-meal results. The calibration sample is small within each cohort. Participant meal counts are uneven, so the participant-disjoint split reserves a different share of meals in each study. See [CGM cohort and device provenance](SENSOR_PANEL.md) for recording and context differences.

## Reproduction

Run the study input preparation described in the [glucose validation](PERSONAL.md#reproduce-the-results) to build `data/build/sensor-panel/personal.tsv`. The following commands print the aggregate results and deployment model, respectively. Neither export includes individual records.

```sh
.lake/build/bin/nutriform personal hierarchy bands
.lake/build/bin/nutriform personal hierarchy calibrate
```

The [Lean implementation](../NutriForm/Validation/AdaptiveBands.lean) handles the participant split, calibration, held-out scoring and local replay.
