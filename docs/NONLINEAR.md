# Numerical checks for nonlinear fits and held-out predictions

The three logistic audits checked **119 coefficients in 28 fits** and **83,004 held-out model predictions**. Every coefficient was within 10⁻⁸ of its corresponding value at a real minimum of the stated loss. Every returned probability was within 10⁻⁷ of the sigmoid evaluated there. These are absolute acceptance limits. They do not measure error against a person's eventual outcome.

## External tests

| Audit | Training and excluded data | Fits | Coefficients | Test predictions |
|---|---|---:|---:|---:|
| [Diabetes](logistic-diabetes.csv) | NHEFS and NLSY79, both directions, ages 40–44, two horizons | 16 | 52 | 61,224 |
| [Heart disease mortality](logistic-vascular.csv) | NHANES 2007–10 to 2011–14, survey weights, five years | 4 | 31 | 10,652 |
| [Arterial progression](logistic-artery.csv) | Two Beijing progression endpoints to the separate 1,391-person event subcohort | 8 | 36 | 11,128 |

Counts include repeated predictions for the same people across models and horizons. The two Beijing training samples overlap. The arterial test changes endpoints and uses scores for ranking only. Its sigmoid outputs cannot be interpreted as event probabilities in the external population.

**What transferred?** At seven years, adding a BMI hinge at 30 to an age, sex and BMI model moved AUC from 0.748 to 0.736 for NHEFS → NLSY79, and from 0.791 to 0.799 in reverse. The Brier score improved slightly in both directions. The nonlinear term had no consistent discrimination advantage. [Diabetes ascertainment and follow-up](INCIDENT_DIABETES.md)

In later NHANES cycles, adding interaction terms reduced AUC from 0.866 to 0.753 and reduced Brier loss from 0.005665 to 0.005528. There were only 22 held-out heart disease deaths. In the arterial test, external concordance was 0.452–0.464 across the eight fits. Accurate arithmetic can coexist with poor transfer. [Mortality design](VASCULAR_RISK.md) · [Arterial study endpoints and risk sets](ARTERY.md)

## What is proved for logistic regression?

For design rows $x_i$, observed labels $y_i$, positive normalized weights $w_i$ and positive slope penalty $\lambda$, the objective is

$$
L(b)=\sum_i w_i\left[\log(1+\exp(x_i^\mathsf{T}b))-y_i x_i^\mathsf{T}b\right]
+\frac{\lambda}{2}\sum_{j>0}b_j^2.
$$

The first column is one and the intercept is unpenalized. The checker requires both classes, compatible dimensions and finite binary64 inputs. It uses exact rationals for the verification calculations.

1. [Existence](../NutriForm/Validation/LogisticExistence.lean) proves that a minimum exists and that every minimizer has zero score. A positive penalty controls the slopes. Observations from both classes control the intercept.
2. [Sigmoid bounds](../NutriForm/Validation/SigmoidProofs.lean) enclose the real exponential after range reduction and 80 outward-rounded fixed-point squarings. The checker uses the resulting lower and upper sigmoid bounds in every score term, accounting for negative features.
3. [Coefficient bounds](../NutriForm/Validation/LogisticBound.lean) use monotonicity of the sigmoid and a strict sign change in the intercept score after opposite shifts. With maximum row 1-norm $B$, dimension $n$, score bound $\epsilon$, shift $\delta$ and slope radius $r$, the checker requires $\epsilon(\delta+(B+n)r)<\lambda r^2$. The absolute error of each slope is at most $r$ and the intercept error is at most $\delta+Br$. The [executable checks](../NutriForm/Validation/LogisticCheck.lean) choose limits using the training design. A small final Newton step alone is insufficient.
4. [Prediction bounds](../NutriForm/Validation/CertifiedLogisticProofs.lean) propagate the coefficient intervals through a held-out feature row. Sigmoid enclosures at the two extreme logits must bracket the native prediction within 10⁻⁷. The theorem covers every minimizer and includes the numerical evaluation of the prediction.

`logistic-certificates` runs the existing fitter, checks it, then forecasts the excluded observations. The command buffers results and fails if any check fails. The raw `VascularRisk.fit` function also has callers outside this audit. Its success alone carries no coefficient guarantee. The tables record coefficient bit patterns in design order, separated by `+`, and rational limits for intercept, slopes and probabilities. For an intercept-only model the slope field is unused.

## Other checked estimators

