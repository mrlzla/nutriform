# From food processing to measured health outcomes

See [the larger longitudinal tests](PROSPECTIVE.md) for updated meal forecasts and separate cohorts with diabetes and cardiovascular follow-up.

The [participant-level validation report](FEEDING_PANEL.md) tests personal measurements and prediction intervals across separate feeding and exercise trials.

See the [six adaptation models and their excluded-study results](ADAPTIVE_PROCESSING.md) for the next set of tests.

**Food composition and processing codes added modest information about baseline waist, insulin resistance and inflammation. They did not improve prediction of later heart-disease death once clinical and blood measurements were known.** Separately, cohort studies found higher rates of cardiovascular events in groups consuming more ultra-processed food (UPF). The two tests ask different questions. A group association can coexist with little incremental prediction for individuals.

[Trial and cohort comparisons](upf-health-scores.csv) · [Study inputs and outputs](upf-health-rows.csv) · [Participant-model comparisons](upf-health-cohort.csv) · [Lean pathway](../NutriForm/Validation/ProcessingHealth.lean) · [Lean cohort analysis](../NutriForm/Validation/ProcessingCohort.lean)

## What is connected

| Step | Evidence | How to use it |
|---|---|---|
| Structure → eating rate and intake | [Four excluded meal studies](UPF.md) | The texture rule improved mean error in all four. It underestimated the larger drops in daily intake. |
| First course → next meal | [Food and timing experiments](PROCESSING_SATIETY.md) | Estimate displaced calories, then count the first course itself. Subjective fullness and time to the next meal remain distinct outcomes. |
| Daily intake → weight and fat change | [Two excluded feeding trials](PROCESSING_BODY.md) | A two-week linear rule substantially overestimated weight change at eight weeks. Fat-mass estimates were closer when supplied the trial’s reported intake. |
| Weight → HOMA-IR, Matsuda index, ApoB and CRP | [Published measurements below](#diet-trials-and-blood-markers) | Separate endpoint checks. Only the kg-based HOMA-IR, ApoB and CRP slopes enter the meal scenario. |
| Processing codes and clinical data → heart-disease death | [Linked US records](#individual-predictions-in-a-later-survey-cycle) | Test added value with measured baseline markers. No predicted marker is substituted for a measurement. |
| UPF share → later disease incidence | [US and UK prospective cohorts](#incident-cardiovascular-disease) | Compare published adjusted associations. These do not identify mediation by an ingredient. |
| Mitochondrial function | [Muscle and blood-cell evidence](PROCESSING_MITO.md) | A separate exercise benchmark uses directly measured muscle respiration. The human feeding evidence cannot calibrate a UPF-specific effect. |

The linked scenario applies a change to **one meal each day**, leaving the remaining diet fixed. It estimates the reference-relative energy change from texture and density, optionally adds a snack and subtracts the calories displaced. Displacement is capped at the modeled meal's energy in scenarios. The experimental benchmark also exposes the raw model's impossible predictions. The scenario applies the Hall weight and fat slopes to the net daily difference and carries the weight difference through three marker slopes. It accepts 1–56 days and snack intervals of 15–120 minutes as modeling limits. The joint calculation has no end-to-end validation as a personal forecast.

Emulsifier intake, polar compounds, specific aldehydes and intestinal markers retain their [separate measurements](UPF.md). We could not identify an independent longitudinal conversion from those measurements to systemic CRP, ApoB or cardiovascular events. An unknown link remains unestimated. It does not imply zero effect.

## Diet trials and blood markers

The [marker code](../NutriForm/Validation/ProcessingMarkers.lean) fits a slope through zero, `Σ(weight change × marker change) / Σ(weight change²)`, to the published changes in two diet arms per training trial. This is a deliberately simple test of how much weight alone explains. Randomization applies to diets. Achieved weight change is a post-treatment observation.

* [Tay et al., Tables 3 and 4](https://www.jacc.org/doi/10.1016/j.jacc.2007.08.050) randomized 88 adults to two energy-restricted diets for 24 weeks. Mean weight changes were −11.9 and −10.1 kg. HOMA-IR changed by −0.81 and −0.97, ApoB by −2 and −5 mg/dL after conversion from g/L, and CRP by −1.11 and −1.27 mg/L using the published change column. The respective slopes are 0.0798 HOMA-IR units, 0.305 mg/dL and 0.107 mg/L per kg.
* [NORDIET, Table 3](https://doi.org/10.1111/j.1365-2796.2010.02290.x) provided the six-week test. Control and Nordic diet arms changed weight by +0.03 and −3.00 kg. The Nordic arm's ApoB fell by 9 mg/dL against a predicted fall of 0.91. Control ApoB rose by 16 against a predicted 0.01. The baseline of zero change yielded mean absolute errors of 12.50 mg/dL for ApoB, 0.165 for HOMA-IR and 0.215 mg/L for CRP. The weight rule gave **12.04, 0.174 and 0.374**. Weight alone missed most of the ApoB contrast and worsened the other two forecasts.
* [Kitabchi et al., Table 1](https://pmc.ncbi.nlm.nih.gov/articles/PMC3687312/) provided a separate sensitivity calibration. At six months, two groups of 12 women lost 9.8% and 9.3% of body weight. Their Matsuda indices rose from 2.7 to 6.7 and from 2.6 to 3.5. Similar weight losses accompanied very different responses. Fitting the same equation with signed percent weight change gives −0.261 Matsuda units per percentage point. Higher Matsuda indicates greater estimated insulin sensitivity. Higher fasting HOMA-IR indicates greater resistance. Neither is a clamp.
* [Hall et al., Table 3, oral glucose tests and Supplementary Table 1](https://pmc.ncbi.nlm.nih.gov/articles/PMC7946062/) were excluded from the marker fits. The two-week UPF minus unprocessed contrast in weight change was 1.8 kg, or 2.30% of initial mean weight of 78.2 kg. The corresponding period-end gaps were 0.6 HOMA-IR units and 1.0 mg/L hsCRP in the PMC manuscript, against forecasts of 0.14 and 0.19. The Matsuda gap was −0.6, close to the −0.60 estimate. The study reported an inconclusive Matsuda difference (P = 0.1). Rounding, the different time windows and the comparison of changes in weight with end-of-period marker levels make the apparent precision misleading. Hall supplies the body-composition calibration elsewhere and cannot independently validate that entire chain.

### Did the pathway predict the eight-week inflammation result?

[UPDATE, Table 2](https://www.nature.com/articles/s41591-025-03842-0/tables/2) reported a UPF minus minimally processed CRP change of **+0.42 mg/L** after sign reversal, with 95% CI −0.88 to +1.72 and P = 0.519. Neither the Hall nor Tay calibration uses UPDATE. The three rows below reuse the same test outcome.

| Information supplied by UPDATE | Weight contrast used, kg | Predicted CRP contrast, mg/L | Absolute error, mg/L |
|---|---:|---:|---:|
| Observed weight contrast | 0.96 | 0.10 | 0.32 |
| Reported daily intake contrast of 327.3 kcal and duration | 4.64 | 0.50 | 0.08 |
| Diet category and duration only, with Hall intake difference | 7.20 | 0.77 | 0.35 |

The no-change error was 0.42 mg/L. The closest CRP forecast came from a large overestimate of weight change paired with a low CRP response per kg. These errors partly canceled. All predictions, including zero, are compatible with the wide trial interval. CRP is a nonspecific marker. This test cannot establish that the menus caused systemic inflammation or that weight mediated the observed difference.

## Individual predictions in a later survey cycle

The [preparation script](../scripts/prepare_processing_health.py) extends the [NHANES food and mortality linkage](OIL_CONTEXT.md). Participants were 40–79 years old, with reliable day-one recall, eligible follow-up, complete records, positive fasting weight, recorded fasting hours 8–23 and no reported diabetes diagnosis. The sample includes people with a history of cardiovascular disease. Of 9,018 adults in the original sample, 824, 1,103 and 1,230 met the new criteria in each successive two-year cycle.

Calibration used 2005–08 only, 1,927 adults and 37 heart-disease deaths. Testing used 2009–10 only, 1,230 other adults and 21 heart-disease deaths. This is a temporal test in one survey program. It's separate from the independent studies above. The endpoint is a public underlying cause code of 001 within 96 months after examination. Other deaths count as competing events. Public records can have altered follow-up or cause information. [NCHS mortality file](https://www.cdc.gov/nchs/data/datalinkage/public-use-linked-mortality-file-description.pdf)

The numeric inputs use fasting survey weights, the published [2005 ApoB](https://wwwn.cdc.gov/Nchs/Data/Nhanes/Public/2005/DataFiles/TRIGLY_D.htm) and [later ApoB assays](https://wwwn.cdc.gov/Nchs/Data/Nhanes/Public/2009/DataFiles/APOB_F.htm), [CRP](https://wwwn.cdc.gov/Nchs/Data/Nhanes/Public/2009/DataFiles/CRP_F.htm) multiplied by ten to obtain mg/L, and HOMA-IR calculated as glucose (mg/dL) times insulin (µU/mL) divided by 405. We add 1.148 mg/dL to 2005–06 glucose using the [CDC crossover equation](https://wwwn.cdc.gov/Nchs/Data/Nhanes/Public/2007/DataFiles/GLU_E.htm). The [2009–10 insulin release](https://wwwn.cdc.gov/Nchs/Data/Nhanes/Public/2009/DataFiles/GLU_F.htm) already incorporates a method adjustment. Complete-case selection and requiring a dietary recall may affect representativeness.

The core variables are age, sex, current and former smoking, prior disease, education, income and its missingness indicator, and total calories. Food adds coded UPF calorie share and uncertain share, energy density of all caloric items including beverages, fiber, saturated fat, sweet drinks and processed meat. The density measure differs from non-beverage meal density. These partial food labels cannot recover chewing speed, additive dose or oil reuse. Clinical variables add BMI, waist, systolic pressure and HbA1c. Blood adds measured ApoB, log HOMA-IR and log(1 + CRP).

| Baseline measure | Core MAE | Core plus food MAE | Gain from adding UPF and unknown codes to composition alone |
|---|---:|---:|---:|
| BMI, kg/m² | 4.769 | 4.693 | +0.033 |
| Waist, cm | 11.425 | 11.253 | +0.064 |
| ApoB, mg/dL | 19.727 | 19.703 | −0.010 |
| HOMA-IR | 1.866 | 1.813 | +0.029 |
| CRP, mg/L | 3.851 | 3.707 | −0.006 |

**These are concurrent marker estimates.** Even after adding food, average predicted ApoB was 101.18 mg/dL against 95.37 measured. HOMA-IR averaged 2.96 predicted against 3.42 measured. Small gains in absolute error leave substantial miscalibration.

| Eight-year heart-disease mortality | Brier × 1,000, lower is better | AUC, higher is better |
|---|---:|---:|
| Core | 12.901 | 0.772 |
| Core plus food | 12.966 | 0.746 |
| Core plus clinical | 12.872 | 0.815 |
| Core plus clinical and blood | 12.354 | 0.871 |
| All inputs | 12.439 | 0.864 |

The full model predicted 1.59% mortality against 1.33% observed after weighting. Adding blood to clinical measurements improved the Brier score by 0.518 per thousand with paired SE 0.476. Adding food afterward worsened it by 0.085 with SE 0.116. The direction persisted at all three tested penalties. Most of the gain associated with blood in the full model disappeared when CRP was removed, but this comparison had SE 0.448 for a gain of 0.494. These estimates are uncertain. A small or negative incremental gain cannot establish that an exposure has no biological effect.

We fit weighted linear models for markers and logistic models for death, with mean-one fitting weights, a free intercept and ridge penalty 10 on the slopes. Mortality sensitivities use 1 and 100. Paired standard errors use masked survey strata and units in the test cycle conditional on the fitted models. They omit training uncertainty. The secondary comparisons removing individual variables are exploratory. [Independent tests](../scripts/test_processing_health.py) refit all 32 comparisons from the local data.

## Incident cardiovascular disease

[Mendoza et al., Tables 2 and 3](https://pmc.ncbi.nlm.nih.gov/articles/PMC11403639/) used repeated dietary questionnaires. Comparing the highest with the lowest fifth of UPF calorie share, we transferred the fully adjusted Nurses’ Health Study estimate to NHS II and the Health Professionals Follow-Up Study. Median follow-up was 31.9, 26.0 and 29.7 years respectively.

| Outcome | NHS calibration HR | NHS II | HPFS | MAE vs assuming HR 1 | Transfer MAE |
|---|---:|---:|---:|---:|---:|
| Cardiovascular disease | 1.05 | 1.22 | 1.15 | 0.185 | 0.135 |
| Coronary heart disease | 1.11 | 1.28 | 1.19 | 0.235 | 0.125 |
| Stroke | 1.02 | 1.16 | 1.04 | 0.100 | 0.080 |

The three US cohorts share investigators. For a separate publication, we compared their pooled HRs of 1.11 and 1.16 with the [UK Biobank study, Table 2, model 3](https://academic.oup.com/eurpub/article/32/5/779/6675536) values of 1.15 for CVD and 1.18 for CHD. The UK abstract gives 1.17 and 1.16. We used the model-specific table throughout. Extreme quartiles in the UK and quintiles in the US represent different exposures. Cerebrovascular disease was left out of the external stroke comparison because the outcomes differ.

In the US pooled sensitivity analysis, leaving sweetened beverages and processed meats out of the UPF category shifted the CVD association to HR 1.00 (95% CI 0.96–1.05). This changes the exposure definition. It does not isolate a causal ingredient, establish that other foods are harmless, or settle the [seed oil question](OIL_CONTEXT.md).

## Reproduce

```sh
lake build
lake test
python3 -B scripts/prepare_oil_context.py
python3 -B scripts/prepare_processing_health.py
.lake/build/bin/nutriform diet validate upf-health
.lake/build/bin/nutriform diet validate upf-health csv > docs/upf-health-scores.csv
.lake/build/bin/nutriform diet validate upf-health rows > docs/upf-health-rows.csv
.lake/build/bin/nutriform diet validate upf-health cohort > docs/upf-health-cohort.csv
.lake/build/bin/nutriform diet upf pathway 14 700 1.5 1.4 harder solid 110 60
python3 -B -m unittest discover -s scripts -p 'test_processing_health.py'
python3 -B scripts/upf_report.py
```

Open `data/build/upf.html`. The pathway command takes days, reference meal kcal, reference and new kcal/g, relative texture, then optional first-course form, kcal and minutes before the meal. Only aggregate outputs are versioned. The explorer includes 23 initial comparisons, 22 from this report and 34 from the adaptation analysis. A study can appear in several comparisons. Within each, study groups have equal total weight and rows within a group have equal weight. The suites are retrospective, with published data used to design the tests. They do not form a preregistered or blinded validation.
