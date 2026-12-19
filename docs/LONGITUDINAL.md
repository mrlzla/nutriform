# Do glucose spikes add predictive information beyond glucose exposure?

See [the larger longitudinal tests](PROSPECTIVE.md) for updated meal forecasts and separate cohorts with diabetes and cardiovascular follow-up.

The [participant-level validation report](FEEDING_PANEL.md) tests personal measurements and prediction intervals across separate feeding and exercise trials.

**The direct test found no reliable improvement in later insulin resistance. The available event data cannot settle the independent diabetes or cardiovascular question.** A sampled challenge peak, a fixed one-hour reading and an ordinary meal spike measure different things. These retrospective analyses do not test whether suppressing a spike prevents disease.

| Outcome | What we could test | Result |
|---|---|---|
| Later fasting insulin resistance surrogate | Fit fasting glucose, two-hour glucose AUC and baseline resistance in one cohort. Add peak rise and score both models in an excluded study. | MAE changed from 0.429657 to 0.429420. The difference was smaller than its uncertainty and reversed in sensitivity tests. |
| Diabetes | The direct test had four new diabetes-range two-hour values in calibration and none in the excluded study. Two larger prospective cohorts support a separate one-hour marker comparison. | No direct validation of event discrimination at fixed AUC. The one-hour rule separated risks but overpredicted incidence in both excluded strata. |
| Cardiovascular events | Assess whether the direction of a one-hour association in Malmö persisted in OPERA. | The direction agreed, with a crude risk ratio of 1.29 and a 95% interval of 0.93–1.79. Neither report supplies a peak-plus-glucose-AUC comparison. |

## Direct test using two open longitudinal cohorts

