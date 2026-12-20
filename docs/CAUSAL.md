# Can effects of randomized diets be predicted in a new study?

See [causal mediation and study exclusions](MEDIATION.md) for early measurements, later outcomes and sensitivity to mediator–outcome confounding.

[Download the offline explorer](https://raw.githubusercontent.com/mrlzla/nutriform/main/docs/causal.html) · [Trial estimates](causal-effects.csv) · [Excluded studies](causal-transport.csv) · [Matched tissue panels](causal-joint.csv)

**Fasting glucose transferred more reliably than insulin resistance.** The baseline-adjusted fasting glucose contrasts favored the lower-carbohydrate arms in both short-term food trials. The model learned on the opposite trial missed those differences by 2.16 and 1.99 mg/dL. For the HOMA1-IR fasting resistance index, predicting zero effect was more accurate on average than transferring the fitted diet effect.

These analyses estimate the total effect of assignment to a specific diet package, subject to follow-up and sampling assumptions. They do not establish which nutrient caused a response, whether a tissue change mediated it or which diet is best for one person.

## Main comparison

An effect is the assigned lower-carbohydrate group minus its comparator, adjusted for the same measurement at entry. Negative means a lower value in the lower-carbohydrate group. A trial estimate is itself noisy. The table gives one standard error (SE) for the observation and a point prediction from other trials.

| Outcome | Excluded trial | People scored | Trial estimate ± SE | Predicted | Baseline overlap |
| --- | --- | ---: | ---: | ---: | ---: |
| Fasting glucose, mg/dL | NIH Hall, 2 weeks | 16 | −5.93 ± 3.06 | −8.09 | 94% |
| Fasting glucose, mg/dL | Bath, 4 weeks | 34 | −8.51 ± 2.83 | −6.52 | 54% |
| HOMA1-IR | NIH Hall | 15 | −0.860 ± 0.335 | −0.491 | 88% |
| HOMA1-IR | Bath | 34 | +0.039 ± 0.319 | −0.743 | 9% |
| Lipoprotein insulin resistance score | NIH Hall | 15 | +6.91 ± 9.27 | −8.90 | 100% |
| Lipoprotein insulin resistance score | Framingham, 20 weeks | 99 | −8.75 ± 3.04 | +7.36 | 86% |
| Weight, kg | Framingham | 100 | −0.32 ± 0.39 | −2.72 | 83% |

The HOMA1-IR results illustrate why the primary outcome matters. Average absolute error on the randomized contrast was **0.575** versus **0.449** for zero, whereas mean error predicting each participant's observed follow-up was **0.545** versus **0.585** for the same model without assignment and **0.847** for carrying forward the previous value. Accurate predictions of observed outcomes need not recover the difference between two potential outcomes. We never observe both alternatives in the same person at the same time.

Of 33 primary trial–outcome comparisons, standardization beat zero effect in 19 and the simple average of training effects in 17. Using assignment improved observed-outcome prediction over the arm-blind estimate in 20, and over the baseline measurement in 16. The rows share participants, and some outcomes are algebraically related. These counts do not estimate a probability of success. All tests are exploratory, retrospectively specified, and uncorrected for multiple comparisons.

## Who was measured together?

The [panel preparer](../scripts/prepare_causal_panel.py) preserves the released randomized rosters. Primary comparisons use the lower-carbohydrate and reference groups at one time per study. All other arms and later visits of an excluded study are kept out of training.

- **NIH Hall 2021.** The first period compared an animal-based ketogenic diet with a plant-based low-fat diet for two weeks. The release includes 16 people, 10 ketogenic first and 6 low-fat first. Four of the 20 completers were unavailable for data sharing. One clinical panel split across days was excluded from the fasting product. The day-14 weight and fat entries use reported changes added to entry measurements. NMR assays use the second visit in the release and liver fat uses the first diet's MRS measurement with timing checks. [Trial](https://www.nature.com/articles/s41591-020-01209-1) · [Public archive](https://osf.io/zdwqb/) · [Assignment and timing checks](CAUSAL_CROSSOVER.md)
- **Bath Hengist 2024.** Sixty adults were randomized to ketogenic carbohydrate restriction, free-sugar restriction, or a moderate-sugar control. The primary comparison uses the ketogenic and control arms at week 4. We also report the sugar comparison and week 12 separately. The trial used sex and activity strata. The simple analysis here uses no block identifiers. Insulin is converted from pmol/L using approximately six per µU/mL, glucose to mg/dL using 18, and C-peptide to ng/mL using 1,000 pg/ng. Tissue data are reported as log fold changes. Muscle measurements are protein abundance, while the adipose measurements are transcripts. [Paper](https://pmc.ncbi.nlm.nih.gov/articles/PMC11384946/) · [Participant workbook](https://researchdata.bath.ac.uk/1366/)
- **Framingham State Food Study.** We linked public releases by ID and visit for 164 adults randomized after a weight-loss run-in. The main contrast compares 20% and 60% carbohydrate for 20 weeks. The 40% arm supplies a separate comparison. Energy provision was adjusted to maintain weight, making this a demanding test for a model learned on freely consumed diets. Use the post-weight-loss visit as the baseline. The released pre-run-in glucose and insulin values cannot supply repeat HOMA observations. [Trial](https://www.bmj.com/content/363/bmj.k4583) · [Lipoprotein analysis](https://doi.org/10.1093/ajcn/nqab287) · [Data dictionaries and validation](CAUSAL_DIET_DATA.md)

**Linked subsets.** In Hall, 11 people had paired fasting glucose, insulin, C-peptide, free fatty acids, weight, fat mass, hepatic fat, LP-IR and total branched-chain amino acids (BCAA). In Bath, 19 across the three arms had the fasting and body-composition panel, BCAA, muscle GLUT4, Akt and PDK4, and adipose GLUT4, HSL and LPL at week 4. Fourteen were in the ketogenic versus control comparison. In Framingham 147 had linked weight, leptin, triglycerides, HDL and LP-IR, including 99 in the primary contrast. The [joint table](causal-joint.csv) uses the identical people for every difference in each named subset. The subsets overlap other analyses and should not be added.

These are selected subsets. Requiring a biopsy or a complete outcome panel can introduce selection bias. No available randomized panel contained repeated direct liver fat, muscle DAG and ceramide species, adipose lipolytic flux, pancreatic secretion, clearance and clamp sensitivity together. The [dataset audit](CAUSAL_LIPIDS.md) documents the additional public and restricted evidence. The earlier [surgery and exercise lipid comparisons](LIPID_SIGNALS.md) retain their observational interpretation.

## How we estimate and test effects

**Within a trial.** [TrialEffects.lean](../NutriForm/Validation/TrialEffects.lean) estimates a common within-arm slope of follow-up on baseline using paired cases. The contrast is the final group difference minus that slope times the initial group difference. The [93-row table](causal-effects.csv) includes final differences, differences in changes, and baseline-adjusted contrasts. Tissue fold measurements have already removed baseline and receive zero additional adjustment. BCAA sums valine, leucine and isoleucine. HOMA1-IR uses fasting glucose in mg/dL times insulin in µU/mL divided by 405. A score from lipoproteins measures a different construct.

The estimated SE uses a jackknife that deletes one person within each arm and sums the resulting arm variances. It does not reconstruct the original randomization blocks. The fasting HOMA contrast in Hall was −0.022 using the final values, −1.275 using changes, and −0.860 after adjustment. The difference reflects a large baseline imbalance in a small released sample. The [NIH crossover analysis](CAUSAL_CROSSOVER.md) also compares end-of-period, paired and sequence estimates for both NIH studies, including the 20-person ultra-processed food trial. A second-period comparison alone cannot isolate the current diet from carryover.

**Missingness.** Effects are paired, available-case estimates. Interpreting them as assignment effects for the randomized population requires comparable follow-up or defensible missing-data assumptions. For sensitivity, suppose the missing participants' mean change in one arm is shifted by `d` from its observed mean and that in the other arm by `−d`. Then the difference in changes shifts by `d` times the sum of missing fractions. The CSV's `missing_delta_to_null` gives the magnitude needed to erase that unadjusted change contrast. It uses released arm counts, excluding unavailable participants outside those rosters. For Bath four-week HOMA, an opposing shift of just 0.088 index units would suffice. This sensitivity calculation leaves missing observations unfilled.

**Transport to a new study.** The [Lean model](../NutriForm/Validation/DietTransport.lean) fits each training study independently. For a given outcome, fit one line per arm through its baseline and follow-up means. Shrink the two slopes toward the common within-arm slope with penalty ten times the source baseline variance. For an eligible target cohort with baseline mean `x`, predict the two arm responses and subtract them. This equals averaging the two lines' difference over all available target baselines, including people whose follow-up is missing. Give each training study equal weight. No held-out outcomes enter the prediction. The primary comparisons are against zero and the mean of the source ANCOVA effects. The arm-blind forecast averages both potential predictions for a participant. The assigned forecast uses the one corresponding to the actual assigned group.

Baseline overlap is the fraction of target values within the intersection of the two training-arm ranges, averaged over training studies. It is a limited diagnostic. In Bath only 3 of 35 eligible HOMA baselines were within the common NIH range. The prediction SE deletes source participants while keeping target baselines fixed. It omits target sampling variance and between-study uncertainty. Trial eligibility, interventions, follow-up, and assay platforms differ. Interpreting transported estimates causally assumes comparable treatment versions and conditional effects, sufficient overlap and no informative selection. The data cast doubt on those assumptions. [Methods for transporting randomized effects](https://pmc.ncbi.nlm.nih.gov/articles/PMC9066547/)

**Added markers.** Separate arm regressions predict HOMA1-IR change from log initial HOMA, then add the log of the insulin × free fatty acid product and fat mass, log C-peptide and log C-peptide/insulin, or both sets. These fits use no later marker as an input. Absolute-change predictions became negative in 12 of 34 Bath cases in the HOMA-only model at penalty 10. We retained that failure and added a log-change sensitivity with a training-arm mean multiplicative residual correction. In this sensitivity the extra markers together increased assigned-outcome MAE from 0.510 to 0.514 in Bath and 0.781 to 0.941 in NIH. The absolute errors in predicting the randomized contrast also increased in Bath (0.479 to 0.507) and fell in NIH (0.985 to 0.915). The log analysis was added after inspecting results. No variant is validated for personal treatment selection. [All 48 estimates](causal-heterogeneity.csv) · [Implementation](../NutriForm/Validation/CausalHeterogeneity.lean)

## Independent checks

**Placebo-controlled prediabetes trial.** [Dwibedi et al.](https://www.nature.com/articles/s41564-025-01932-w) randomized 89 people to broccoli sprout extract or placebo for 12 weeks. Their [Table 3 workbook](https://pmc-oa-opendata.s3.amazonaws.com/PMC11879859.1/41564_2025_1932_MOESM10_ESM.xlsx) links glucose, insulin, C-peptide, HOMA-IR, BMI and a fatty liver index. The index is a calculated proxy for liver fat. Follow-up glucose was available for 35 of 44 assigned extract and 39 of 45 assigned placebo. We adjusted for baseline of the same endpoint. The original paper used additional covariates, so these estimates answer a related analysis question. Our glucose estimate was −0.101 ± 0.127 mmol/L and the published HOMA column gave +0.889 ± 0.544. The released fasting labs do not exactly reproduce reported baseline HOMA. We report the recomputed estimate separately (+0.864 ± 0.537). [Assignment results](causal-prediabetes.csv)

The [pancreatic model](PANCREAS_TRANSFER.md) learned glucose-response slopes from 93 entry-to-first-follow-up pairs in four other cohorts. We supplied the **observed** glucose change of 73 complete trial participants and withheld their insulin and C-peptide outcomes. The active-minus-placebo contrast in log insulin change was +0.158. The calibrated model predicted −0.064. Its mean absolute log error rose to 0.325 from 0.294 for persistence. The C-peptide prediction also had the wrong direction. The test challenges a glucose-only explanation and cannot estimate an individual treatment benefit before the follow-up visit. [Excluded-study scores](causal-pancreas.csv)

**Two aggregate checks.** We separately predicted the difference in mean changes from the average change contrast in the primary training trials. In [KETO-MINOX](CAUSAL_DIET_DATA.md#keto-minox-fasting-amino-acids), the public serum files have no verified cross-visit participant links. The observed BCAA difference was +44.25 µmol/L versus +191.23 predicted. In [Wang et al.](CAUSAL_LIPIDS.md), liver fat change differed by +0.90 percentage points versus −0.49 predicted. We excluded discordant insulin and HOMA tables. Neither aggregate comparison supplies paired participant-level uncertainty. In all eight [external checks](causal-external.csv), including correlated amino acids and their sum, the transferred estimate had more absolute error than zero.

## What randomization cannot settle

Randomization can identify an effect of assignment on a measured outcome. It does not independently randomize a post-treatment tissue lipid, an insulin concentration or weight loss. For complete fasting panels we can decompose log HOMA change algebraically into log glucose change plus log C-peptide change minus log change in the C-peptide/insulin ratio. That identity does not isolate a causal secretion or clearance path. The [formal Lean results](../NutriForm/Validation/TrialEffectProofs.lean) prove standardization under explicit assumptions, a randomization identity and the missingness formula. They also exhibit two mechanisms that agree on all observed assigned outcomes and disagree when the mediator is set independently.

## Run and reproduce

From the repository root, the packaged cohort comparison needs no private records. The example uses a hypothetical cohort mean fasting glucose of 95 mg/dL. It prints study-specific contrasts with an extrapolation warning when applicable.

```sh
lake build nutriform
.lake/build/bin/nutriform ir causal contrast glucose 95
.lake/build/bin/nutriform ir causal --help
```

For the full analyses use Python with NumPy, pandas, requests and openpyxl, plus curl for the existing tracer dependencies. The preparers verify public downloads and retain participant data in ignored `data/build/` directories. The two Wang files are aggregate tables. Other CLI reports print to standard output.

```sh
python3 -B scripts/prepare_feeding_panel.py
python3 -B scripts/prepare_pancreas.py
python3 -B scripts/prepare_causal_diet.py
python3 -B scripts/prepare_causal_panel.py
python3 -B scripts/prepare_causal_crossover.py
python3 -B scripts/prepare_causal_prediabetes.py
python3 -B scripts/prepare_causal_lipids.py
lake build
lake test
nf=.lake/build/bin/nutriform
"$nf" ir causal export-wang
for task in effects joint transport modifiers crossover placebo pancreas external calibrate; do
  "$nf" ir causal "$task"
done
python3 -B -m unittest discover -s scripts -p 'test_causal.py'
python3 -B scripts/causal_report.py
```
