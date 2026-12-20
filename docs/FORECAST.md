# How well does arterial uncertainty transfer?

[Numerical checks and limits](ESTIMATOR_CHECKS.md) cover the calcium score and endpoints, tissue profiles, lesion risk and event-ranking calculations.

**Keep model comparison enabled. Use a separate local calibration sample before relying on interval widths.** A simple blend reduced one-year coronary calcium volume error against the tuned growth model in both excluded cohorts. A proportional rule still did better in NOCTx. Intervals trained in one population missed their 90% target in the other, in opposite directions. The event analysis did not establish a meaningful gain in cardiovascular prediction. The engine's simulation defaults are unchanged.

[Point results](uncertainty-points.csv) · [External intervals](uncertainty-intervals.csv) · [Local recalibration](uncertainty-adapt.csv) · [Tissue tests](uncertainty-tissue.txt) · [Binary findings](uncertainty-lesions.txt) · [Tracer and clot](uncertainty-turnover.txt) · [Event ranking](uncertainty-events.txt)

## Tests and units

Each CT model learns from a single cohort's one-year pairs. The opposite cohort supplies test outcomes. Neither the held-out observations nor whichever method won on those observations sets the ensemble weights. The cohorts were already studied in [earlier work](KINETICS.md). These are retrospective comparisons. The additional local recalibration analysis was motivated by the observed failure of interval transfer and needs independent replication.