| Model | Guarantee for an accepted result | Empirical check |
|---|---|---|
| [Tracer production suppression](../NutriForm/Validation/TracerProofs.lean) | Exact minimum of study-balanced squared error over 1,000 candidate doses for capped-linear and hyperbolic curves. The returned dose is within 10⁻¹⁰ of the chosen grid point. The constant model checks the exact study-balanced mean. | [Four whole-study exclusions](tracer-suppression.csv), 87 people, 111 stages, plus drop-study sensitivity fits. |
| [Insulin disposal](../NutriForm/Validation/DisposalProofs.lean) | Exact activation from decoded concentrations. All 399 plasma insulin scale candidates from 10 through 2,000 pmol/L are compared against every nonnegative pair of gains. Each fitted gain is within 10⁻⁸ of a minimizing pair at the chosen scale. The fixed 330 comparison is checked separately. | [Oxford day-to-night transfer](tracer-disposal.csv), 24 people. Eight selected scales reached a grid endpoint. |
| [C-peptide gains](../NutriForm/Validation/ChallengeProofs.lean) | Exact feasibility, gradient signs and complementary slackness imply a real nonnegative least-squares minimum. Both gains are within 10⁻⁸ of a minimizing pair, including boundary solutions. | [Hall and Bath transfer](challenge-dynamics-scores.csv), leave-one-out refits and [49 time holdouts](challenge-dynamics-time-holdout.csv). |
| [Adipose trajectory](../NutriForm/Validation/AdiposeGridProofs.lean) | The chosen grid candidate minimizes exact squared error on decoded numerical forecasts and observations. Each computed sum differs from that exact sum by at most 10⁻⁸. The rounded optimality gap is at most 2 × 10⁻⁸. | [Bath and Maastricht](adipose-long.csv), both directions and local refinements. |
| [Personal mass](../NutriForm/Validation/PersonalMassProofs.lean) | The winner minimizes the decoded numerical loss among 243 candidates. Its aggregation differs from the exact participant- and horizon-balanced MAE of the issued forecasts by at most 10⁻¹² kg. | [UPF and LCLF](personal-mass.csv), each trial excluded in turn. |

A grid minimum does not imply a continuous optimum, a unique biological value or a bound on parameter uncertainty. At the high Oxford stage, the personalized model's night MAE was 19.80 versus 17.13 for the fixed scale. In the four production-suppression exclusions, the hyperbolic curve beat the matched dose-group reference only for Oxford. [Tracer analysis](TRACER_IR.md)

The [shared ridge checker](../NutriForm/Validation/VerifiedLinearProofs.lean) also checks the actual normalized design and a 10⁻⁸ coefficient limit in the causal heterogeneity, clamp, ectopic fat, fasting, feeding, intervention, intervention ward, lipid signal, mediation clamp, personal marker, surgery, suppression transfer, personal intake, eating behavior, meal context, prior day, repeat meal and sensor panel modules. Where a model compares constrained faces, these checks apply to the individual regressions. The final cross-face selection needs a separate guarantee.

The [serial plaque transfer](../NutriForm/Validation/ArteryTransfer.lean) checks ridge coefficients with the original per-study weights. [Processing and health](../NutriForm/Validation/ProcessingCohort.lean) checks linear fits and logistic fits with their held-out probabilities on an earlier-to-later survey split. Those checks are additional to the 28 audited logistic fits above. In the [2009–10 holdout](upf-health-cohort.csv), adding the food variables to the core model at penalty 10 worsened heart mortality Brier loss from 12.901 to 12.966 per thousand. There were 21 held-out events.

## Scope and reproducibility

The real-valued proofs begin at the decoded numerical inputs. Unverified stages include upstream biological simulations, feature construction and measurement accuracy, some inner tuning and online updates, other model families, and rounding or ranking in aggregate AUC, concordance, Brier and uncertainty statistics. No table establishes a clinical or causal effect. Python cross-checks and the Lean axiom audit supplement the proofs.

Use the [build instructions](../README.md#build-and-reproduce). Follow the study-specific preparation instructions for [diabetes](INCIDENT_DIABETES.md), [vascular outcomes](VASCULAR_RISK.md), [arteries](ARTERY.md), [tracers](TRACER_IR.md), [C-peptide](CHALLENGE_DYNAMICS.md), [intervention meals](INTERVENTIONS.md) and [personal mass](PERSONAL.md). Run the following in a prepared checkout.

```sh
make check-nonlinear
nf=.lake/build/bin/nutriform
mkdir -p data/build/reports
for panel in diabetes vascular artery; do
  "$nf" logistic-certificates "$panel" > "data/build/reports/logistic-$panel.csv"
done
```

The tests include independent NumPy refits for the diabetes cohorts, comparisons against the original external scores, and SciPy nonnegative least squares for the Oxford day profiles. Exact arithmetic adds runtime, especially for repeated study exclusions. A source-only checkout can test aggregate tables without participant records. Recomputing a certificate requires its inputs.
