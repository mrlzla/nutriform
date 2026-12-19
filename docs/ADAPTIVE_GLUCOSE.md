# Hierarchical personalization for post-meal glucose

Learning separate shrinkage strengths for personal coefficient groups changed the equal-study mean-response MAE from **21.66 to 21.60 mg/dL** and the peak-response MAE from **28.48 to 28.59 mg/dL**. The four study exclusions give little evidence of a general improvement over the existing personalized slopes. The largest change was an increase of 0.58 mg/dL in peak-response MAE in BUT-CGM. [Prediction errors](hier-glucose.csv) · [Parameter search](hier-glucose-parameters.csv) · [Prediction bands](ADAPTIVE_BANDS.md)

## Study exclusions

The [personal glucose panel](PERSONAL.md#glucose-calibration-and-excluded-study-tests) has 8,092 eligible meals from 148 people in AZT1D, BUT-CGM, CGMacros and HUPA-UCM. The targets are the two-hour mean and sampled peak CGM glucose, each expressed as a change from the 30-minute pre-meal mean. The table covers 7,939 meals with at least one earlier completed glucose window in the same recording.

Each outer evaluation excludes one entire study from the population and prior fits. At test time, each recording starts at the source population estimate. A forecast uses the meal inputs and the previous completed windows in that recording. The new response can update the personal estimates after its 120-minute window closes. The code rejects overlapping windows. A separate recording starts a fresh personal state, and the same participant's recordings are grouped in scoring.

| Excluded study | People | Meals | Mean MAE, existing → grouped | Mean gain ± SE | Peak MAE, existing → grouped | Peak gain ± SE |
|---|---:|---:|---:|---:|---:|---:|
| AZT1D | 23 | 2,573 | 25.08 → 25.01 | +0.08 ± 0.10 | 30.34 → 30.45 | −0.12 ± 0.11 |
| BUT-CGM | 58 | 1,897 | 11.89 → 11.89 | 0.00 ± 0.00 | 19.24 → 19.81 | −0.58 ± 0.08 |
| CGMacros | 45 | 1,315 | 19.46 → 19.46 | 0.00 ± 0.00 | 28.66 → 28.66 | 0.00 ± 0.00 |
| HUPA-UCM | 22 | 2,154 | 30.23 → 30.05 | +0.18 ± 0.28 | 35.68 → 35.42 | +0.26 ± 0.29 |
| **Equal study weight** | | | **21.66 → 21.60** | **+0.06** | **28.48 → 28.59** | **−0.11** |

All errors and gains are in mg/dL. A positive gain favors grouped shrinkage. Meals contribute equally within each participant and participants equally within a study. The SE uses the sample standard deviation of paired participant gains divided by the square root of the number of people. It reflects variation among the tested participants conditional on the fitted models. The existing model is the [source-tuned personalized slope forecast](../NutriForm/Validation/PersonalTransfer.lean) with the same population fits and study exclusions. Models coincide in three of the eight target-by-study comparisons. Equal-study error was higher with grouped shrinkage for both targets in the one-to-three and four-to-nine earlier meal ranges.

## What the source studies identify

The population component is the same ridge fit used in the existing model, with the pre-meal glucose mean, recent glucose trend and log-transformed carbohydrate dose as covariates. It gives equal weight to source studies and to participants within each study. A personal recording's coefficients are centered on this source prediction. Their diagonal prior has three variance components proportional to the reciprocals of the three separately selected precisions.

| Personal coefficients | Candidate precisions |
|---|---|
| Intercept adjustment | 1, 3, 15 |
| Pre-meal glucose, trend and centered log-carbohydrate slopes | 1, 3, 15, 75 |
| Clock-time sine and cosine, recent activity, previous sleep and recorded bolus slopes | 3, 15, 75 |

The personal forecast adds $x^\mathsf{T}\theta$ to the population estimate, with $x$ the existing standardized personal features. A missing context measurement contributes zero on its coordinate. Each completed outcome updates the posterior mean $\theta$ and normalized covariance $P$ using the [existing recursive solver](../NutriForm/Validation/PersonalGlucose.lean). With no time decay, the posterior mean equals the group-penalized ridge fit to all the earlier personal residuals. The precision values set relative shrinkage in units of observation noise. Coefficients and shrinkage strengths have a predictive interpretation tied to the feature scaling and source cohorts.

For each target and outer exclusion, all 36 precision triples compete on the remaining three studies. Within that search, each source study is held out in turn. Its population fit uses only the other two source studies. Predictions on that inner study use the same forecast-before-update procedure. Selection minimizes the equal-study mean of participant-weighted MAE on updated meals. The chosen rule is applied with the population coefficients fitted across the three source studies. The parameter ledger also includes a four-study source search under the `deployment` label.

The outer folds selected intercept precisions of 1 or 3, core precisions of 3 or 15, and context precision of 15 in seven of eight comparisons. The runner-up source MAE was just 0.01–0.16 mg/dL above the best across these fits. In every comparison this gap was below one paired SE across the three inner study losses. Re-ranking the saved scores after dropping one inner study changed the winner in every outer comparison for at least one dropped study. The parameter ledger reports the source scores and paired study-level gap SEs for all candidates. These are selection sensitivity diagnostics based on three studies that share parts of their training sets. They measure neither sampling uncertainty of the variances nor expected accuracy in a fifth cohort.

## Reproduce

From the repository root, prepare the four studies as described in the [personal glucose reproduction steps](PERSONAL.md#reproduce-the-results). The Lean commands read the ignored prepared panel and print aggregate results.

```sh
lake build nutriform
.lake/build/bin/nutriform personal hierarchy glucose
.lake/build/bin/nutriform personal hierarchy glucose-parameters
```

[Lean implementation](../NutriForm/Validation/AdaptiveGlucose.lean) · [Excluded-study scores](hier-glucose.csv) · [Source-fold candidate scores](hier-glucose-parameters.csv)
