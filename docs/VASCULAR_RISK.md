# Why can people with similar ApoB have different outcomes?

See [seed oils, food processing and heart disease](OIL_CONTEXT.md) for historical US trends, linked mortality analyses and food processing trials.

**One blood measurement leaves out the exposure history, the artery already affected and the processes that turn plaque into an event.** In a new analysis of public NHANES records, extra clinical measurements improved ranking in the main test. They failed to improve the average accuracy of predicted probabilities. This engine cannot estimate how much saturated fat an individual can safely consume.

[All 72 comparisons](vascular-risk.csv) · [Lean models](../NutriForm/Validation/VascularRisk.lean) · [Cohort definitions](../NutriForm/CLI/VascularRisk.lean) · [Study inputs](../scripts/prepare_vascular_cohorts.py)

The [serial coronary imaging analysis](SERIAL_PLAQUE.md) tests baseline and on-treatment ApoB alongside LDL-C, including plaque burden, fibrous cap thickness and lipid content.

See the [six arterial mechanisms and participant-level tests](ARTERY.md) for additional public imaging cohorts, lesion-level validation and tests of transfer across studies.

## What the human evidence says

**Prior exposure and existing disease are worth measuring first.** [CARDIA](https://doi.org/10.1093/eurheartj/ehaf472) followed 4,366 participants with reconstructed exposure from age 18 to 40. A standard deviation higher cumulative ApoB was associated with about 30% higher subsequent ASCVD hazard after adjustment. In a separate [MESA analysis](https://pubmed.ncbi.nlm.nih.gov/31604582/) of 246 people with LDL-C at least 190 mg/dL, estimated ten-year cardiovascular event risks were 3.7% with zero coronary calcium and 20% with detectable calcium. The MESA comparison used an LDL-C range. It did not match lifetime ApoB, measure a dietary intervention or establish lifelong protection.

### Five explanations and their limits

1. **Arterial entry, retention and removal.** Early human coronary lesions showed extracellular lipid alongside proteoglycans in [human tissue](https://pubmed.ncbi.nlm.nih.gov/17303781/). [Tracer measurements in human aortic tissue](https://pubmed.ncbi.nlm.nih.gov/3370021/) support continuing influx and removal of cholesterol. [Reducing proteoglycan binding in mice](https://pubmed.ncbi.nlm.nih.gov/12066187/) reduced lesions. The human studies cannot supply individual retention or removal rates. Plasma clearance by the liver and local removal from the wall are distinct quantities.
2. **Blood pressure, endothelial health and local flow.** In [PREDICTION](https://pubmed.ncbi.nlm.nih.gov/22723305/), existing plaque burden predicted the primary plaque-area endpoint. Low shear stress at particular artery segments added information about lumen narrowing, a secondary endpoint. [Coronary reactivity measurements](https://pubmed.ncbi.nlm.nih.gov/10704159/) also linked severe dysfunction with later events. A blood pressure cuff captures neither local shear nor coronary reactivity. The [joint LDL-C and pressure genetic study](https://pubmed.ncbi.nlm.nih.gov/31475726/) and the intervention trials below support considering pressure separately.
3. **Inflammation and immune response.** [CANTOS](https://www.nejm.org/doi/full/10.1056/NEJMoa1707914) tested an IL-1β intervention after myocardial infarction in patients with elevated hsCRP. At 150 mg the primary event HR was 0.85 (95% CI 0.74–0.98) without lipid lowering. Fatal infections increased with treatment. This evidence concerns a specific pathway and population. A single CRP test is an imperfect indicator of that pathway. In [UK Biobank](https://doi.org/10.1186/s12872-026-06986-0), people with ApoB ≥90 mg/dL and LDL-C/total cholesterol ≥0.60 had 4.6 vs 3.0 ASCVD events per 1,000 person-years at higher vs lower hsCRP. The interaction depended on how inflammation was categorized.
4. **Plaque composition, stabilization and acute events.** At a given calcium volume, greater density was associated with lower risk in [MESA](https://pubmed.ncbi.nlm.nih.gov/24247483/). [Serial CT imaging](https://pubmed.ncbi.nlm.nih.gov/34406326/) associated statin use with denser calcium. In [PROSPECT II](https://doi.org/10.1016/S0140-6736(21)00249-X), untreated lesions with both a large plaque burden and a large lipid-rich core had a four-year lesion-related event rate of 7.0%. The endpoint included angina. [Imaging during acute coronary syndromes](https://pubmed.ncbi.nlm.nih.gov/23810884/) identified rupture, erosion and calcified nodules. A single plaque-volume or calcium score cannot determine rupture probability.
5. **Smoking, glycemia and insulin resistance.** Additional baseline risk and changes to the effect of ApoB are different hypotheses. In [UK Biobank participants with type 2 diabetes](https://doi.org/10.1186/s12944-025-02852-8), the investigators found no clear difference in the ApoB association by smoking, BMI or HbA1c subgroup. These UK Biobank analyses share a source population. Our interaction tests below were also inconclusive. The evidence gives no basis for assuming metabolic health cancels prolonged high ApoB.

### What can actually be inferred from repeated measurements?

The [existing Lean exposure proof](../NutriForm/Validation/ApoBProofs.lean) gives two trajectories ending at 80 mg/dL with integrated exposures of 1,600 and 2,000 mg·year/dL. Even matching the area leaves another problem. Consider a hypothetical stock of material in the artery wall with a fixed fractional removal each period.

```
next stock = (1 − removal) × starting stock + entry × period exposure
```

Starting at 10 with exposure 100, entry 0.02 and removal 0.10 give a final stock of 11. Entry 0.04 and removal 0.30 give the same 11. The [new Lean proofs](../NutriForm/Validation/ArterialProofs.lean) establish this ambiguity and show that reversing two exposures can change the final stock despite identical integrated exposure. These are mathematical statements conditional on this recurrence. The example uses arbitrary units and provides no fitted human rates. Serial plaque imaging alone also reflects remodeling, inflammation and calcification.

## New participant-level test

**Question.** Does measuring additional factors improve prediction of a death attributed to diseases of the heart within 60 months of the examination? We trained on 2007–10 and evaluated once per model on different participants examined in 2011–14. This is retrospective temporal validation within the same US survey. The calendar years of outcome follow-up overlap. No comparison matches lifetime ApoB. The outcome includes some nonatherosclerotic deaths and misses nonfatal events.

The core variables were age, recorded sex and reported prior coronary heart disease, heart attack or stroke. All models were fit separately. The comparison model adds baseline ApoB to the core. The combined model then adds systolic blood pressure, current smoking, HbA1c and BMI. Each of the four product terms multiplies one additional feature by centered ApoB.

| Held-out model | ROC AUC ↑ | Mean predicted | Brier × 1,000 ↓ |
|---|---:|---:|---:|
| Core | 0.800 | 1.24% | 5.597 |
| Core + ApoB | 0.802 | 1.23% | 5.613 |
| Core + ApoB + systolic pressure | 0.788 | 1.22% | 5.578 |
| Core + ApoB + smoking | 0.862 | 1.29% | 5.728 |
| Core + ApoB + HbA1c and BMI | 0.819 | 1.25% | 5.564 |
| Combined without ApoB | 0.860 | 1.33% | 5.641 |
| Combined | 0.866 | 1.32% | 5.665 |
| Combined + four ApoB products | 0.753 | 1.27% | 5.528 |

**41 deaths among 2,890 training participants and 22 among 2,663 test participants.** The weighted observed test rate was 0.56%. ROC AUC measures ranking, and Brier error measures squared probability error. Smoking contributed much of the ranking gain in the separate comparisons. The combined model overpredicted the average rate by more than twofold. Its Brier improvement over core + ApoB was −0.052 per 1,000 with a conditional standard error of 0.227. The apparent improvement from adding products was +0.136 with SE 0.152, while ranking worsened. Even adding ApoB to the combined clinical variables offered little short-term predictive gain. A short-window forecast conditioned on existing disease cannot estimate the causal effect of decades of exposure.

**Direct check at similar ApoB.** For each test case, compare its predicted risk to every noncase with the same recorded sex and history indicator, age within five years, and ApoB within the specified tolerance. Count a tie as half a win and weight each pair by the product of the survey weights. Controls can be reused. Pair counts are dependent, and the product weights are descriptive.

| ApoB tolerance | Cases covered | Pairs | Core + ApoB concordance | Combined |
|---|---:|---:|---:|---:|
| Within 5 mg/dL | 21 of 22 | 310 | 0.636 | 0.681 |
| Exact recorded value | 13 of 22 | 27 | 0.806 | 0.680 |

The direction reversed when tightening the match. The covered cases and weights changed too. This exploratory check cannot establish a dependable advantage among people with identical measured ApoB.

**Sensitivity checks.** The combined model's Brier gain per 1,000 was −0.263 in 2011–12 and +0.156 in 2013–14. It was −0.067 over 58 months, −0.059 without survey weights and +0.098 with stronger ridge regularization. For all-cause mortality, 132 test deaths, ranking improved from 0.702 to 0.734 and Brier error increased from 38.627 to 38.810 per 1,000. These checks reuse participants.

## Inflammation and insulin resistance

These smaller analyses fit 2007–08 and test 2009–10 over 96 months. Both sides of each comparison use the same people. We compare the combined model to adding one measurement, then add a single product with ApoB. These panels reuse people from the primary training sample. They provide no independent replication of the primary analysis.

| Added feature | Training deaths / n | Test deaths / n | ROC AUC before → after | Brier gain × 1,000 (conditional SE) |
|---|---:|---:|---:|---:|
| log(1 + CRP in mg/L) | 32 / 1,378 | 36 / 1,511 | 0.796 → 0.824 | +0.487 (0.238) |
| Same feature after restricting CRP to ≤10 mg/L | 25 / 1,245 | 27 / 1,348 | 0.775 → 0.770 | −0.025 (0.011) |
| log(HOMA-IR) | 23 / 1,133 | 23 / 1,272 | 0.835 → 0.852 | +0.150 (0.156) |

The CRP restriction removed nine test deaths and changed the population being fit and scored. The remaining data do not distinguish persistent inflammation from a transient high reading. The estimated HOMA-IR gain was smaller than its conditional SE. Adding ApoB × CRP to the unrestricted model and ApoB × HOMA-IR to the fasting model gave gains of −0.001 and −0.012 respectively. These are exploratory prediction tests on a log-odds scale. They cannot establish biological interaction, mediation or a clinical cutoff.

## Separate check across randomized trials

Could the one-year gap in achieved systolic pressure improve prediction of a trial's primary cardiovascular hazard ratio? All three trials randomized systolic targets below 120 vs below 140 mmHg. We fit a line through zero from the achieved pressure gap in mmHg to log hazard ratio. The comparison simply carries forward the arithmetic mean training HR. The HR inputs use the original primary reports.

| Trial | Intensive / standard SBP at one year | Observed HR (95% CI) | Prediction trained on SPRINT |
|---|---:|---:|---:|
| [SPRINT](https://pmc.ncbi.nlm.nih.gov/articles/PMC4689591/) | 121.4 / 136.2 | 0.75 (0.64–0.89) | Training |
| [ACCORD BP](https://pubmed.ncbi.nlm.nih.gov/20228401/) | 119.3 / 133.5 | 0.88 (0.73–1.06) | 0.759 |
| [BPROAD](https://pubmed.ncbi.nlm.nih.gov/39555827/) | 121.6 / 133.2 | 0.79 (0.69–0.90) | 0.798 |

Mean absolute HR error decreased from 0.085 to 0.065 across the two excluded trials. ACCORD preceded SPRINT. In a chronological check using both earlier trials for training, the prediction for BPROAD was 0.846 and the constant was 0.815. Error increased from 0.025 to 0.056. BPROAD is counted in both comparisons.

The intervention evidence supports a role for blood pressure. Confidence in this specific transfer formula is low. SPRINT excluded diabetes, the other two trials enrolled people with type 2 diabetes, and their primary composites differ. ACCORD BP used nonfatal infarction, nonfatal stroke or cardiovascular death. BPROAD also included heart failure, and SPRINT included acute coronary syndrome and heart failure. Achieved gaps are post-randomization measurements. This test assumes access to the gap and cannot show that changing pressure alters the slope of ApoB risk.

## Data and reproduction

From the `nutriform` directory with the pinned Lean toolchain, Python 3 and pandas installed, run the following. First use of the preparation script downloads public CDC files. Only aggregate outputs are included in this report.

```sh
lake build
lake test
make prepare-vascular
.lake/build/bin/nutriform diet validate risk > data/build/risk.csv
diff -u docs/vascular-risk.csv data/build/risk.csv
.lake/build/bin/nutriform diet validate pressure
python3 -B -m unittest discover -s scripts
```

The [38 pinned SHA-256 digests](../data/curated/sources/nhanes-vascular.sha256) cover all four cycles, including mortality. Both downloads and cached inputs must match. These are project pins from CDC downloads that reproduced the existing panel byte for byte. If a digest changes, review the release and downstream differences before updating it. Use `python3 scripts/prepare_vascular_cohorts.py --source DIRECTORY` to reuse another cache. The [preparation script](../scripts/prepare_vascular_cohorts.py) joins the public files by SEQN within cycle, checks uniqueness and strips the identifier. Keep the analytic input in the ignored `data/build/nhanes/` directory. Use these files only for statistical analysis in accordance with [NCHS public-use restrictions and caveats](https://www.cdc.gov/nchs/data/datalinkage/public-use-linked-mortality-file-description.pdf).

| Cycle | Age 40–79 | Positive fasting weight and ApoB | Linkage eligible | Complete primary data | Available at 60 months or died |
|---|---:|---:|---:|---:|---:|
| 2007–08 | 3,586 | 1,457 | 1,457 | 1,379 | 1,379 |
| 2009–10 | 3,710 | 1,593 | 1,591 | 1,511 | 1,511 |
| 2011–12 | 3,240 | 1,360 | 1,358 | 1,276 | 1,276 |
| 2013–14 | 3,463 | 1,456 | 1,454 | 1,396 | 1,387 |

* **Measurements.** [ApoB and fasting weights](https://wwwn.cdc.gov/Nchs/Data/Nhanes/Public/2013/DataFiles/APOB_H.htm) use LBXAPB in mg/dL and WTSAF2YR. We normalize weights separately within each train or test set. Age and recorded sex come from DEMO. We average all positive BPXSY1–4 readings in BPX, use measured BMI from BMX and HbA1c percent from GHB. [Smoking](https://wwwn.cdc.gov/Nchs/Data/Nhanes/Public/2011/DataFiles/SMQ_G.htm) requires 100 lifetime cigarettes and current daily or occasional use. [Medical history](https://wwwn.cdc.gov/Nchs/Data/Nhanes/Public/2011/DataFiles/MCQ_G.htm) requires known answers on MCQ160C/E/F. Conditions and medications outside these variables, including lipid treatment, can shift measured levels and subsequent risks.
* **Additional assays.** We convert [CRP](https://wwwn.cdc.gov/Nchs/Data/Nhanes/Public/2009/DataFiles/CRP_F.htm) from mg/dL to mg/L. The fasting subset requires 8–23 completed fasting hours and no reported diabetes diagnosis (DIQ010 2 or 3, including borderline). [HOMA-IR](https://pmc.ncbi.nlm.nih.gov/articles/PMC6029495/) uses fasting glucose in mg/dL × insulin in µU/mL divided by 405. It is a proxy. We use published [NHANES insulin values](https://wwwn.cdc.gov/Nchs/Data/Nhanes/Public/2009/DataFiles/GLU_F.htm) including the survey's adjustment for its assay switch.
* **Outcomes.** The [2019 public mortality release](https://ftp.cdc.gov/pub/Health_Statistics/NCHS/datalinkage/linked_mortality/) and [dictionary](https://www.cdc.gov/nchs/data/datalinkage/public-use-linked-mortality-files-data-dictionary.pdf) define eligibility, vital status, cause and months since the examination. The target uses code 001 with death at or before the horizon. Other deaths count as competing events with target zero. For all-cause mortality any death in the window counts. Survivors with shorter recorded follow-up are excluded. NCHS substituted synthetic follow-up or cause for selected records while preserving vital status. Nonresponse, linkage exclusions and missing measurements may bias estimates. We used the original subsample weights without further nonresponse adjustment.
* **Estimation.** [Lean](../NutriForm/Validation/VascularRisk.lean) fits weighted logistic regression with Newton updates and a Cholesky solve using Float. Training weights average one. The penalty is half the sum of squared slopes, with a free intercept. A sensitivity fit multiplies the penalty by ten. Continuous inputs are (age−60)/10, (ApoB−100)/25, (SBP−125)/20, HbA1c−5.5 and (BMI−27)/5. No holdout information determines scaling or fitted coefficients. This is a retrospective investigation with multiple exploratory comparisons. No model was selected for clinical use.
* **Uncertainty.** Gain equals reference Brier error minus candidate error. The SE uses masked survey strata and primary sampling units. Within each stratum, sum centered weighted paired loss differences by PSU and divide by total test weight. Multiply the sample variance of those contributions by the number of PSUs and sum across strata before taking the square root. This treats fitted models as fixed. It omits training uncertainty and systematic bias. No inference is made from the number of matched pairs. An independent numerical check with a BFGS optimizer reproduced the reported summaries within 0.000001. The exact proofs cover the stated algebraic claims. Numerical estimates and biological assumptions remain empirical.
* **Which experiment to run next.** Use a separate cohort with repeated ApoB, blood pressure, smoking and treatment histories, baseline and follow-up plaque burden and composition, and adjudicated first events. Hold out entire cohorts. Compare history alone, history plus imaging, and then interactions, each against the same people and endpoint. For a dietary question, additionally specify the food, replacement nutrient, duration and actual lipid response. Comparing populations by saturated fat percentage alone cannot recover those quantities.
