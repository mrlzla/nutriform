# Numerical guarantees and external tests

A successful certificate answers a numerical question about the supplied records. An excluded-study test asks whether the fitted model worked in a different population. These questions can have different answers. For example, the first 90% volume interval split covered 246 of 246 Gong observations but only 74 of 113 NOCTx observations in reverse. Both computations passed the numerical checks. [Study design, ten splits and recalibration](FORECAST.md)

## What is checked

| Executable path | Guarantee upon success | Scope of the reference calculation |
|---|---|---|
| [Prediction intervals](../NutriForm/Validation/PredictionProofs.lean) | The training and calibration subsets are disjoint, with no duplicate or out-of-range index. The selected 90% cutoff uses rank ⌈0.9(m+1)⌉ and requires at least nine calibration scores. | Coverage, mean width and mean interval score are checked to 10⁻⁸ against rational arithmetic on decoded endpoints and outcomes. |
| [Calcium growth](../NutriForm/Validation/CalciumKineticsProofs.lean) and [intervals](../NutriForm/Validation/CalciumProofs.lean) | The integrated equation at each checked power is evaluated within 10⁻⁸. Calibration scores and expanded endpoints have the same absolute tolerance. The 1,000-draw bootstrap extracts ranks 25 and 975. | The rate and inputs are already fitted or observed. Endpoint verification starts from the deployed initial band and cutoff. Bootstrap rank selection does not imply a confidence level in a new population. |
| [Tissue profiles](../NutriForm/Validation/TissueFitProofs.lean) | Each nonnegative scale and minimized loss is checked to 10⁻⁸ against its study-weighted quadratic. Profile selection uses the exact minimum among the supplied fits. | Conditional on numerical signals, changes and weights. The exact comparison does not certify differential-equation discretization or optimality between speeds. |
| [OCT transitions](../NutriForm/Validation/LesionTransitionProofs.lean) | Appearance and disappearance rates are nonnegative and within 10⁻⁸ per year of the real inverse. Invalid horizons and nonpositive second eigenvalues are rejected. | Conditional on the supplied transition probabilities. |
| [Lesion risks](../NutriForm/Validation/LesionRiskProofs.lean) | Posterior mean and standard deviation are checked to 10⁻¹⁰ against the fractional Jeffreys calculation. | Participants receive equal weight within starting state. An empty state retains the prior. |
| [Event ranking](../NutriForm/Validation/EventUncertainty.lean) | Logistic fits and individual scores use the [logistic checks](NONLINEAR.md). Comparable pairs use integer half-points. Full and deleted ratios and the [jackknife standard error](../NutriForm/Validation/EstimateProofs.lean) are checked to 10⁻¹⁰. | Ratio checks start at the counted pairs. The standard error check starts with decoded leave-one-out estimates, conditional on fitted models. Ranking remains sensitive to ties. |
| [Turnover](../NutriForm/Validation/TurnoverProofs.lean) | The remaining fraction is within 10⁻⁸ of the real constant-source equation, including the fractional power. | A numerical logarithm proposes a decay interval. Rational exponential bounds verify its endpoints. This does not identify a biological clearance rate. |
| [Meal order](../NutriForm/Validation/MealSequenceProofs.lean) | A successful fit minimizes the weighted cross-multiplied arm-ratio loss over real coefficients. The pooled fit constrains both coefficients to agree. | [The scoring path](../NutriForm/Validation/MealSequence.lean) checks matched time windows and excludes the test study. Test MAE is a separate quantity. |
| [Glucose personalization](../NutriForm/Validation/StudySelectionProofs.lean) | The offset, personal adjustment and grouped-prior searches minimize exact means of the supplied per-study losses. Each mean used for selection must agree with the numerical mean within 10⁻¹⁰. | Every candidate must have one finite, nonnegative score per expected study. The theorem begins after the per-study losses have been calculated. |
| [Recursive glucose update](../NutriForm/Validation/GlucoseUpdateProofs.lean) | Every returned adjustment and covariance entry is within a relative 10⁻⁹ of the exact Sherman–Morrison step from the decoded state. The exact step keeps the covariance equal to the inverse of the updated information matrix, so without decay the recursion equals the batch ridge fit. | Starts at the decoded binary64 state of each update. Decay between meals, the population forecast and interval coverage are outside the proof. |
| [Mortality recalibration](../NutriForm/Validation/LongRiskProofs.lean) | The intercept adjustment leaves slopes bit-identical and brings the weighted mean sigmoid within 10⁻⁸ of the intermediate cohort's weighted event rate. | The bound concerns mean calibration on the 2003–06 cycles. It is not a bound on the fitted intercept or on later individual outcomes. |