**Calibration.** Mitsuke et al. studied Japanese kidney transplant recipients with 75 g oral glucose tolerance tests before transplant and after 12 months. We started with the 214 eligible participants. Restricting baseline fasting glucose to below 126 mg/dL and two-hour glucose to below 200 mg/dL left 192. Two different participants lacked either a fasting insulin measurement or its corresponding HOMA cross-check at one visit, leaving 190 for the resistance analysis. [Study](https://doi.org/10.1371/journal.pone.0287059), [S1 dataset](https://doi.org/10.1371/journal.pone.0287059.s002).

**Excluded study.** Godwin et al. followed 16 women with obesity through 20–24 weight-supported walking sessions over approximately 10–12 weeks. The same baseline glucose screen left 15. We froze both regressions before scoring the walking cohort. No walking-study outcome sets a fitted parameter. These studies differ in treatment, health status, population and follow-up. This is a challenging transfer test with a small validation sample, not a population risk calculator. [Study](https://doi.org/10.1371/journal.pone.0211529), [S1 dataset](https://doi.org/10.1371/journal.pone.0211529.s007).

**Exposure.** Both cohorts supply fasting, 30-minute and 120-minute glucose. Integrate the baseline concentrations with the trapezoid rule over 120 minutes, then divide by 120 to express the same exposure as a mean concentration. Peak rise is the highest sampled value minus fasting. The main comparison deliberately uses identical sampling times in both studies. These three samples may miss a true peak, particularly at 60 minutes. The six-point sensitivity check adds 15, 60 and 90 minutes only in the excluded study. It changes both peak and AUC measurement, so the comparison tests robustness to sampling.

For this grid, mean glucose is `(G0 + 4 G30 + 3 G120) / 8`. Conditioning on both fasting and two-hour glucose in addition to this AUC would determine the 30-minute value exactly. We include fasting and AUC. Holding fasting fixed makes the linear test of peak rise equivalent to testing absolute peak. Total AUC and signed incremental AUC also span the same linear model in the presence of fasting. Positive-only incremental AUC is different. [Algebra and cohort checks](../NutriForm/Validation/LongitudinalProofs.lean).

**Resistance outcome.** Use the fasting glucose × fasting insulin product, proportional to HOMA1-IR. Within each cohort, divide both baseline and follow-up products by the mean **baseline** product in its eligible, complete participants. Thus one unit equals that cohort's baseline mean. The normalization cancels a constant multiplicative insulin-unit difference within each study. It does not resolve biological differences in insulin clearance or assay drift. The validation cohort therefore supplies a baseline scaling reference, with no follow-up values in that reference. The transplant study includes kidney disease and the walking study selected people with obesity. Both conditions can affect how fasting surrogates compare with clamp measurements. [Clamp comparison](https://pubmed.ncbi.nlm.nih.gov/28073780/).

The two regressions use identical participants, targets and intercepts. The base model includes fasting glucose, total AUC and the baseline resistance index. The expanded model adds peak rise per 10 mg/dL. The outcome is the follow-up resistance index. Including baseline in both models gives the same peak coefficient and prediction errors if both predictions and targets are expressed as changes. Age, adiposity, treatment and other clinical factors are not separately adjusted. This estimates a conditional predictive association within the stated models.

| Resistance model | Internal MAE without / with peak | Excluded MAE without / with peak | Gain from peak |
|---|---:|---:|---:|
| Common three-point grid | 0.368644 / 0.370188 | 0.429657 / 0.429420 | +0.000237 |
| Also include squared mean glucose | 0.369956 / 0.371570 | 0.485907 / 0.485664 | +0.000243 |
| Six points in excluded study only | 0.368644 / 0.370188 | 0.424615 / 0.425812 | −0.001198 |

The estimated peak coefficient was +0.00596 relative units per 10 mg/dL, with HC3 robust standard error 0.02949. The approximate normal interval is −0.052 to +0.064. External absolute error decreased for 9 of 15 participants. The paired mean improvement of 0.000237 had a standard error of 0.000984. Omitting one test loss at a time gave improvements ranging from −0.000258 to +0.000746. A constant forecast using only the training outcome mean scored **0.419995**, better than either main model. These analyses do not establish that AUC itself is the best predictor.

Internal errors use the leave-one-out residual identity, with normalization held fixed at the baseline reference. External paired uncertainty describes variation in loss differences conditional on the fitted models and reference scales. It does not include between-study heterogeneity, scale uncertainty or the uncertainty of choosing models and cohorts after reviewing the data. A separate numerical check from the original spreadsheets used explicit leave-one-out refits and reproduced both primary MAEs. The [Lean implementation](../NutriForm/Validation/Longitudinal.lean) fits exact rational least squares, rounding individual deletion diagnostics to 12 decimal places before aggregation. [Other longitudinal resistance evidence](RESISTANCE_LONG.md).

## Diabetes and cardiovascular outcomes

The transplant cohort had **4/192** new two-hour readings ≥200 mg/dL. The walking cohort had **0/15**. A follow-up test crossing a threshold is not a confirmed clinical diagnosis. These are specialized intervention populations. With no excluded cases the model cannot demonstrate that it separates future cases from noncases. For transparency, the export includes a clipped linear probability model and its squared prediction loss. With just four events even the calibration slope is highly unstable. The numerical change in Brier score in a case-free cohort rewards smaller predictions and offers no evidence of clinical discrimination. For the continuous two-hour glucose outcome, adding the peak worsened external MAE from 24.84 to 25.31 mg/dL. [Diagnostic criteria and confirmation](https://doi.org/10.2337/dc26-S002).

A prospective mixed-meal study followed 501 Southwestern Indigenous American adults for a median 9.6 years and recorded 169 cases. The adjusted hazard ratio for **absolute peak** was 1.28 per SD (95% CI 1.03–1.61), while **rise above fasting** gave 1.11 (0.91–1.35). The models adjusted for age, sex, body fat, insulin action, acute insulin response and heritage. They did not jointly adjust the peak for glucose AUC. Comparisons of separate models' C-statistics cannot recover that missing coefficient. Participant-level data require application and approval. [Mixed-meal study, Table 2 and data availability](https://pmc.ncbi.nlm.nih.gov/articles/PMC11237083/).

The [San Antonio to Botnia benchmark](DIABETES_LONG.md) uses a one-hour glucose threshold in two separate 7–8-year studies. In the excluded cohort the lower and higher groups had 1.28% and 8.52% incidence against predictions of 2.95% and 15.21%. The Brier score improved from 0.02439 to 0.02398 relative to pooled training risk. This is evidence for risk stratification by a fixed-time reading. It supplies no comparison at matched glucose AUC.

The [Malmö to OPERA check](CARDIO_LONG.md) tests direction only. Its endpoints, adjustment and follow-up differ. An adjusted coronary hazard ratio and a crude risk ratio for a broader cardiovascular composite cannot be treated as the same quantity. In [Inter99](https://pubmed.ncbi.nlm.nih.gov/28983719/), high 30-minute glucose patterns were associated with diabetes while adjusted cardiovascular differences between classes were small and nonsignificant. Adjusting for fasting and two-hour values alone leaves the glucose-time integral free to vary.

**Remaining evidence gap.** A stronger test needs two independent event-positive cohorts with comparable glucose sampling, a common follow-up horizon, adjudicated events, baseline risk factors and censoring information. Fit both models on one study, freeze their coefficients and evaluate prediction loss, discrimination and calibration in the other. The requested conditional effect for clinical diabetes and cardiovascular events remains unresolved. The acute [peak versus area experiment](REGULATION.md) has neither long-term endpoint.

## Reproduce

```sh
lake build
lake test
bin=.lake/build/bin/nutriform
$bin ir validate longitudinal
$bin ir validate longitudinal resistance
$bin ir validate longitudinal diabetes
$bin ir validate longitudinal cardio
mkdir -p data/build
$bin ir validate longitudinal csv > data/build/longitudinal.csv
python3 -B -m unittest discover -s scripts
```

The CSV covers the five participant-level paired model comparisons. The full command also prints the separate aggregate-cohort checks. The [reduced source panel](../NutriForm/Validation/FollowupData.lean) stores only numeric glucose and insulin measurements, without source IDs, dates or demographic fields. It is generated from the two CC BY PLOS supplements. The [preprocessor](../scripts/prepare_followup.py) checks file hashes, paired visits, column definitions and fasting-product consistency with the source HOMA tables. To reproduce it using the original publisher files, run the following from the project root.

```sh
tmp=$(mktemp -d)
curl -fLsS 'https://journals.plos.org/plosone/article/file?id=10.1371/journal.pone.0287059.s002&type=supplementary' -o "$tmp/kidney.xlsx"
curl -fLsS 'https://journals.plos.org/plosone/article/file?id=10.1371/journal.pone.0211529.s007&type=supplementary' -o "$tmp/walking.zip"
python3 -B scripts/prepare_followup.py "$tmp/kidney.xlsx" "$tmp/walking.zip" > "$tmp/FollowupData.lean"
cmp "$tmp/FollowupData.lean" NutriForm/Validation/FollowupData.lean
```
