# Hierarchical forecasts of daily energy intake

Estimating separate person, diet-period and day variation from an independent ward trial improved next-day intake forecasts over the frozen food model in both trials. The running mean from the current diet period had the lowest mean absolute error in both. The nominal 90% intervals covered 90% and 87% of observed days after the model had intake history. Coverage was lower at entry and when participants switched diets.

## Trial separation and forecast timing

UPF compared ultra-processed and unprocessed diets in 20 adults with 560 measured ward days. LCLF compared ketogenic and low-fat diets. The released LCLF archive used here contains 16 adults and 447 measured ward days. Both trials switched diets after day 14. Each fold fits population coefficients and variance components on one trial, then evaluates on the entire other trial. The trial archives, roster checks and intake preprocessing are shared with the earlier forecasts. [Personal intake](PERSONAL_INTAKE.md)

The outcome is total intake in kcal/day. The population prediction uses entry resting energy expenditure, period, day within period and the previous day's recorded intake and composition from the same period. Each test participant starts with a fresh history. After forecasting, the model adds the intake residual to that participant's current-period summary on days with measured intake. The shared person estimate can carry across the diet switch. The second-period offset starts at its source prior and learns from observations in the second period. [Lean implementation](../NutriForm/Validation/AdaptiveIntake.lean)

## Parameters estimated on the source trial

The model extends the frozen ridge food prediction with a shared person intercept and a person-by-period intercept. It uses zero-mean Gaussian distributions with respective variances \(v_P\), \(v_T\) and \(v_D\) for person, person-by-period and day residuals. After fitting the ridge coefficients, the pooled variance within person and period estimates \(v_D\). The sample covariance of paired period mean residuals estimates \(v_P\). The average variance of period mean residuals, after subtracting the shared person variance and the expected sampling variance \(v_D/n\), estimates \(v_T\). Negative moment estimates are set to zero.

| Source trial | Person SD | Person-by-period SD | Day SD |
| --- | ---: | ---: | ---: |
| UPF | 127.4 [108.4, 145.7] | 114.8 [85.6, 138.8] | 455.8 [435.9, 465.2] |
| LCLF | 169.8 [165.7, 181.7] | 0.0 [0.0, 0.0] | 452.9 [421.5, 463.8] |

Standard deviations are in kcal/day. Brackets give the minimum and maximum from refitting both coefficients and variances after dropping each source participant in turn. These ranges measure sensitivity to individual source participants. The LCLF estimate lands at the zero boundary in every refit, so that fit uses one shared adjustment across both periods. Variance components describe residual dependence after conditioning on the lagged food variables. The population coefficients use the feature scales in the [original food model](PERSONAL_INTAKE.md). [Source parameter CSV](hier-intake-parameters.csv)

## Whole-trial evaluation

Rows here include every day with at least one earlier observed intake. Errors and coverage average days within person and then average people. The score margins are the mean paired differences in participant MAE, with positive values favoring the hierarchical forecast. The standard errors describe variation across held-out participants conditional on each source fit.

| Excluded trial | People / days | Hierarchical MAE | Frozen food MAE | Online food MAE | Running-period MAE | Gain vs running period (SE) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| LCLF | 16 / 431 | 389.70 | 509.77 | 365.46 | 313.84 | −75.86 (14.13) |
| UPF | 20 / 540 | 376.56 | 388.99 | 368.02 | 333.50 | −43.06 (10.13) |

The gain versus frozen food was 120.07 kcal/day (SE 23.92) in LCLF and 12.43 (SE 7.27) in UPF. The online food model, which adapts the intercept and lagged food coefficients, had lower errors by 24.24 (SE 5.82) and 8.54 (SE 2.66), respectively. The running-period comparator uses earlier intake in the same period when available and all earlier intake at the switch. [Held-out scores and window breakdowns](hier-intake-scores.csv)

The predictive interval uses the posterior variance of the shared person and current-period offsets, including their covariance, plus the residual variance of a new day. It conditions on the fitted source parameters and treats the daily residuals as independent given both offsets and the observed predictors. The 90% interval score is its width plus 20 times the distance outside the interval when the observation falls beyond either bound. Lower scores reward narrower intervals and penalize misses.

| Excluded trial | Updated coverage (SE) | Mean updated width, kcal/day | Mean updated interval score | Entry coverage | Switch-day coverage |
| --- | ---: | ---: | ---: | ---: | ---: |
| LCLF | 89.8% (2.4 pp) | 1553 | 2178 | 50% | 50% |
| UPF | 86.7% (2.1 pp) | 1531 | 2077 | 70% | 60% |

The entry and switch rows each use one day per participant. Their weak coverage limits how much the intervals can be relied on when intake history is absent or participants start a new diet. This transfer test covers the two ward archives and their recorded predictors. [Held-out scores](hier-intake-scores.csv)

The [verified intake replay](ESTIMATOR_CHECKS.md#online-intake-replay) checks posterior center and SD given the fitted variance components and the accumulated history. It runs separately from the scoring report.

## Reproduce

From the NutriForm repository root, prepare the archived data and run the two reports. Both CSVs contain only trial-level aggregates.

```sh
python3 -B scripts/prepare_personal_intake.py
lake exe nutriform personal hierarchy intake > docs/hier-intake-scores.csv
lake exe nutriform personal hierarchy intake-parameters > docs/hier-intake-parameters.csv
```
