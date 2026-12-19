# Meal timing, combinations, compensation and individual responses

The [feedback analysis](REGULATION.md) adds preloads, carryover between eating occasions and meal-phase sensitivity. It also compares peak glucose with integrated exposure in individual challenges.

**Food order helped predict the acute response to a bread-and-orange-juice meal.** Adding protein and fat improved some food-combination predictions. The two-week model still missed the observed orange juice timing gap. The individualized regression made more errors than the cohort mean. These are exploratory tests, and the previous commands retain their default settings.

| Test | Baseline MAE | New MAE | Comparison |
|---|---:|---:|---|
| Bread + OJ, glucose peak above fasting | 28.55 | 3.16 mg/dL | Two sequences vs a carbohydrate-first reference in one crossover |
| Bread + OJ with cheese or butter, change in peak | 4.83 | 3.90 mg/dL | Four recipe contrasts in one different crossover |
| Davis buffet, change in energy intake | 365.88 | 259.09 kcal/day | Four sugar arms, reconstructed from reported macros |
| OJ and orange drink, preload plus lunch | 59.05 | 60.15 kcal | Two contrasts against water |
| Price, change in Matsuda index | 0.2993 | 0.2991 | Timing plus compensation vs previous six-hour simulation |
| Hohenheim, change in Matsuda index | 0.4414 | 0.4401 | Three periods, same participants |
| Davis HFCS, liver fat | 0.1417 | 0.1405 percentage points | Three doses in the same study |
| 75 g glucose response, second cohort | 57.92 | 61.80 mmol·min/L | Twelve excluded people, same study |

MAE is mean absolute error. Each row has its own outcome and comparison set. The data are published aggregate measurements except for the individual glucose challenges. The studies were selected retrospectively. Test outcomes were excluded from numerical calibration for their respective endpoints. Control arms in the order and pairing studies define the contrast being predicted. Rows from the same crossover or study cannot be counted as independent replications.

## Within-meal order

