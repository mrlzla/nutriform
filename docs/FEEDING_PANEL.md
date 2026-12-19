# Can personal measurements improve longitudinal predictions?

See [personal longitudinal forecasts](PERSONAL.md) for multi-parameter updates, replay examples and comparisons against the earlier models.

See [the larger longitudinal tests](PROSPECTIVE.md) for updated meal forecasts and separate cohorts with diabetes and cardiovascular follow-up.

**Yes for short-term weight and fat change in both feeding studies.** Adding entry age, recorded sex, body weight, fat mass and resting expenditure to one week of observations reduced weight error by 34% when the low-fat/ketogenic trial was excluded and by 24% when the processing trial was excluded. The average errors improved more reliably than the prediction intervals. The model still cannot predict an individual's response precisely.

[Feeding forecasts](feeding-panel.csv) · [Fluid forecasts](feeding-fluid.csv) · [Exercise](TRAINING_RESPONSE.md) · [Appetite](INTEGRATED_APPETITE.md) · [Compartment model](FLUID_COMPOSITION.md) · [Genetic interactions](feeding-genotype.csv)

## Public data and separation

Two NIH inpatient crossover archives provide 36 enrollment records and 72 diet periods. The data are measured repeated observations. They are small, short experiments at one center. The study split holds out both periods from every person in the receiving archive. Identifiers are study-specific and cannot independently establish whether anyone ever enrolled in both protocols. We made no attempt to identify or link people across trials.

