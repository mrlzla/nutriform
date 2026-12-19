# What improved on excluded studies?

See [personal meal comparisons](MEAL_OPTIONS.md) for recipe inputs, timing, physical activity, sleep, processing and the paired ranking test.

See [personal longitudinal forecasts](PERSONAL.md) for multi-parameter updates, replay examples and comparisons against the earlier models.

**Earlier glucose responses helped forecast the next meal.** The same approach did not yield consistent evidence for every food or lifestyle variable. In long-term follow-up, baseline BMI helped rank the risk of a subsequent reported diabetes diagnosis. Re-estimating the starting risk improved cardiovascular mortality forecasts as the population changed.

[Meal forecasts](meal-history.csv) · [Local comparison](meal-offsets.csv) · [Matched CGM](SENSOR_PANEL.md) · [Eating behavior](EATING_BEHAVIOR.md) · [Diabetes](INCIDENT_DIABETES.md) · [Mortality scores](long-risk.csv)

## What the public data support

| Question | Data used | Validation unit |
|---|---|---|
| Can an earlier glucose response improve a later forecast? | 8,092 eligible logged meals from 148 people in four CGM releases | One entire study excluded from population fitting and tuning. Earlier completed responses in that study become available for updating. |
| Do movement, sleep, meals and insulin add information? | 1,445 matched meal and comparison windows from 143 people in the same releases | Whole studies for individual inputs. All four inputs overlap only in one study, so that comparison holds out participants. |
| Does measured eating behavior improve intake forecasts? | Two recalls in 12,751 NHANES adults and repeated meals in 28 NIH participants | Rotate survey cycles, then compare the two inpatient trials. Separate laboratory studies address access, variety and reinforcement. |
| Can baseline characteristics predict later reported diabetes? | 12,525 eligible NHEFS and NLSY79 participants, 7,653 in the common age band | Apply the fitted model to the opposite cohort in both directions. |
| Do clinical measurements and dietary recalls improve mortality forecasts? | 24,427 NHANES III and 2003–10 participants | Older survey to later survey cohorts at 8, 10 and 14 years. A separate intermediate cohort tests updating. |

These sample counts overlap. They cannot be added to count unique participants. The studies do not link every participant's long-term diet, sleep, CGM, insulin, body composition and disease outcomes. The analysis tests separate links and does not infer a future cardiovascular event from a glucose excursion. These are retrospective tests on public data. Endpoints, features and sensitivity checks were selected with knowledge of the publications.

## 1. Learning from a person's earlier meals

### Outcome and timing

For each logged meal with positive recorded carbohydrates, predict the mean glucose during the next two hours minus mean glucose during the previous 30 minutes, in mg/dL. A second pre-meal half hour supplies the recent trend. The estimand is a signed mean change. Peak glucose, total AUC and a causal effect of eating would require different tests.

The [preparation script](../scripts/prepare_meal_history.py) uses the sensor readers and definitions in the [CGM guide](SENSOR_PANEL.md). Each eligible meal follows a gap of at least two hours from the previous logged meal, so the preceding target window has already closed. The code does not look ahead for later food to decide whether to make a forecast. Later intake can therefore influence the observed response. The evaluation requires observed CGM coverage for scoring. Empty or incomplete windows are omitted. Each separate recording starts a fresh history. Repeated recordings still count as one person for weighting.

The [Lean model](../NutriForm/Validation/MealHistory.lean) fits a ridge regression to three studies. Its inputs are an intercept, pre-meal glucose centered on 120 and divided by 40, trend divided by 25 and `log(1 + grams of carbohydrate / 30)`. The intercept is free and the slope penalty is 10 with mean-one weights. Studies have equal total weight and each person has equal weight within a study.

For each eligible meal, the personal model adds the sum of that person's previous observed-minus-predicted errors divided by `n + k`, where n counts previous meals in this recording. It scores the prediction **before** incorporating that meal's observed response. A larger k slows the update. Within the three source studies, another study is held out in turn to select k from 0, 1, 3, 7, 15, 50 and a frozen rule. Selection minimizes mean study-level participant-weighted absolute error on meals with history. The primary excluded study contributes no observations to that choice.

### Results