The [calibration study](https://pmc.ncbi.nlm.nih.gov/articles/PMC7398578/) tested 15 people with prediabetes. Compare bread first with chicken and vegetables first. Each course took 10 minutes with a 10-minute rest in between. The peak glucose increment fell from 2.88 to 1.56 mmol/L. Three-hour incremental glucose area fell from 187.8 to 114.9 mmol·min/L and insulin area from 96,382.1 to 74,428.5 pmol·min/L. Use a separate last-to-first ratio for each endpoint.

The [excluded crossover](https://drc.bmj.com/content/5/1/e000440) tested 16 people with type 2 diabetes. The carbohydrate course contained both ciabatta and orange juice. Multiply the study's carbohydrate-first response by the fitted ratio to predict carbohydrate last. The sandwich condition uses the midpoint of the two ratios, 1 and the fitted last-to-first ratio. A common baseline predicts the carbohydrate-first value for both other sequences.

| Outcome | First, supplied | Last, observed / predicted | Together, observed / predicted |
|---|---:|---:|---:|
| Incremental glucose peak, mg/dL | 75.0 | 34.7 / 40.63 | 58.2 / 57.81 |
| Three-hour glucose area, mg·min/dL | 6703.5 | 3124.7 / 4101.34 | 5587.1 / 5402.42 |
| Three-hour insulin area, µU·min/mL | 9769.7 | 7354.1 / 7544.39 | 8861.2 / 8657.04 |

This test predicts a response conditional on a measured reference. It does not isolate a juice-specific effect or estimate the change in long-term insulin sensitivity. The midpoint is an assumption. The meal's start anchors the measurement window, so the carbohydrate course itself also occurs later.

## Food combinations

[The training data](https://pmc.ncbi.nlm.nih.gov/articles/PMC5366046/) are Table 2 serum glucose curves sampled at 0, 15, 30, 45, 60, 90 and 120 minutes. Each series has a separate bread control with 50 g available carbohydrate. Additional starch from rice cereal, protein from tuna and fat from butter each have three dose levels. Lean fits a through-zero slope to each series of changes versus the matching control. The model adds the three fitted contributions. Its comparator uses only the carbohydrate term.

Apply the slopes to [Giuntini et al., Tables 1 and 3](https://doi.org/10.1017/S0007114525000418). Trial 2 enrolled ten healthy adults who consumed 200 mL of either Moro or Pera juice and bread with 25 g available carbohydrate. Compare each recipe with that same juice and bread without the addition. Butter adds 10 g fat. Light cheese adds 0.3 g carbohydrate, 10 g protein and 8.3 g fat.

| Addition | Observed peak change | Predicted peak change | Observed area change | Predicted area change |
|---|---:|---:|---:|---:|
| Moro + butter | −7 | −1.69 | −787.5 | +13.13 |
| Moro + cheese | 0 | −2.21 | −562.5 | −151.76 |
| Pera + butter | −3 | −1.69 | −450.0 | +13.13 |
| Pera + cheese | −9 | −2.21 | −757.5 | −151.76 |

Peak is the maximum of the published group-mean curve minus its own fasting value, in mg/dL. It differs from the mean of individual peaks. The signed 120-minute trapezoidal area in mg·min/dL includes negative increments. We computed it from the group curves to use the same definition in both reports. Giuntini's own iAUC excludes below-baseline areas. Our area MAE fell from 646.58 to 570.06, with the wrong direction for both butter additions. The additive model cannot distinguish the two juices at identical added nutrient doses. Capillary and serum measurements, food sources and background carbohydrate loads differ.

## Energy compensation

The fit uses [Kuzma study A, Table 2](https://pmc.ncbi.nlm.nih.gov/articles/PMC4658464/), a nine-person eight-day crossover. Its aspartame drink provided 85 kcal/day. Relative to that phase, the fructose drink added 430 kcal/day and solid intake fell by 40. Glucose added 424 and solid intake fell by 100. The least-squares displacement fraction through zero is `14900/91169`, about **16.34%**. The baseline uses zero displacement. Both phases share the same control and the solid-intake differences were imprecise. Treat the fitted fraction as a scenario estimate.

For the [Davis buffet comparison, Table 3](https://doi.org/10.3390/nu12123893), Lean reconstructs net energy from the separate changes in food carbohydrate and protein at 4 kcal/g, fat at 9 kcal/g, and three mandatory sugar servings at 4 kcal/g. This avoids ambiguity about the beverage in the meal-level energy rows. These estimates differ from the study's participant-level percentage compensation and should be read as approximations. The HFCS arm supplied 649.2 kcal from the drink. The model predicted a 543.1 kcal increase versus the reconstructed 254.3 kcal. The fitted fraction accounts for too little displacement.

The [Robayo crossover, Table 2](https://pmc.ncbi.nlm.nih.gov/articles/PMC10819987/) used 36 adults and a pizza lunch one hour after the preload. Against water, preload plus lunch changed by +16.9 kcal after juice and +148.5 after the orange drink. The model predicted +88.34 and +99.64. This is a different time scale from the calibration study. The short-term result cannot establish daily compensation or an HFCS effect. The orange drink is not classified as HFCS.

## Daily timing and two-week transfer

Each simulated day has four six-hour blocks. Three equal drink servings are assigned to the first three. Offset zero means ingestion at the opening meal. A 120-minute delay leaves eight half-hour bins before the next block instead of twelve. The [scheduler](../NutriForm/Insulin/MealSchedule.lean) uses existing gastric and intestinal kinetics over that interval and carries the residual into the next block. This clock represents the time available for absorption. It contains no circadian signal or calibrated interaction between the preceding meal and the drink. The short-term order and pairing regressions above stay on their measured endpoints.

The fitted fraction displaces background carbohydrate in the simplified daily energy ledger. Unavailable fructose is accounted for separately. The [proofs](../NutriForm/Validation/MealProofs.lean) establish that, for every successful day, end energy plus displaced energy, unavailable energy and activity cost equals starting energy plus ingested drink energy. Controlled replacement days already displace the full dose and reject an additional compensation term. Prior inputs default to zero compensation.

The [test harness](../NutriForm/Validation/MealTransfer.lean) fixes the previous [Sobrecases retention calibration](MECHANISMS.md), then refits an affine Matsuda readout to four Davis dose groups per scenario. The previous timing convention allows two hours of delivery for every serving. The clock scenario gives six hours with meals and four hours for the between-meal protocol. The 120-minute delay models the minimum requested interval. Follow the [Price pilot](https://pmc.ncbi.nlm.nih.gov/articles/PMC7996959/) with 12 modeled free-intake and two controlled days. Model the [Hohenheim timing](https://pmc.ncbi.nlm.nih.gov/articles/PMC5916905/) and [cola comparison](https://doi.org/10.1016/j.clnu.2018.02.028) as one crossover with three unique 14-day periods. Use the same [HFCS liver protocols](TRANSFER.md) as before. Davis supplies Matsuda training outcomes while its liver outcomes remain excluded.

| Scenario | Price MAE | Hohenheim MAE | Davis liver MAE, pp | Hohenheim OJ with minus between |
|---|---:|---:|---:|---:|
| Previous | 0.2993 | 0.4414 | 0.1417 | 0 |
| Clock only | 0.2993 | 0.4414 | 0.1422 | −0.0001 |
| Fitted compensation only | 0.2991 | 0.4400 | 0.1400 | 0 |
| Both | 0.2991 | 0.4401 | 0.1405 | −0.0001 |
| Half of drink calories displaced | 0.2982 | 0.4373 | 0.1360 | −0.0001 |
| Fitted with meals, zero between | 0.2991 | 0.3637 | 0.1405 | +0.1146 |

The final two rows test assumptions. No timing-specific compensation fraction was identified. The reported difference of +0.96 in the Matsuda index was statistically nonsignificant. Timing alone barely changed the signal because most of the drink had already entered by either boundary. The clock fails to explain the point difference. The between-meal zero-displacement scenario was examined retrospectively and stays out of the primary fit.

## Individual response

The [participant data](https://doi.org/10.6084/m9.figshare.2743669.v2) come from [Meyer-Gerspach et al.](https://doi.org/10.1371/journal.pone.0150803). Use each person's signed first-hour glucose area after a 25 g intragastric challenge to predict the corresponding area after 75 g. Fit a straight line in 12 lean participants. The fitted intercept is 117.22 mmol·min/L and slope −0.2904. A negative slope in this small sample is unreliable as a biological parameter.

Leaving one training participant out per fit increased MAE from 46.24 for the other participants' mean to 51.74. With coefficients frozen, prediction error in the 12 excluded participants in the obesity cohort rose from 57.92 to 61.80. The fitted model was closer for four people. This tests transfer between cohorts of the same experiment. It does not establish that one glucose measurement can personalize a beverage forecast.

## Reproduce

```sh
lake build
lake test
bin=.lake/build/bin/nutriform
$bin ir validate meals
$bin ir validate meals timing
$bin ir validate meals order
$bin ir validate meals pairing
$bin ir validate meals energy
$bin ir validate meals individual
mkdir -p data/build
$bin ir validate meals csv > data/build/meals.csv
$bin ir meals oj 100 14 0
$bin ir meals oj 100 14 120
$bin ir meals hfcs55 125 14 0 0.5
$bin ir meals combine 0.3 10 8.3
$bin ir meals response 80
python3 -B -m unittest discover -s scripts
```

`ir meals` takes a product, daily available carbohydrate grams, days, minutes after the meal in 30-minute steps from 0 to 330, and an optional signed displacement fraction. A negative fraction adds background carbohydrate. `combine` takes added carbohydrate, protein and fat grams for a bread-reference comparison. `response` takes a measured 25 g signed area in mmol·min/L for research comparison only. The CSV contains 92 predictions, including repeated sensitivity scenarios, shared references and within-study checks. It is not a sample of 92 independent observations.