| Source | Public sample used | Measurements and role |
|---|---|---|
| [Hall 2019](https://pubmed.ncbi.nlm.nih.gov/31105044/) · [Open Science Framework archive](https://osf.io/khqug/) | 20 adults, each completing 14 days per diet | Ultra-processed vs unprocessed (UPF), 560 food days. One missing final fat measurement. |
| [Hall 2021](https://pubmed.ncbi.nlm.nih.gov/33479499/) · [Open Science Framework archive](https://osf.io/zdwqb/) | 16 adults in the public baseline roster, each assigned 14 days per diet | Animal-based ketogenic vs plant-based low-fat (LCLF), 447 food days. One missing day 9. The original paper reports a larger cohort. |
| [Three training supplements](TRAINING_RESPONSE.md#studies-and-extraction) | 250 adults with paired tests, including controls | Peak oxygen uptake, repeated tests where available, and demographic and baseline activity data in the treadmill trial. |
| [Two preload experiments](INTEGRATED_APPETITE.md#trial-data) | Published subgroup means | Serial hormone, gastric and appetite measurements with subsequent buffet intake. No individual covariance can be recovered. |
| [Eight FTO trials, Figure 2](https://www.bmj.com/content/354/bmj.i4707) | Published intervention interaction estimates from a pooled analysis of 9,563 participants | Separate trial-level tests of a genetic treatment interaction. We do not have genotypes for the two feeding panels. |

The [preparation script](../scripts/prepare_feeding_panel.py) verifies both downloaded archives against the OSF SHA-256 values before reading SAS tables. It joins measurements by source participant and diet, with exact date matching for hunger, activity and chamber readings. All paired baseline records are required. Six weight-only rows for an additional ID outside the LCLF baseline roster were excluded. We average available intake days within the designated windows. Records without an assay remain missing. Published fasting group summaries can differ from raw available-case means. The analysis uses the released tables throughout.

Within each comparison, both models see identical participants and periods. A participant contributes their mean period loss, so someone observed in both periods receives the same total weight as someone with a single eligible period. There was no washout. We rerun the main contrasts using only first periods because [the order analysis](https://pubmed.ncbi.nlm.nih.gov/39163976/) found order effects, particularly in the macronutrient trial. The role-reversed fits are retrospective replications across protocols. Neither is a blinded prospective deployment.

## Forecasts with day-seven information

| Outcome | Processing → LCLF, history → personal MAE | LCLF → processing, history → personal MAE |
|---|---:|---:|
| Mean intake, days 8–14, kcal/day | 198.93 → **164.50** | 198.74 → **188.48** |
| Weight change from morning day 7 to 14, kg | 0.605 → **0.399** | 0.710 → **0.539** |
| Final versus initial fat mass within the period, kg | 0.636 → **0.516** | 0.489 → **0.401** |
| Period-end Matsuda insulin sensitivity index | 2.030 → **1.999** | 1.479 → **1.253** |

The simple history model uses the crossover period, mean intake through day 7 and weight change through day 7. The personal model adds entry age, recorded sex, weight, fat mass and resting energy expenditure. All measured starting characteristics come from study entry. Fat change covers the whole diet period and is partly underway by the forecasting cutoff. Matsuda is the reported oral glucose tolerance test index for that period. These are forecasts after an observation week, not predictions made before diet assignment.

For next-week weight, 9 of 16 LCLF participants and 13 of 20 UPF participants had smaller errors. The average paired gains were 0.206 kg (SE 0.097) and 0.171 kg (SE 0.069). First-period-only gains were smaller but positive, 0.097 and 0.047 kg. Weight and fat gains persisted across ridge penalties 1, 10 and 100. For intake and Matsuda, changing the penalty reversed at least one result. Matsuda forecasts in the first LCLF period worsened from 1.83 to 2.10. These covariates are a set. A gain does not establish a causal contribution from any one characteristic.

Adding sodium and protein/carbohydrate energy shares made next-week weight predictions worse in both directions. Adding measured first-week activity and chamber respiratory quotient to that model gave inconsistent results. Only participants with matching data enter the latter test. The releases contain neither a complete lifetime training history nor enough information to infer it. The separate [exercise tests](TRAINING_RESPONSE.md) found that baseline fitness helped relative to a training-mean comparator in some transfers but did not consistently beat predicting zero change.

### Do measured entry blood markers add information?

The scripts use the UPF release's `FilterBloodMeasures.sas` codes 6, 36 and 33 and LCLF's named glucose, insulin and high-sensitivity CRP assays. Only entry measurements enter the feature vector. The endpoint is the later measurement for each dietary period. For both datasets fasting HOMA-IR is glucose in mg/dL times insulin in µU/mL divided by 405. This reproduces the nonmissing UPF flag 37 values to numerical precision. HOMA-IR estimates resistance. Matsuda estimates sensitivity. They are distinct from a clamp.

| Tested outcome and entry feature | LCLF test MAE | UPF test MAE |
|---|---:|---:|
| Matsuda, add entry HOMA-IR to personal model | 2.00 → 1.81 | 1.25 → 1.05 |
| HOMA-IR, add entry HOMA-IR to personal model | 0.83 → 0.74 | 0.80 → 0.71 |
| HOMA-IR, additionally include entry CRP on matched cases | 0.78 → 0.73 | 0.75 → 0.71 |
| hsCRP, mg/L, add entry CRP to personal model | 1.79 → 1.09 | 2.11 → 1.59 |
| hsCRP, carry entry CRP forward vs personal plus entry CRP | **0.93** → 1.09 | **1.06** → 1.59 |

HOMA-IR tests had 16 and 19 eligible people respectively. CRP tests had 12 and 20. When both entry assays were required, the HOMA-IR comparisons used 12 and 19. Missing assays were omitted, never zero-filled. The HOMA-IR predictor including its baseline measurement still overpredicted the LCLF endpoint by 0.63 and underpredicted UPF by 0.50 on average. Small reductions in error after adding CRP cannot identify inflammatory causation. The insulin/CRP tests were added after the initial 62 model comparisons when the compatible assay dictionaries were verified.

## Water, glycogen and tissue changes

The [dynamic body composition model](FLUID_COMPOSITION.md) transfers two separately calibrated responses to carbohydrate and sodium changes. It accounts for movement of water and glycogen and changing energy storage in fat and hydrated lean tissue. Across Hall 2016 and Buga 2021 the study-weighted scale error fell from 2.89 to 2.01 kg and the fat-free error from 2.01 to 1.00 kg. DXA fat error increased from 0.98 to 1.01 kg.

We also applied both models to the two participant panels without fitting to their measurements. The [individual test](../NutriForm/Validation/FluidPanel.lean) assumes pre-diet maintenance of 1.5 times entry resting expenditure, 50% carbohydrate energy and 3,500 mg sodium/day. It holds each first-week intake constant through the period. Reference values are assumptions, not measured diets. We varied the maintenance multiplier from 1.3 to 1.7 and tested first periods separately. Each period starts at equilibrium, which particularly limits second-period interpretation.

| Excluded trial | Outcome | No change | Adaptive expenditure | With water and glycogen |
|---|---|---:|---:|---:|
| LCLF | Next-week weight, kg | 0.923 | 0.830 | 0.754 |
| UPF | Next-week weight, kg | 0.688 | 0.796 | 0.753 |
| LCLF | Whole-period fat, kg | 0.856 | 0.551 | 0.589 |
| UPF | Whole-period fat, kg | 0.507 | 0.484 | 0.499 |

Including fluids helped relative to the prior mechanistic weight forecast, but still missed the UPF zero-change benchmark. Fat error increased. These trials cannot separately validate the inferred intracellular and extracellular water changes.

## How well did appetite transfer?

The [integrated appetite tests](INTEGRATED_APPETITE.md) use measured gastric retention, ghrelin, CCK and GLP-1 to estimate hunger, then next-meal intake in a separate whey challenge. Hunger error fell from 6.33 to 6.04 mm versus no change. Hormones alone scored 5.96 mm. The integrated model's next-meal error was **163.33 kcal**, far above no change at 52.83 or gastric retention alone at 52.34. The study means were partly digitized. The ultrasound and blood observations are conditional inputs, so these tests cannot predict hunger from an ingredient list.

In the NIH archives, ratings generally began in week two. The participant test therefore uses hunger and fullness ratings collected by day 11 and forecasts mean intake on days 12–14. The baseline uses observed intake through day 11, period, day-seven weight change, personal features and week-one composition. Adding the ratings worsened error from 214.37 to 215.07 kcal/day in LCLF and from 215.86 to 217.35 in UPF. The available subsets were 16 people with 30 periods and 18 people with 32 periods respectively. The combined evidence does not justify converting hormone or hunger scores into a daily calorie adjustment.

## Genetics and exercise

For each of eight trials, estimate the FTO treatment interaction on weight change using only the other seven published trial estimates. We weight by the reciprocal squared width of each reported 95% confidence interval. Score the held-out studies equally. Mean absolute error was **0.315 kg per allele** versus **0.280** for no interaction. All eight reported trial intervals include zero. Durations and interventions differ. This is a test of a particular variant or proxy and exposure contrast. It cannot establish the predictive value of a full genetic profile. The [Lean implementation](../NutriForm/Validation/GenotypeTransfer.lean) leaves unknown allele counts unknown. [Livingstone et al., Figure 2](https://www.bmj.com/content/354/bmj.i4707)

The exercise model uses [three sets of paired oxygen-uptake tests](TRAINING_RESPONSE.md). Baseline adjustment reduced mean absolute error from 4.38 to 3.00 mL/kg/min in Renwick when calibrated on Bonafiglia. Reversing the studies produced 4.24 versus 2.73 for no change. A within-study five-fold test in 137 participants with recorded age, sex and baseline activity yielded 3.00 versus 2.98 for baseline and treatment arm only. The exercise error bands use a separate residual method. Their coverage was poor in several transfers.

## Estimation and uncertainty

The [Lean model](../NutriForm/Validation/FeedingPanel.lean) fits ridge regressions with an unpenalized intercept, fixed unit scaling and inverse period-count weights normalized to a mean of one. The primary penalty is 10. Simpler references are persistence of intake, zero change in mass, the training mean for Matsuda or the person's entry value for fasting HOMA-IR and CRP. No exclusions depend on a test participant's error. Values from different endpoints have different units, and there is no composite health score.

For a two-stage forecast, the source study supplies observed mean intake on days 8–13 for fitting the weight response. In the excluded study the first stage estimates those calories strictly from day-seven inputs. A day-14 morning weighing precedes day-14 intake. No future intake is passed to the weight stage at test time. Error changed from 0.517 to 0.574 kg on LCLF and from 0.543 to 0.543 kg on UPF. A separate intermediate estimate did not improve prediction here.

Uncertainty follows a participant-block version of [jackknife+](https://arxiv.org/abs/1905.02928). Omit one source participant at a time, refit every stage, and take that person's largest absolute error across eligible periods. Subtract and add that radius to each receiving-period prediction made by that refit. With n calibration people take the `floor(0.1 × (n+1))` order statistic from the lower values and the same rank from the top of the upper values. A participant is covered if all available periods are covered. Interval score is width plus ten times distance outside the bounds, averaged within people first. Paired gain SE is the sample SD of per-person loss differences divided by the square root of the number of people. It conditions on the fitted models.

**The 80% target is descriptive under a change of study.** It is not a coverage guarantee. The personal next-week weight intervals covered 16/16 and 18/20 people but averaged 4.53 and 3.08 kg wide in LCLF and UPF. Intake intervals were 1,358 and 930 kcal/day wide. Independent studies, populations and diet orders can shift the error distribution. The intervals include estimation and prediction error from the refitted pipeline, without a separate measurement-error model for every input. Some bands for nonnegative outcomes extend below zero on the unconstrained regression scale.

## Reproduce

From the repository root with Lean, pandas, requests and NumPy available, run the following. The two public feeding archives and derived participant records stay in the ignored build cache. The exercise supplements have a separate [reproduction procedure](TRAINING_RESPONSE.md#reproduction).

```sh
lake build
lake test
python3 -B scripts/prepare_feeding_panel.py
.lake/build/bin/nutriform diet validate feeding-panel > docs/feeding-panel.csv
.lake/build/bin/nutriform diet validate longitudinal-panel fluid > docs/feeding-fluid.csv
.lake/build/bin/nutriform diet validate longitudinal-panel genotype > docs/feeding-genotype.csv
.lake/build/bin/nutriform diet validate longitudinal-panel exercise-csv > docs/training-response.csv
.lake/build/bin/nutriform diet validate longitudinal-panel appetite > docs/panel-appetite.csv
.lake/build/bin/nutriform diet validate longitudinal-panel csv > docs/panel-scores.csv
.lake/build/bin/nutriform diet validate longitudinal-panel rows > docs/panel-rows.csv
.lake/build/bin/nutriform diet compartments 14 2400 300 3500 25 2200 150 2800
python3 -B -m unittest discover -s scripts -p 'test_feeding_panel.py'
python3 -B scripts/upf_report.py
python3 -B scripts/feeding_report.py
```

Open `data/build/feeding.html` for both directions and all 82 comparisons. The compartment example takes duration in days, reference maintenance kcal/day, carbohydrate g/day, sodium mg/day, opening fat kg, and the new daily calories, carbohydrate grams and sodium milligrams. Its predictions are exploratory.
