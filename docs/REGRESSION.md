# How close are the fitted coefficients to the optimum?

[Nonlinear models and further ridge checks](NONLINEAR.md) have a separate report with their own objectives and limits.

The [mediation](MEDIATION.md) and [personal glucose](PERSONAL.md) models now check the numerical accuracy of selected regressions each time they fit. **All 1,346 coefficients in the two published tables passed the absolute error limit of 10⁻⁸.** The largest bound was 7.851830 × 10⁻¹². The limit is a numerical acceptance criterion in each coefficient's own units. It has no clinical interpretation.

| Published fits | Regressions | Coefficients | Largest absolute bound |
|---|---:|---:|---:|
| [Sequential mediation](regression-certificates.csv) across six studies | 282 | 1,306 | 2.444813 × 10⁻¹² |
| [Glucose population models](glucose-regression-certificates.csv) across four study exclusions and deployment | 10 | 40 | 7.851830 × 10⁻¹² |

These numbers bound how far the computer's answer lies from the unique optimum for **the particular model and numerical inputs supplied**. They say nothing about sampling uncertainty, whether a mediator is causal or how well future observations will be predicted. The [excluded-study results](MEDIATION.md#what-held-up-in-excluded-studies) remain unchanged. The verification step rejects a failed fit without replacing its coefficients.

## What Lean proves

Write $b$ for a candidate regression vector and $b^*$ for the unique real minimizer of the stated objective. Each successful check establishes, for every coefficient $j$,

$$
|b_j-b^*_j| \leq \frac{\mathrm{error\_1e18}_j}{10^{18}} \leq 10^{-8}.
$$

1. The [checker](../NutriForm/Validation/RegressionCheck.lean) reads the supplied binary64 values as exact rationals. It checks every entry, rejects nonfinite inputs and checks that the array dimensions agree.
2. The numerical fit uses the existing QR or Cholesky solver. A separate [rational elimination routine](../NutriForm/Validation/RegressionWitness.lean) proposes an inverse of the normal matrix. The checker verifies the left inverse and the normal equations exactly. An incorrect proposal cannot authorize a coefficient.
3. For ordinary least squares the objective is $\sum_i (x_i^\mathsf{T}b-y_i)^2$. [The optimality theorem](../NutriForm/Validation/RegressionOptimality.lean) proves that the difference in loss from the optimum is a sum of squares. The certified left inverse rules out a second solution with equal loss.
4. For glucose the objective is $\sum_i w_i(x_i^\mathsf{T}b-y_i)^2 + 10\sum_{j>0}b_j^2$. The positive weights are the normalized case weights used by the fitter. The first column is a constant one, and its coefficient is unpenalized. [RidgeOptimality](../NutriForm/Validation/RidgeOptimality.lean) handles the weighted and penalty terms in the proof.
5. The checker rounds each absolute error upwards in units of 10⁻¹⁸, then checks the signed inequalities against that bound. The [ordinary](../NutriForm/Validation/RegressionProofs.lean) and [ridge](../NutriForm/Validation/RidgeProofs.lean) proofs connect successful returns to the real objectives. The proof is conditional on success. A rejected fit does not imply that the underlying study is invalid.

The proof starts at the decoded binary64 design, response, weights and coefficients. It excludes measurement and transcription errors, upstream rounding of logs and weight normalization, the runtime's bit conversion, file serialization, and correctness of the compiler and hardware. It does not assert that floating-point QR or Cholesky always succeeds or that the problem is well conditioned.

## Which fits are covered?

**Mediation.** Each of the 94 [registered paths](../data/curated/studies/mediation-paths.tsv) contributes three regressions. The first two regress the mediator and log outcome change on baseline covariates and assignment. The third includes the measured mediator. The implementation reconstructs the third vector as $(b_{\rm reduced}-\beta b_{\rm mediator},\beta)$ and checks it against the full design. This checks the fitted mediator slope even though the numerical code estimates it through residuals. The [fit theorem](../NutriForm/Validation/MediationRegressionProofs.lean) covers all three vectors.

The usual sequential and joint commands also verify their leave-one-out refits. Source fits and early target regressions in the transport and bridge commands use the same checks. The published counts and maxima above cover the 94 full sequential paths only. Separate ward, surgery and nonlinear models do not inherit this guarantee.

**Glucose.** The [sensor registry](../data/curated/studies/sensor-studies.tsv) covers AZT1D, BUT-CGM, CGMacros and HUPA-UCM. Each of the mean and peak targets has four fits excluding one study and a deployment fit using all 8,092 meals. The table contains the intercept, scaled pre-meal level, scaled trend and log-carbohydrate coefficient, in that order. The largest bound was for the peak intercept with CGMacros excluded.

[MealHistory.certifiedFit](../NutriForm/Validation/MealHistory.lean) checks the outer population coefficients used by the personal and hierarchical glucose fits. The table covers the standard full-panel exclusions and pooled deployment. The checks do not certify every inner tuning fold, the recursive personal updates, interval coverage or a final glucose forecast. [Packaged coefficients](../data/curated/studies/personal-glucose.tsv) are rounded to six decimals. The tests separately compare those printed values with the deployment fits to within 0.0000005. The much smaller certified errors apply before that rounding.

## Reproduce the results

Use the [build instructions](../README.md#build-and-reproduce) and the pinned dependencies. The preparation targets fetch external data when the local archives are absent. They require several gigabytes of free space. On an already prepared checkout, start with the check targets.

```sh
make prepare-mediation
make prepare-glucose
make check-mediation
make check-glucose

mkdir -p data/build/reports
nf=.lake/build/bin/nutriform
"$nf" ir mediation certificates > data/build/reports/regression-certificates.csv
"$nf" personal certificates > data/build/reports/glucose-regression-certificates.csv
```

Both tables contain aggregate fitted parameters and bounds. Column `coefficient` is zero-based. `fitted_bits` is an unsigned decimal encoding of the binary64 pattern. For example, an `error_1e18` value of 2444813 represents 0.000000000002444813. The verification runs during calibration. Reading a CSV alone cannot establish that its contents match a particular input panel.

The independent [mediation](../scripts/test_regression.py) and [glucose](../scripts/test_glucose_regression.py) tests compare live coefficients with NumPy and repeat the solves using Python fractions. On the Linux calibration host, the exact replay reproduced every reported integer bound. The replay uses the same host's math library for log transformations. Small cross-platform differences in the transformed inputs can change the last bits and the reported bounds. The tests compare archived and live coefficients with a tolerance.

Exact checking adds runtime, especially for jackknife refits. The two certificate commands skip resampling. Use them for a quick check of the published regressions.