[NOCTx](https://doi.org/10.1371/journal.pone.0244639) followed dialysis and transplant patients. Its reader reviewed serial scans together to harmonize segments. [Gong et al.](https://doi.org/10.1186/s12916-024-03261-x) studied advanced lung cancer, with a different CT protocol. Its imaging subset required positive baseline calcium and scans through month 12, including for three- and six-month evaluation. Timing is nominal. Population, acquisition and selection differences matter. No patient IDs or individual forecasts appear in the exports.

### Average predictions, then evaluate them

The [point comparison](../NutriForm/Validation/CalciumUncertainty.lean) averages predictions in native measurement units. The exponent changes the units of the growth rate, so averaging rates would be inappropriate. The *near* estimate averages curves within 5% of the lowest training MAE. The *all powers* estimate averages all 21 fitted curves equally. The *blend* averages the original square-root, original proportional and training-selected power predictions equally. Other comparators include no change and both fixed powers refit to the same absolute-error objective. The fitted constant-growth model uses the lower median to resolve ties.

| Excluded CT volume | n | Root | Proportional | Tuned power | Near | All powers | Blend |
|---|---:|---:|---:|---:|---:|---:|---:|
| Gong, 3 months | 246 | 20.06 | 20.62 | 20.32 | 20.26 | 19.92 | 20.23 |
| Gong, 6 months | 246 | 22.44 | 22.15 | 22.17 | 22.07 | 22.16 | 21.96 |
| Gong, 1 year | 246 | 26.24 | 25.51 | 25.23 | 24.68 | 25.58 | **24.08** |
| NOCTx, 1 year | 113 | 83.52 | **74.26** | 78.76 | 77.68 | 81.65 | 77.20 |
| NOCTx, 2 years | 88 | 71.46 | 96.00 | 85.81 | 80.70 | **71.03** | 78.49 |
| NOCTx, 3 years | 72 | **89.57** | 130.30 | 121.61 | 114.23 | 94.70 | 110.95 |

Each cell is mean absolute error in CT volume units, lower is better. Bold highlights comparisons among the columns shown, with the one-year transfers as the primary checks. The refitted proportional rule achieved 74.08 at one year in NOCTx. For the distinct Agatston endpoint, blending changed one-year MAE from 31.68 to 29.83 in Gong and 103.80 to 103.05 in NOCTx.

The volume blend reduced one-year error by 1.15 in Gong (paired bootstrap 95% interval 0.48 to 1.84) and 1.56 in NOCTx (−0.50 to 3.76). Bounds use the 25th and 975th ordered means from 1,000 resamples of participant-level paired loss differences with a frozen fit. This measures test-sample variability conditional on the fitted rules. It omits training uncertainty, systematic bias and multiplicity. Holdouts, measurements and time horizons overlap.

**Follow-up selection changes the comparison.** On the same 70 NOCTx people with all three scans, one-year MAE was 58.99 for root, 62.32 for refitted proportional and 60.30 for the blend. The root rule was also ahead of the blend at years two and three on these people. In 23 participants starting at zero, no change had one-year error 1.73 versus 1.96 for the blend. The Gong cohort has no zero baselines. The positive-only comparison restricts both training and test populations to positive starts. It still favored the proportional rule over the blend in NOCTx. No horizon comparison treats repeat visits as independent replications.

## Intervals need outcome data

**Model spread missed most of the variation across people.** At one year the raw range of near-best curves covered 6.5% of outcomes in Gong and 30.1% in NOCTx. These ranges describe the fitted curves. They have no nominal probability.

For [split-conformal calibration](https://arxiv.org/abs/1604.04173), reserve one third of the source participants before fitting any rates or selecting curves. Compute absolute prediction errors on these reserved participants. For scaled intervals divide each error by `sqrt(1 + baseline)`. Use the one-based order statistic `ceil(0.9 × (m+1))` from the `m` calibration scores. At prediction, multiply this cutoff by the corresponding baseline scale, expand around the point forecast and bound the lower end at zero. The [implementation](../NutriForm/Validation/Prediction.lean) refuses an unavailable finite cutoff. The constant option uses unit scale. A third option expands the entire near-curve envelope by its calibrated miss distance.

This design targets marginal 90% coverage under exchangeability. [Distribution shift](https://arxiv.org/abs/1904.06019) can invalidate that guarantee between these cohorts. Only one-year intervals were evaluated. There is no empirical basis here for scaling the residual width to three years. The [interval score](https://arxiv.org/abs/2005.12881) equals width plus 20 times distance outside the interval. Lower scores reward narrower intervals while penalizing misses.

### External transfer with the source cutoff

First split, baseline-scaled volume blend. These point models have smaller fitting sets than the full-data point comparison.

| Fit → test | Fit / calibrate | Covered | Misses below / above | Mean width | Interval score |
|---|---:|---:|---:|---:|---:|
| NOCTx → Gong | 76 / 37 | 246/246 (100%) | 0 / 0 | 288.47 | 288.47 |
| Gong → NOCTx | 164 / 82 | 74/113 (65.5%) | 17 / 22 | 106.25 | 891.94 |

Across ten overlapping source splits the blend's coverage ranged from 99.2–100% in Gong and 63.7–68.1% in NOCTx. More coverage alone can reflect needlessly wide intervals. These repeated splits are a sensitivity analysis.

### Secondary experiment using a local cutoff

Freeze the source model, reserve one third of the destination participants for a second cutoff, and apply both cutoffs to exactly the same remaining people. The local sample never enters point fitting. This step uses destination outcomes and measures adaptation separately from pure external transfer.

| Local cohort | Local calibration / test | Coverage, source → local | Width, source → local | Interval score, source → local |
|---|---:|---:|---:|---:|
| Gong | 82 / 164 | 100% → 90.9% | 283.87 → 78.92 | 283.87 → 132.61 |
| NOCTx | 37 / 76 | 67.1% → 94.7% | 106.74 → 417.22 | 565.22 → 457.12 |

These are first-split results. Paired score improvements were 151.26 (conditional SE 21.54) and 108.10 (111.62). Local calibration lowered the score in 10 of 10 Gong splits and 9 of 10 NOCTx splits. Median local coverage was 88.7% and 94.7%, respectively. NOCTx required much wider intervals and local coverage ranged from 88.2% to 100%. The result supports checking calibration on the intended population. It does not establish a reliable individual clinical interval.

The deterministic Fisher–Yates splits use Park–Miller states with seeds 624, 1031, 2027, 3041, 4001, 5021, 6011, 7043, 8039 and 9059 in source-file order. Local splits add 10,000. The first is the display split. Every model sees the same fitting, calibration and evaluation people for a comparison.

## What changed for the six mechanisms?

### 1. Retention and clearance

The [tracer sensitivity](../NutriForm/Validation/TurnoverUncertainty.lean) reuses the [carotid tracer sources](KINETICS.md). The [Nielsen](https://pubmed.ncbi.nlm.nih.gov/9157954/) external mean is 0.405 µL/h/cm² in four patients. The elevated-tissue range 0.848–1.180 misses even allowing for different nonnegative plasma tracer histories. The nonelevated range 0.372–0.550 includes it. Equal weighting of the two flat-input scenarios predicts 0.730, with no verified external tissue mixture to justify those weights. Both comparisons reuse one measurement. No inference to long-term coronary retention follows.

### 2–4. Lipid material, inflammation and cap

[Per-arm predictions](uncertainty-tissue.csv) preserve the [study assignments and measurement limitations](KINETICS.md). For each speed, refit the observation scale on the training studies. Average uniformly across the nine log-spaced speeds or across speeds within 5% of the best training MSE. Scores give each excluded study equal total weight across arm-visits. The 17-speed sensitivity keeps 24 steps per year to isolate the grid change.

| Excluded outcome | Training mean | Fixed | Selected | Near | Full grid |
|---|---:|---:|---:|---:|---:|
| Maximum lipid arc, degrees | 17.48 | 15.53 | 15.25 | 15.18 | 12.93 |
| Minimum cap, µm | 27.40 | 44.12 | 43.86 | 44.07 | 44.07 |
| Macrophage arc in COLOCT, degrees | 9.52 | 2.42 | 2.23 | 2.23 | 2.36 |
| Macrophage arc in PACMAN-AMI, degrees | 9.52 | 3.26 | 3.19 | 3.20 | 3.18 |

The lipid-arc gain came mainly from HUYGENS. Every candidate predicted the wrong direction for both three-week ESCORT arms. Agreement across the grid is insufficient evidence of biological direction. For minimum cap, excluding EASY-FIT from training raised full-grid MAE to 122.99 µm. The exploratory envelope in the report uses training-study deletion and the largest omitted-study residual. There are only three training studies for arc or cap and one for macrophage extent. Such an envelope cannot substantiate 90% predictive coverage.

#### How much of the observed variation do the rates explain?

![Rate sensitivity compared with observed plaque changes](tissue-ranges.svg)

[Plot script](../scripts/tissue_ranges.py) · [Both speed grids and observations](uncertainty-tissue.csv) · [Lean rate definitions](../NutriForm/Validation/TissueKinetics.lean)

For each tissue, multiply linked production and removal rates together by powers of two from 1/16 to 16. Refit the measurement scale on training studies at each speed. The darker bar keeps only speeds whose training mean squared error is within 5% of the minimum. The wider sensitivity test runs from 1/256 to 256. These choices preserve a reference equilibrium. They do not measure physiological rate distributions.

| Observed arm-visits inside the range | Near-best speeds | All nine speeds | All 17 speeds |
|---|---:|---:|---:|
| Maximum lipid arc | 1/6 | 3/6 | 3/6 |
| Minimum cap thickness | 0/12 | 0/12 | 0/12 |
| Macrophage arc | 0/4 | 0/4 | 0/4 |

All nine cap speeds were near the training optimum. In the PACMAN-AMI alirocumab arm they predicted a gain of 129.45 to 135.90 µm against 62.67 µm observed. Varying this speed alone cannot explain the difference. The bars omit measurement noise, uncertainty in exposure, independent changes in production versus removal and model misspecification. Counts describe repeated arm-visits and have no nominal probability target. No event hazard is inferred from these forecasts.

### 5. Calcification

The reciprocal participant-level results above are the strongest matched-endpoint tests. A small reduction in average error did not fix the transfer of individual uncertainty. No study-specific fitted exponent was installed as a universal rate.

### 6. Rupture, thrombosis and sparse lesion findings

For a compatible remaining fraction `f` at the calibration visit and elapsed time `t` in multiples of that visit, the alternative trajectories use `a + (1−a) × ((f−a)/(1−a))^t`. Choose `a` equal to 0%, 25%, 50%, 75% or 90% of `f`. These biological assumptions share the exact same training endpoint. The equally weighted scenarios predicted 34.9% rupture resolution versus 31.5% under zero residual. The observed proportions were 28.6% in Hong and 51.2% in Kakizaki. Averaging improved only the second comparison.

For thrombus volume the alternatives were fitted to [EROSION](https://pubmed.ncbi.nlm.nih.gov/29246916/) first-month means or medians. Averaging reduced absolute error from 4.01 to 3.50 mm³ in [Amabile](https://pubmed.ncbi.nlm.nih.gov/25428947/) and 5.67 to 4.75 in the [ARISE](https://pmc.ncbi.nlm.nih.gov/articles/PMC12887225/) add-on arm, while worsening the control from 1.81 to 2.65. All three external observations were outside their respective scenario ranges. The year-one EROSION results are same-cohort temporal checks.

The [Okabe analysis](https://doi.org/10.1371/journal.pone.0280383.s001) excludes each participant and all their lesions together. Within each baseline state a Beta(½,½) prior receives one fractional Bernoulli trial per training participant, according to their fraction of lesions positive at six months. This is a working likelihood. Its SD describes marginal risk uncertainty under that assumption. It does not model every within-person correlation. The observed-transition rule falls back to the training marginal when no matching state remains, and the Bayesian rule returns its prior mean there.

| Target | Eligible lesions / people | Empirical transition Brier | Posterior mean Brier |
|---|---:|---:|---:|
| Macrophage presence | 39 / 23 | 0.09149 | 0.08849 |
| New rupture | 38 / 23 | 0.05072 | 0.05099 |
| New thrombus | 32 / 19 | 0.04389 | 0.04436 |

Lower is better. Three new ruptures and two new thrombi provide little precision. One lesion had rupture at baseline. Its holdout has no positive-state training support. The apparent overall rupture improvement depends on this fallback, while the onset-only comparison worsened.

## Do progression models predict later cardiovascular events?

The [Beijing workbook](https://doi.org/10.1371/journal.pmed.1005265.s004) provides calcium progression (815 people) and carotid plaque progression (781) plus a separate pooled InterASIA/ChinaMUCA event sheet. For each endpoint, average the four [existing progression models](ARTERY.md) in probability space, including the coupled simulation. Use out-of-fold predictions for internal evaluation. Refit on Beijing and rank the external cohort using those scores. No event outcomes enter the fitting. External concordance uses the 1,391-person random subcohort with 65 events. Participant jackknife SEs delete all comparable pairs involving a person on either side while keeping model fits frozen.

| Training endpoint | Internal AUC, two markers → average | External C, two markers → average | Paired ΔC (SE) |
|---|---:|---:|---:|
| Coronary calcium | 0.5622 → 0.5610 | 0.4525 → 0.4550 | +0.00242 (0.00414) |
| Carotid plaque | 0.5594 → 0.5554 | 0.4605 → 0.4607 | +0.00016 (0.00164) |

The two-marker predictor uses small dense LDL and CRP. The clinical endpoint differs from progression. The alternate [risk-set analysis](uncertainty-events.txt) adds 444 sampled cases only as cases and gives different absolute concordances. Neither design establishes useful gains or validates an individual event probability.

## Reproduction

The data files, hashes and dependencies are in [the public-data instructions](ARTERY.md). The standalone report opens locally at `data/build/uncertainty.html`. It reads aggregate exports only.

```sh
lake build
lake test
python3 -B scripts/prepare_artery.py
for panel in points intervals adapt; do
  .lake/build/bin/nutriform diet validate uncertainty "$panel" > "docs/uncertainty-$panel.csv"
done
for panel in tissue turnover lesions events; do
  .lake/build/bin/nutriform diet validate uncertainty "$panel" > "docs/uncertainty-$panel.txt"
done
.lake/build/bin/nutriform diet validate uncertainty tissue-csv > docs/uncertainty-tissue.csv
python3 -B scripts/uncertainty_report.py
python3 -B -m unittest discover -s scripts
```

The [independent numerical tests](../scripts/test_prediction.py) check the primary CT forecasts, calibration quantiles, width, coverage, interval scores and exact reproduction of the release files. All intervals and fitted weights are calculated in Lean. No data are published at participant level.