## Recursive glucose updates

`nutriform personal update-certificates` refits the population model without each sensor study, replays that study with the selected rule and checks every update. All selected rules run without decay, so the batch equality applies.

| Target | Held-out updates | Largest relative gap |
|---|---:|---:|
| Mean rise | 8,092 | 2.361 × 10⁻¹⁵ |
| Peak rise | 8,092 | 2.144 × 10⁻¹⁵ |

[Per study](glucose-update-certificates.csv). The tolerance is 10⁻⁹.

## Online intake replay

The two audit commands use the same state transitions as the ordinary reports. These more expensive numerical checks are opt-in at the command line and included in the prepared-data test suite. Each model trains on the opposite ward trial.

| Excluded trial | Measured days | Audited linear systems | Largest coefficient bound | Largest posterior center bound | Largest posterior SD bound |
|---|---:|---:|---:|---:|---:|
| LCLF | 447 | 894 | 5.07274 × 10⁻¹³ | 4.67701 × 10⁻¹³ | 7.8300 × 10⁻¹⁴ |
| UPF | 560 | 1,120 | 3.67095 × 10⁻¹³ | 4.35833 × 10⁻¹³ | 6.4254 × 10⁻¹⁴ |

The [online proof](../NutriForm/Validation/PersonalIntakeProofs.lean) checks the two Cholesky solves after each measured update, reconstructing the symmetric matrix from its lower triangle. The reference is the exact solution for that accumulated binary64 system. The [hierarchical proof](../NutriForm/Validation/AdaptiveIntakeProofs.lean) checks the posterior center and SD in kcal/day given the fitted variance components, residual summaries and frozen forecast. The acceptance limit is 10⁻⁸ for each value. The numbers in the table are the tighter bounds observed on this run. [Online coefficients](personal-intake-certificates.csv) · [Hierarchical forecasts](hier-intake-certificates.csv)

## What happened on excluded data?

- The CT checks reproduced [288 point comparisons](uncertainty-points.csv), [1,520 interval rows](uncertainty-intervals.csv) and [760 local recalibration rows](uncertainty-adapt.csv). Repeated seeds evaluate overlapping people.
- In the [ward transfer](ADAPTIVE_INTAKE.md), updated nominal 90% coverage was 89.8% in LCLF and 86.7% in UPF. Entry coverage was only 50% and 70%.
- The [mortality model](long-risk.csv) used 10,693 NHANES III observations and 5,860 intermediate observations. On 7,874 later observations at 96 months and 3,861 at 120 months, recalibration reduced Brier loss per thousand from 15.862 to 15.186 and from 22.906 to 21.873. AUC was unchanged, as expected for an intercept shift.
- The [external event test](uncertainty-events.txt) and [lesion holdouts](uncertainty-lesions.txt) reproduced the aggregate outputs. These endpoints and cohorts differ. A progression model score is not a calibrated event probability.

## Reproduction and limits

With the [local panels prepared](README.md#reproduce-a-subset), run the following from the checkout root.

```sh
nf=.lake/build/bin/nutriform
"$nf" personal intake-certificates
"$nf" personal hierarchy intake-certificates
"$nf" diet validate long-risk
"$nf" diet validate uncertainty intervals
"$nf" diet validate uncertainty events
make check-data
```

Formal coverage remains partial. The certificates do not cover the original measurements, every floating-point operation used to form features or accumulate sufficient statistics, every inner regression, all choices of model or threshold, or every reported aggregate and confidence interval. The raw logistic solver also has separate uses such as oil-context odds estimates. The proofs do not establish clinical accuracy, absence of confounding, or causality. Exact checks add runtime, especially for large cross-validation and delete-person analyses.