| Excluded study | People | Meals after the first | Frozen MAE | Personal MAE | Person's previous mean MAE | Improved people |
|---|---:|---:|---:|---:|---:|---:|
| [AZT1D](https://data.mendeley.com/datasets/gk9m674wcx/1) | 23 | 2,573 | 28.73 | 27.46 | 30.83 | 13 |
| [BUT-CGM](https://physionet.org/content/but-cgm/1.0.0/) | 58 | 1,897 | 20.47 | 12.26 | 12.64 | 56 |
| [CGMacros](https://physionet.org/content/cgmacros/1.0.0/) | 45 | 1,315 | 23.42 | 20.70 | 23.52 | 27 |
| [HUPA-UCM](https://data.mendeley.com/datasets/3hbcscwz44/1) | 22 | 2,154 | 31.96 | 30.81 | 34.20 | 11 |

All errors are in mg/dL. First meals have no personal correction and are shown separately in the [ledger](meal-history.csv). There were 153 recording starts and 7,939 subsequent meals. Equal study weights give **26.14 → 22.81 mg/dL** for the frozen and updated forecasts. The gains were uneven, especially in the pump cohorts. The repeated-measure SE is the SD of per-person gains divided by the square root of the number of people. It conditions on the fitted source model.

Some released food values are extreme. Repeating the entire selection and fitting procedure for records with 1–200 g of carbohydrate produced gains of 1.38, 8.94, 3.02 and 0.28 mg/dL in the same order. The restriction changes who qualifies and which meals enter each history. In HUPA-UCM this was a very small gain relative to its paired SE of 1.02.

**How much of the gain is personal?** In a separate [local calibration check](meal-offsets.csv), the comparator uses the mean source-model error in the first three eligible meals of each recording from *other* people in the receiving study. It never uses the target person's data. Both approaches are scored from meal four onward. This is a retrospective local reference. Other participants' measurements need not have been available in real calendar time. The personal rule lowered MAE by 2.34 mg/dL in AZT1D, 4.13 in CGMacros and 2.04 in HUPA-UCM. In BUT-CGM the shared offset was 0.32 mg/dL better. Much of the largest apparent benefit over the frozen model is reproducible with a population adjustment.

## 2. Meal context and eating behavior

The [matched-window model](SENSOR_PANEL.md) subtracts each participant's glucose change during a similar window on a different day. Its errors cannot be compared directly to the meal-history table. Movement and sleep were recorded differently by study and were not consistently strong predictors. The insulin comparison uses delivered bolus information in two type 1 diabetes cohorts. It worsened error substantially in one direction. Only 20 HUPA-UCM participants with 277 matched pairs supplied all four channels together. The combined model worsened one participant fold and improved the other two. The analysis does not estimate insulin requirements.

In the [eating tests](EATING_BEHAVIOR.md), time of intake, consumed variety and household food access reduced mean absolute error from 602.00 to 600.08 kcal on the later 2009–10 recall cohort. In each of two inpatient trials, carrying forward the person's earlier intake beat models that added pleasantness, familiarity and eating pace. Household food security, experimental proximity, reward scores and variety consumed are distinct observations. None can recover the exact choice set available at every meal.

## 3. Five- and seven-year diabetes outcomes

The [diabetes analysis](INCIDENT_DIABETES.md) uses [NHEFS](https://wwwn.cdc.gov/nchs/nhanes/nhefs/) and the [NLSY79 public surveys](https://www.nlsinfo.org/content/getting-started/accessing-data). A participant had to provide eligible baseline and follow-up information. The outcome is a self-reported clinician diagnosis, and the NLSY79 question includes high blood sugar. The models do not distinguish diabetes type. In the common 40–44 age band, 333 of 7,653 participants reported the outcome within seven calendar years.

| Seven-year test | Age and sex AUC | With BMI AUC | Predicted with BMI | Observed |
|---|---:|---:|---:|---:|
| NHEFS → NLSY79 | 0.495 | 0.748 | 3.24% | 4.58% |
| NLSY79 → NHEFS | 0.520 | 0.791 | 3.97% | 2.76% |

Age has little variation in this restricted group. The reverse comparison included only 27 cases and the paired interval for improvement in the Brier score spanned zero. Discrimination improved more clearly than absolute probability calibration. The two cohorts lack the linked meal-level glucose histories needed to test habitual spikes against these outcomes.

## 4. Heart and cerebrovascular mortality

The [CDC preparation](../scripts/prepare_longrisk.py) joins the [NHANES III 1988–94 files](https://wwwn.cdc.gov/nchs/nhanes/nhanes3/DataFiles.aspx), including the **revised 2A EXAMDR** recalls, to the [2019 public mortality linkage](https://ftp.cdc.gov/pub/Health_Statistics/NCHS/datalinkage/linked_mortality/). The later participants come from [continuous NHANES](https://wwwn.cdc.gov/nchs/nhanes/continuousnhanes/default.aspx), 2003–10. Eligibility requires age 30–79, reliable positive-energy recall, positive survey weight, eligible linkage, known vital status at the horizon and complete covariates. Public cause codes 001 and 005 count as heart or cerebrovascular death, other causes count as competing events. This outcome excludes nonfatal events and other cardiovascular categories. Follow-up starts at examination. Public data can contain perturbed time and cause values. [NCHS codebook](https://www.cdc.gov/nchs/data/datalinkage/public-use-linked-mortality-files-data-dictionary.pdf)

[Lean fitting and scoring](../NutriForm/Validation/LongRisk.lean) use 10,693 NHANES III adults. Three frozen models are fit separately for each horizon with weighted logistic regression and ridge penalty 10. The basic model includes age, age squared, recorded sex and current smoking. Clinical variables add reported diabetes, BMI, systolic pressure, total and HDL cholesterol, and glycated hemoglobin. The diet model adds energy, saturated fat share, fiber and sodium density. The model was trained using one recall. For the two-day comparison, average the nutrient totals first, then calculate densities. Both sides use exactly the same people and two-day weights. [CDC two-day recall documentation](https://wwwn.cdc.gov/Nchs/Data/Nhanes/Public/2005/DataFiles/DR2TOT_D.htm)

| Follow-up | Later survey cycles | Test n | Deaths | Basic AUC | Clinical AUC | Clinical plus diet AUC |
|---|---|---:|---:|---:|---:|---:|
| 8 years | 2003–10 | 13,734 | 334 | 0.827 | 0.844 | 0.840 |
| 10 years | 2003–08 | 9,721 | 325 | 0.835 | 0.853 | 0.848 |
| 14 years | 2003–04 | 2,890 | 182 | 0.838 | 0.864 | 0.868 |

Clinical measurements improved ranking at all three horizons. Adding the first recall worsened Brier score at 8 and 10 years and slightly improved it at 14. Relative to one recall, averaging two improved Brier score × 1,000 by 0.134 and 0.160 at 8 and 10 years. It worsened by 0.042 at 14 years. Compared directly with clinical information alone on the paired samples, gains were 0.084, −0.057 and 0.010. These small differences do not establish whether an ingredient causes disease. [All 14 comparisons](long-risk.csv)

**Starting risk changed between cohorts.** Keep all clinical slopes frozen and fit just the intercept on the 2003–06 participants. On 2007–10, predicted eight-year mortality moved from 2.81% to 1.90% against 1.58% observed. On the 2007–08 ten-year test it moved from 3.72% to 2.34% against 2.32% observed. The Brier scores improved by 0.677 and 1.033 per thousand respectively. An intercept update cannot change ranking. Follow-up windows overlap in calendar time, so these are retrospective tests on disjoint participants. In real-time use the earlier cohort's outcomes would have to mature first.

The analysis uses NHANES III examination weights and the later one- or two-day dietary weights. Paired loss SEs use masked strata and PSUs within each test cycle and omit uncertainty in fitting. Blood pressure protocols differ, with the older overall average and the later mean of valid examination readings. Assay methods, diet instruments, treatments, diagnosis and survival also vary. The mortality sample and the separate food behavior sample overlap in survey years.

## Reproduce

All model calibration and scoring run in Lean. Build the aggregate explorer without downloading participant data using `python3 -B scripts/prospective_report.py`, then open `data/build/prospective.html`. To repeat the fits, follow the [NLSY79 public extract procedure](INCIDENT_DIABETES.md#reproduction) first and allow several GB for local study caches. These commands read public releases and write derived data under the ignored `data/build/` directory.

```sh
lake build
lake test
python3 -B scripts/prepare_longrisk.py
python3 -B scripts/prepare_incident_diabetes.py
python3 -B scripts/prepare_feeding_panel.py
python3 -B scripts/prepare_eating_behavior.py
python3 -B scripts/prepare_sensor_panel.py
python3 -B scripts/prepare_meal_history.py
.lake/build/bin/nutriform diet validate long-risk
.lake/build/bin/nutriform incident-diabetes
.lake/build/bin/nutriform eating-behavior
.lake/build/bin/nutriform sensor-panel
.lake/build/bin/nutriform meal-history
.lake/build/bin/nutriform meal-history offsets
python3 -B -m unittest discover -s scripts -p 'test_prospective.py'
```

[Independent checks](../scripts/test_prospective.py) reproduce the nested model selection and participant-weighted gains, the two primary diabetes transfers, and all 14 mortality comparisons. Archive-specific tests run when the corresponding local inputs exist. These models are research tools and are unsuitable for clinical decisions or insulin dosing.
