# Which early changes might explain later insulin resistance?

[Offline sensitivity explorer](https://raw.githubusercontent.com/mrlzla/nutriform/main/docs/mediation.html) · [Single mediators](mediation-sequential.csv) · [Joint models](mediation-joint.csv) · [Excluded studies](mediation-transport.csv) · [Full mediation checks](mediation-bridge.csv)

**68 of 94 marker slopes reach zero at an assumed residual correlation below 0.30 in magnitude. Five paths have disjoint arm ranges. None passed the 5% Benjamini–Yekutieli screen.** These analyses are exploratory.

[Analysis plan and independent replication candidates](MEDIATION_PLAN.md) · [Path-level adjusted p-values, support, timing and sample sizes](mediation-screen.csv)

At zero residual correlation, 8 of 94 joint tests had unadjusted p ≤ 0.05. The smallest BY-adjusted p was 0.114. Benjamini–Hochberg (BH) retained two paths. For Framingham triglycerides → LP-IR (99 people) BH gave 0.022. For Hall mean glucose → HOMA1-IR (12 people) BH gave 0.04954, with disjoint ranges. Using approximate HC3 tests, only Framingham survived BH and none survived BY. Neither survivor is evidence of a pathway on its own, because in both the outcome partly measures the intermediate. HOMA1-IR is calculated from fasting glucose, which mean sensor glucose largely tracks. LP-IR is a score of lipoprotein particle sizes and concentrations, including large VLDL particles, which carry most fasting triglyceride. A shared measurement can produce the marker–outcome association without a causal step. Small samples and shared measurements limit interpretation. These comparisons do not establish an indirect effect or rule one out.

The [Lean screen](../NutriForm/Validation/MediationScreen.lean) (`nutriform ir mediation screen`) tests the two coefficients of each certified fit on the same complete cases. It takes the larger of the two coefficient p-values for each path, then adjusts over the full family. The p-values use the finite Student t series for integer degrees of freedom. Each of the 376 published ordinary and HC3 p-values is [certified](../NutriForm/Validation/StudentTailProofs.lean) within 10⁻¹³ of the closed-form two-sided t tail at its computed statistic, using rational bounds on square roots, arctangents and π. The largest distance was 9.6 × 10⁻¹⁶ ([all bounds](mediation-screen-bounds.csv)). The t statistics themselves come from floating-point QR factors and are not certified. The adjustment is exact on the binary64 p-values, and [a proof](../NutriForm/Validation/MediationScreenProofs.lean) shows that it is the Benjamini–Hochberg or Benjamini–Yekutieli step-up rule. The [SciPy script](../scripts/mediation_screen.py) repeats the calculation independently, and the tests require agreement within a relative 10⁻⁸. The 94 existing tests were selected before this reanalysis but their results were already known. The separate three-test Holm plan applies only to future independent data.

Adding an intermediate measurement reduced individual prediction error in 12 of 24 whole-study comparisons. In 10 of 24 it beat the simple rule of keeping the baseline value. A model that required one marker to explain the entire HOMA1-IR effect beat a zero-effect prediction in 18 of 46 tests.

The clinical studies randomized the intervention. They did not randomize the change in weight, circulating fatty acids or insulin secretion that followed it. Our indirect effects are estimates under assumptions. We can check predictions of observed outcomes in new data. The true indirect effect for those people remains unobserved.

[Numerical accuracy checks](REGRESSION.md) cover the ordinary least-squares coefficients, including the reconstructed full outcome regression. [The certificate table](regression-certificates.csv) reports all 1,306 coefficient bounds for the 94 sequential paths.

For the Hall mean glucose path, adding the marker increased excluded-study mean absolute error from 0.2951 to 0.3003 in log-change units. The Framingham triglyceride path has no matching transport test. [Conclusion records](CONCLUSIONS.md) distinguish missing tests from negative results.

## Do the prepared panels reproduce the publications?

[Published values and discrepancies](PAPER_CHECKS.md) · [All 60 comparisons](mediation-papers.csv). All six single-marker studies have checks. The Edinburgh index labelled HOMA-IR is [consistent with QUICKI](PAPER_CONSISTENCY.md). The authors’ exact calculation remains uncertain. The Bath CGM window remains ambiguous and the Hall release is a subset.

## What held up in excluded studies?

We compared lower carbohydrate with the trial's own reference diet, using the [randomized rosters](CAUSAL.md). For each target trial we fit coefficients using only other trials with the same intermediate and endpoint. The first forecast uses assignment and baseline measurements. The second uses the observed intermediate as well. The carry comparator predicts zero change. These errors are mean absolute errors of **natural-log follow-up/baseline** ratios. Lower is better. The paired SE measures variation in the gain across test participants.

| Excluded study | Early measurement | Later outcome | People | Carry | Baseline model | Updated | Gain ± SE |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| NIH Hall | Day 7 weight change | End of first diet HOMA1-IR | 15 | 0.581 | 0.318 | 0.314 | +0.004 ± 0.033 |
| Bath | Week 1 weight change | Week 4 HOMA1-IR | 33 | 0.378 | 0.505 | 0.425 | +0.081 ± 0.025 |
| NIH Hall | Week 1 mean sensor glucose | End of first diet HOMA1-IR | 12 | 0.469 | 0.295 | 0.300 | −0.005 ± 0.014 |
| Bath | Early mean sensor glucose | Week 12 HOMA1-IR | 18 | 0.301 | 0.445 | 0.411 | +0.033 ± 0.087 |
| NIH Hall | Week 1 glucose variability | End of first diet HOMA1-IR | 12 | 0.469 | 0.295 | 0.318 | −0.023 ± 0.025 |
| Bath | Early glucose variability | Week 12 HOMA1-IR | 18 | 0.301 | 0.445 | 0.433 | +0.012 ± 0.012 |
| Framingham | Midpoint weight change | Week 20 LP-IR | 99 | 0.460 | 0.555 | 0.787 | −0.232 ± 0.034 |

Weight information improved the two assignment-based HOMA forecasts. In the NIH study only 5 of 15 individual errors fell. In Bath the improvement was larger but the carry rule remained more accurate. LP-IR is a lipoprotein-based score. It cannot be substituted for HOMA or a glucose clamp.

The [group comparison](../NutriForm/Validation/MediationTransport.lean) starts with the average source-study total effect. It updates that forecast using the source direct term plus the source marker slope times the **excluded trial's early assignment effect**. All eligible early records contribute, including those with no final outcome. Prediction of the total contrast improved in 15 of 24 comparisons and beat zero in 15. Differing diets, follow-up times, sample composition and overlapping endpoints limit interpretation of these counts. There was no tuning against excluded outcomes.

The [full mediation test](../NutriForm/Validation/MediationBridge.lean) asks a different question. Assume zero direct effect and a common marker-to-outcome slope across studies. Multiply the slope fitted in one study by the early randomized marker contrast in another. This is a strong restriction, especially when comparing different interventions. Among the six cross-study mean-glucose checks, only one beat zero for the later HOMA1-IR contrast. The corresponding count for glucose variability was two of six. Failures may reflect confounding, measurement differences, other pathways or a nontransferable slope. They do not prove that the marker has no biological role.

## What did the pathway estimates show?

### Energy intake and weight

In the NIH processing study, first-week intake accounted for a modeled +0.403 kg of the difference in weight change from day 8 to day 14 (nominal 95% participant bootstrap interval +0.039 to +0.734 kg). The adjusted total was +0.440 kg with an interval spanning zero. Adding intake reduced held-out-person root mean squared error by 19.9% in that study but increased it by 13.3% in the low-fat versus ketogenic trial. The indirect intervals for fasting HOMA-IR spanned zero in both studies. These are first-period, within-trial checks. [Ward analysis](MEDIATION_WARD.md) · [Estimates and bootstrap intervals](mediation-ward.csv)

### Lipid use during exercise

In 20 men with paired oral glucose insulin sensitivity (OGIS) measurements, the exercise-before-carbohydrate assignment increased modeled first-session lipid use by 48.9 kcal relative to carbohydrate before exercise. The estimated indirect term for log OGIS change at six weeks was +0.107 ± 0.043, while the total was +0.091 ± 0.045. The negative direct term offsets some of the positive indirect term. Only 35% had mediator values in the common arm range. Allowing different slopes by assignment raised the SE of the active-arm indirect estimate to 0.110. This finding is a hypothesis from a small trial. [Exercise data audit](MEDIATION_DATA.md) · [Edinburgh et al.](https://pmc.ncbi.nlm.nih.gov/articles/PMC7112968/)

### Circulating fatty acids and pancreatic markers

In the Bath carbohydrate comparison, 26 people had matched week-4 nonesterified fatty acids (NEFA), C-peptide and insulin plus week-12 HOMA. Moving all three markers together gave a modeled indirect term of +0.119 ± 0.127 on the log scale. The separate NEFA estimate was +0.085 ± 0.084. Assuming a residual correlation of +0.30 changed the latter estimate to −0.048. The direction is sensitive to unmeasured differences between people.

For 99 Framingham participants, jointly shifting midpoint weight, leptin and triglycerides gave −0.208 ± 0.079 for log LP-IR change. Midpoint triglycerides alone gave −0.184 ± 0.070. The endpoint and intermediate both reflect lipoprotein metabolism. The protocol adjusted energy to maintain weight, which could create treatment-induced dependencies. This comparison lacks a matched independent replication.

### Glucose peaks and average exposure

In the breakfast trial, 27 people had early glucose monitoring and paired fasting HOMA. The single-marker term through week-one peak glucose was −0.022 ± 0.097, and the joint mean-plus-peak term was −0.040 ± 0.095. The latter was −0.004 ± 0.009 for the adipose tissue sensitivity index in 29 people. A joint shift cannot isolate a peak effect at a fixed glucose area. This trial cannot establish whether a spike causes disease. [Breakfast trial](https://pubmed.ncbi.nlm.nih.gov/24898233/) · [Earlier peak versus area analysis](LONGITUDINAL.md)

### Liver fat and muscle lipid signaling

In the two NIH crossovers, assignment was to a **diet sequence**. We used the first diet's liver scan and then the second diet's fasting outcome. The order contrast through liver fat was +0.062 ± 0.119 in the processing trial (12 people) and −0.254 ± 0.288 in the low-fat/ketogenic trial (11 people). Replacing the liver slope with one estimated in the other study improved on zero in one direction. The second menu is determined by the sequence. Direct and carryover effects cannot be separated from these outcomes alone. The clinical liver scans estimate bulk fat. They do not measure individual signaling lipid species.

In the serial surgery cohort, earlier circulating NEFA and insulin improved week-24 clamp M error from 1.136 to 1.091 under the main filter. Retaining a near-zero baseline value reversed the gain. At week 52 the error rose from 1.130 to 1.220. Muscle DAG and ceramide measurements were available for only six to eight people per window. These are tests of later measurements in held-out people. All participants had surgery, so there is no untreated comparison for a surgical mediation effect. [Serial clamp analysis and access audit](MEDIATION_CLAMP.md) · [Original intervention](https://www.nature.com/articles/s41467-019-12081-0)

## What the model estimates

Let `A` be assignment, `X` baseline covariates, `M` an intermediate measurement, and `Y` log change in the final outcome. The [single-mediator model](../NutriForm/Validation/SequentialMediation.lean) uses ordinary least squares on the same complete participants in all three regressions.

```text
M = intercept + a A + baseline terms + u
Y = intercept + c A + baseline terms + v
Y = intercept + c′ A + baseline terms + b M + e
```

Baseline terms include log initial weight and log initial outcome, plus log initial marker when measured separately. Weight, fat, waist and peak fat utilization enter as changes. Other paired biochemical markers enter as log ratios. Tissue fold measurements use the natural log of the reported fold change. First-session lipid use, week-one activity and glucose summaries use levels. There is no intervention adjustment for realized final weight, diet adherence or end-of-study assays.

In the additive model, the indirect estimate is `a b` and the direct estimate is `c − a b`. The components can have opposite signs. We do not report a fraction mediated. The scalar term `b` is computed from the outcome and mediator residuals after projecting both on assignment and baseline. The [formal identities](../NutriForm/Validation/MediationProofs.lean) show that using the predicted mediator alone exactly recovers the reduced forecast. Actual intermediate data can add information.

The [joint analysis](../NutriForm/Validation/JointMediation.lean) averages four modeled mean responses `Y(t,M(s))` over identical baseline records. Here `t` selects the treatment in the outcome equation and `s` selects the intermediate distribution. Because the outcome is linear in the markers, evaluating their conditional mean suffices for the mean response. The active-arm indirect shift is `y11 − y10`, and the control-arm version is `y01 − y00`. They coincide without treatment-by-marker interactions. We report both fits. A simultaneous shift gives no ordering among mediators. Adding the separate single-marker estimates would double count shared information.

### Assumptions and sensitivity

A causal interpretation requires consistency, sufficient support for each intervention and marker shift, valid timing, and no unmeasured confounding of the mediator–outcome relationship conditional on assignment and baseline. In particular, a treatment-induced common cause of the marker and outcome can invalidate this analysis. Correct functional form, comparable measurement and noninformative selection also matter. Randomization alone does not establish these conditions. [Imai, Keele and Yamamoto](https://imai.fas.harvard.edu/research/mediation.html) · [Identification limits in Lean](../NutriForm/Validation/TrialEffectProofs.lean)

We vary the assumed correlation `ρ` between the structural errors in the mediator and outcome equations. In the additive linear sensitivity model,

```text
b(ρ) = b(0) − ρ × sqrt(SSE_e / SSE_u) / sqrt(1 − ρ²)
indirect(ρ) = a × b(ρ)
```

The analyst specifies this correlation. The observed data do not determine it. Among 94 single-marker fits, 68 had an absolute tipping correlation below 0.30. Five fits had no observed overlap between the arm ranges of the mediator, including mean glucose in the NIH low-carbohydrate comparison. These are extrapolations. The overlap statistic is the fraction of complete participants inside the intersection of the two marginal ranges. Even 100% marginal overlap would not guarantee overlap conditional on all baseline variables. This sensitivity calculation does not resolve selection bias or establish a valid biological intervention on a biomarker.

Unless stated otherwise, ± values are stratified delete-one-participant jackknife standard errors. Each deletion refits all equations. These are exploratory analyses with small, overlapping samples and no adjustment for unobserved missing outcomes. The biochemical markers and HOMA share physiological and sometimes algebraic inputs. Most fits are observational after the treatment assignment step. The external checks score predictions of observable quantities.

## Data and temporal alignment

The [pathway registry](../data/curated/studies/mediation-paths.tsv) specifies the trial, contrast, measurement days, mediator, outcome and transformation for each single-marker fit. Lean embeds the registry at build time. Rebuild after edits. The preparer checks exact pathway coverage and the NumPy reference uses the same definitions. Study-specific source extraction and joint analysis plans remain explicit in code. The loader rejects incomplete panels with a diagnostic so silent loss of difficult contrasts cannot improve a report.

The [preparation script](../scripts/prepare_mediation.py) uses one record per person per pathway. Missing observations remain missing. Each pathway uses its own complete cases. Counts across pathways cannot be added.

| Dataset | Assignment and intermediate | Later measurement |
| --- | --- | --- |
| [NIH Hall 2021](https://www.nature.com/articles/s41591-020-01209-1) | Ketogenic vs plant-based low-fat first. Day-7 weight change, or average daily CGM summary from at least five dated days in week 1 | First-period fasting tests, nominal day 14. Actual visits span days 12, 14 and 15 |
| [Bath Hengist](https://researchdata.bath.ac.uk/1366/) | Ketogenic or free-sugar restriction vs moderate sugar. Week-1 self-reported weight, or week-4 laboratory and biopsy records | Week 4 after the self-report, week 12 after intermediate lab measurements |
| [Framingham](https://www.bmj.com/content/363/bmj.k4583) | 20% vs 60% carbohydrate. Baseline after weight-loss run-in, midpoint at weeks 8–10 | Weeks 18–20. LP-IR is distinct from HOMA |
| [Bath Breakfast](https://researchdata.bath.ac.uk/384/) | Morning fasting vs breakfast. Week-1 interstitial glucose or activity | Six-week fasting labs, Matsuda or adipose sensitivity |
| [Edinburgh exercise](https://researchdata.bath.ac.uk/672/) | Exercise before vs after carbohydrate. First-session lipid use or week-3 measures | Week-6 OGTT. The nonexercise arm has no corresponding exercise session |
| [NIH feeding orders](CAUSAL_CROSSOVER.md) | Ultra-processed first vs unprocessed first, or ketogenic first vs low-fat first. First-period liver and endocrine changes | Fasting measurements at the end of the opposite menu, nominal day 28 |

The Bath CGM columns are labeled week 4, while the [paper](https://pmc.ncbi.nlm.nih.gov/articles/PMC11384946/) describes first-week and final two-week monitoring. We conservatively assign the earlier summary a day-28 cutoff, require at least four recorded days and score only week 12. The two diet CGM methods therefore differ. The breakfast archive reports its own week-one mean, peak and coefficient of variation. HOMA1-IR is recomputed from glucose in mg/dL and insulin in µU/mL divided by 405. A factor of six converts insulin from pmol/L where necessary. The [exercise source audit](MEDIATION_DATA.md) explains the discrepancy with the paper's HOMA row. The sequence analysis reuses the [assay and scan checks](CAUSAL_CROSSOVER.md).

The main transfer benchmark includes the lower-carbohydrate comparisons only. When Bath contributes two weight windows for a given outcome we use the earlier one. Weight to leptin uses week 4 because that pathway was defined for the later visit. Each training trial contributes one fitted prediction with equal weight. For the individual update, the change forecast is the reduced prediction plus the trained slope times the difference between measured and predicted intermediate. The test-outcome regression is used only to score the total assignment contrast. Trial versions, populations, and time horizons differ. The [stronger restriction](../NutriForm/Validation/MediationBridge.lean) deliberately tests whether one slope works across different interventions. Repeated predictions on the same target are correlated.

## Reproduce

From the repository root, the following example uses only the packaged aggregate estimates.

```sh
lake build nutriform
.lake/build/bin/nutriform ir mediation sensitivity Bath lower_carb 28 nefa homa 0.3
```

The first five arguments identify a row of [the single-marker table](mediation-sequential.csv). Use any residual correlation strictly between −1 and 1. The CLI reads the entered correlation as an exact decimal or fraction. [Sensitivity.evaluateFit](../NutriForm/Validation/Sensitivity.lean) interprets the fitted binary64 values as rationals and checks the signed bounds on each component before returning integer millionths. [The kernel proof](../NutriForm/Validation/SensitivityProofs.lean) bounds the error of each accepted integer divided by one million by 0.0000005 against the real equation. This covers the CLI and the sensitivity probes in the sequential, bridge and ward tables. The guarantee starts with the decoded coefficients. It excludes the regression fit, interpretation of raw bits by the runtime, text formatting and JavaScript explorer. The explorer uses ordinary browser arithmetic.

Both the CLI and the offline explorer use the [packaged fit](../data/curated/studies/mediation-fit.tsv). Its six numeric fields ending in `_bits` preserve IEEE 754 binary64 values as unsigned decimal bit patterns. The residual standard deviation ratio comes directly from the fit. The rounded CSV probes are for comparison only. Near either boundary the denominator approaches zero, so extreme components can cancel to a small total even with full precision. The CLI warns above |ρ| = 0.99.

To regenerate the research tables, use the Lean toolchain and Python with pandas, NumPy, SciPy, requests and openpyxl. Original workbooks and participant files remain under the ignored `data/build/` directory. The clamp command refreshes its three aggregate files under `data/build/reports/`. The other reporting commands print CSV.

```sh
python3 -B scripts/prepare_feeding_panel.py
python3 -B scripts/prepare_causal_diet.py
python3 -B scripts/prepare_mediation_extra.py
python3 -B scripts/prepare_mediation.py
python3 -B scripts/prepare_causal_crossover.py
python3 -B scripts/prepare_paper_checks.py
python3 -B scripts/mediation_papers.py
python3 -B scripts/prepare_mediation_ward.py
python3 -B scripts/prepare_mediation_clamp.py
lake build
lake test
nf=.lake/build/bin/nutriform
mkdir -p data/build/reports
"$nf" ir mediation calibrate > data/build/reports/mediation-fit.tsv
for task in sequential joint transport bridge ward; do
  "$nf" ir mediation "$task"
done
"$nf" ir mediation export-clamp
"$nf" ir mediation screen > data/build/reports/mediation-screen.csv
"$nf" ir mediation screen-bounds > data/build/reports/mediation-screen-bounds.csv
python3 -B -m unittest discover -s scripts -p 'test_mediation*.py'
python3 -B scripts/mediation_screen.py
python3 -B scripts/mediation_report.py
```
