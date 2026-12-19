# Can the new mechanisms predict other feeding studies?

For glucose × fructose, fiber × carbohydrate and hesperidin × sugar, see the [separate interaction experiments](INTERACTIONS.md). They use different training arms and outcome models from the simulation here.

The [composition guide](COMPOSITION.md) covers measured ingredient amounts, vitamin forms, retention factors, fiber and polyphenol sensitivity tests, and matched-sugar comparisons.

**The fitted extension improved the average error for liver fat in the five selected overfeeding arms, but that gain depended heavily on one fructose result. It did not improve insulin-sensitivity prediction for orange juice in a meaningful way.** The previous defaults remain available. Use `ir course` to opt into the combined model.

The comparison is retrospective, based on published group summaries. The studies were known during development. Excluded means the specified outcome did not enter the fit in question. No claim of prospective validation, patient-level accuracy or a clinical ranking of drinks follows.

## Reproduce the results

```sh
lake build
lake test
bin=.lake/build/bin/nutriform
$bin ir validate sugars
$bin ir fructose
$bin ir matrix
$bin ir adapt
$bin ir process whole 25
$bin ir process hpp 25
$bin ir course oj 50 replace 7 walk 30 70 6 3
$bin ir course hfcs55 50 add 7 cycle 30 70 8.5 3
python3 scripts/transfer_report.py
```

Open `data/build/sugar-transfer.html` to switch between model versions. `data/build/sugar-transfer.csv` contains the 42 arm-level comparisons from `ir validate sugars csv` rounded to four decimals. The Python script packages Lean results for display. It never fits a parameter.

## What was excluded?

| Question | Fitting inputs | Excluded observations | Principal limitation |
|---|---|---|---|
| First-pass capture and glucose appearance | Francey and the mixed fructose-plus-glucose arm of Theytaz | Other Theytaz arm and two doses in Delarue | Different windows, mixtures and subjects. The two Theytaz arms share participants. |
| Acute processing effect on glucose peaks | Apple MRI timing and Guzman Study 1 | Guzman Study 2 and a separate high-pressure juice study | Apple timing is a proxy. The high-pressure study tests juice against a sugar blend, not pressure against heat. |
| Exercise, sleep, recovery and surplus | Newsom, Oshida, DiPietro, Donga, Brøns and Tam | Kirwan, Buxton, Ness, Rao and Smith | Eight outcomes in five studies include different measures of sensitivity. |
| Liver fat in the combined model | One additional retention coefficient from Sobrecases, on top of the above mechanisms | Johnston fructose and glucose, plus three Davis HFCS doses | Two studies. The doses within one study share design and measurement errors. |
| Change in Matsuda insulin sensitivity | Separate affine readout per model using four Davis dose groups | Price orange juice and sucrose pilot | Two small, matched groups with a nonsignificant difference. No direct juice vs HFCS clinical test. |

**Davis has two distinct roles.** Its liver MRI changes are excluded from the liver fit. Its Matsuda values train the separate sensitivity readout. The plotted HFCS results are liver-fat forecasts only. The pilot outcomes do not set any fitted coefficient. Its reported serving composition is a predictor. The code separates [calibration and forecasts](../NutriForm/Validation/SugarTraining.lean) from [scoring](../NutriForm/Validation/SugarHoldout.lean). Earlier work on the same literature makes these tests exploratory.

## 1. Liver fat

### Frozen comparison

[Sobrecases et al.](https://pubmed.ncbi.nlm.nih.gov/20483648/) reported a **16% relative increase** in intrahepatic lipid after seven days of fructose overfeeding at 35% excess energy. The modeled reference diet supplies 2,000 kcal/day, so this maps to 175 g/day of additional fructose split over four servings. That dose is a normalization, not an extracted individual intake.

Only one extra parameter is fitted. The model routes a fraction of previously unassigned captured fructose carbon to an effective liver-lipid pool. The smallest absolute error among 21 choices, zero through 0.20 in 0.01 increments, occurs at **0.07**, yielding +16.17%. The fit applies to 31% of ingested fructose carbon left unassigned after the other branches. Combined with the assumed 0.5% lipid branch, this gives 2.67% of absorbed fructose equivalents before any glycogen overflow. This effective term absorbs possible errors in turnover, energy balance and measurement. It is not a measured biochemical conversion rate. [Grid selection proof](../NutriForm/Validation/SugarProofs.lean)

Each row below holds the test inputs fixed across mechanisms apart from the stated scheduling change. The fitted column is the only one with that additional retention term. The first-pass, processing and adaptation estimates were obtained separately. No stage is selected by minimizing test error.

| Test arm | Observed | Legacy | Matched timing | + tracer | + matrix | + adaptation | + fitted retention |
|---|---:|---:|---:|---:|---:|---:|---:|
| Fructose | 1.700 | 0.260 | 0.260 | 0.718 | 0.718 | 0.550 | 1.728 |
| Glucose | 2.050 | 0.285 | 0.285 | 0.285 | 0.285 | 0.116 | 0.116 |
| HFCS 10% | 0.100 | 0.001 | 0.001 | 0.012 | 0.012 | 0.003 | 0.028 |
| HFCS 17.5% | 0.200 | 0.002 | 0.003 | 0.024 | 0.024 | 0.007 | 0.060 |
| HFCS 25% | 0.500 | 0.006 | 0.011 | 0.061 | 0.061 | 0.021 | 0.151 |
| **Mean absolute error** | | **0.799** | **0.798** | **0.690** | **0.690** | **0.771** | **0.505** |

All table entries are **absolute liver-fat percentage points**. The baseline uses the original four equal blocks and glucose-equivalent treatment of all carbohydrate. Matched timing retains that chemistry but uses three servings for Davis. The subsequent columns add one mechanism at a time. These differences are conditional on that order. They do not measure each pathway's independent causal contribution.

- [Johnston et al., Tables 1–3 and Dietary Intake](https://www.gastrojournal.org/article/S0016508513010408/pdf) supplied fructose and glucose in four divided daily doses over 14 days. The calculations use reported mean supplement amounts of 217.6 and 215.5 g/day and entry liver-fat percentages of 7.20 and 7.98. A second baseline occurred after washout. Using entry values to scale the second period is an approximation. The original paper reported no significant difference in the two hypercaloric changes (p = 0.73). The new model predicts a large separation and even reverses their observed point ordering.
- [Davis HFCS study, Tables 1 and 2](https://pmc.ncbi.nlm.nih.gov/articles/PMC9030734/) supplied beverages three times a day. The calculation uses 10%, 17.5% and 25% of 2,323, 2,326 and 2,390 kcal/day. Baselines are 1.2%, 1.4% and 2.3%. Changes are differences of rounded group means. We approximate the 15-day interval by 12 days of addition plus three days of carbohydrate replacement. Imaging and meal timing were more complex. Intake during outpatient days was unrestricted, so actual compensation is unknown.

The observation rule scales model liver-lipid change by the reported starting fat percentage. It assumes proportionality and fixed liver size across MRI and spectroscopy protocols. The standardized background remains 2,000 kcal/day. These choices do not reconstruct energy needs or individual physiology.

### Where prediction fails

- HFCS mean absolute error falls from 0.264 to 0.187 points. All three doses are still underpredicted. At the highest dose the model captures about 30% of the reported mean rise.
- The fructose overfeeding error falls from 1.440 to 0.028 points. The glucose error worsens from 1.765 to 1.934. Dropping the single fructose arm leaves a mean error of about 0.624 versus 0.639 for the original over the other four arms. The fructose arm accounts for about 96% of the total reduction in absolute error. The overall gain is fragile.
- **Calorie-matched check.** In Johnston's earlier isocaloric period the reported fructose and glucose changes were +0.29 and −0.05 points. The previous model predicts zero for both. The new predictions are +1.49 and 0.00. The new fructose prediction overshoots substantially. These are additional phases of the same participants.
- **Energy compensation.** Switching half the assumed surplus days to replacement days gives +1.35 for fructose and −0.17 for glucose, with HFCS changes of +0.03, +0.06 and +0.15. The switch is a scenario, not an estimate of actual adherence.
- **Between-cohort check.** [Lê et al.](https://pubmed.ncbi.nlm.nih.gov/19403641/) reported +76% and +79% relative liver lipid changes at a nominally similar one-week 35% surplus. The two groups differed in family history. The standardized input yields the same +16.17% as the Sobrecases fit, compared with +3.40% in the original model. It misses both groups by a wide margin. Do not mix these relative percentages into the absolute-point score.

## 2. Orange juice and insulin sensitivity

The liver-fit coefficients are frozen. For the Matsuda comparison, each model simulates 12 days of supplementation and two of substitution, at the same fractions of 2,000 kcal/day. We fit a straight line from the modeled final clamp infusion requirement to the change in Matsuda index in the four [Davis HFCS dose groups](https://pmc.ncbi.nlm.nih.gov/articles/PMC9030734/). This is an empirical mapping between distinct quantities. The aspartame group is represented by zero added sugar. For the pilot we use 25% of energy as available carbohydrate in either light-pulp juice or sucrose. The beverage amounts and timing are proxies. Higher Matsuda indicates greater estimated insulin sensitivity.

| Change in Matsuda index | Orange juice | Sucrose | Juice minus sucrose | Two-arm MAE |
|---|---:|---:|---:|---:|
| [Price pilot, observed](https://pmc.ncbi.nlm.nih.gov/articles/PMC7996959/) | −0.4000 | −1.0000 | +0.6000 | — |
| Legacy | −0.4116 | −0.4116 | 0.0000 | 0.3000 |
| Matched schedule | −0.4117 | −0.4117 | 0.0000 | 0.3000 |
| Fructose pathways | −0.4099 | −0.4107 | +0.0008 | 0.2996 |
| With processing | −0.4098 | −0.4106 | +0.0008 | 0.2996 |
| With adaptation | −0.4083 | −0.4086 | +0.0004 | 0.2998 |
| Full fit | −0.4068 | −0.4079 | +0.0010 | 0.2995 |

The change from 0.3000 to 0.2995 is negligible. The earlier [glucose-only statistical model](VALIDATION.md) scored 0.2709. Neither approach captured the point contrast. The pilot's between-group p-value was 0.53, so treating the displayed difference as a stable biological target would be unwarranted. Twenty participants completed the pilot and two missed oral testing. The comparator was sucrose. No inference that orange juice improves insulin sensitivity relative to HFCS follows.

## 3. What processing contributes

[Matrix profiles and data](MATRIX.md) distinguish whole, blended, strained, pulp-containing, pulp-free, pasteurized, reconstituted, high-pressure-treated and pomace-enriched products. Unknown processing history stays unknown. The pilot's commercial light-pulp juice has no documented heat or concentrate history in the study. A matched carbohydrate experiment holds assumed sugar composition fixed across the orange profiles. In practice the composition can also change.

- On the separate **Guzman Study 2** participants, the model's peak-glucose contrast error for whole fruit and pomace-enriched juice was 1.00 versus 9.50 mg/dL for a common liquid curve. This was a transfer across sites within one publication, with serum peaks used for fitting and plasma peaks for testing. [Guzman et al.](https://doi.org/10.1093/jn/nxab017)
- For directly squeezed, high-pressure-treated juice versus the 0% juice sugar blend, the shared liquid curve predicts no difference. It missed the observed −7.8 mg/dL contrast. Beverage composition and processing differed together. [García-Conesa et al., Tables 2 and 4](https://pubs.rsc.org/en/content/articlehtml/2026/fo/d5fo04536c)
- **Post hoc stress test.** After seeing that miss, we tested two one-point marker calibrations using [Kerimi et al., diluted fortified juice](https://doi.org/10.1017/S0007114519000084). A −0.5 mmol/L peak contrast at nominal 0.5 mmol/L hesperidin in 200 mL sets a proportional slope through zero. We used [610.6 mg/mmol](https://pubchem.ncbi.nlm.nih.gov/compound/hesperidin) and multiplied the glucose difference by 18.0156 to express mg/dL. The 50% and 100% drinks in the 2026 study contained 67.01 and 122.4 mg per 300 mL. Their observed contrasts were −2.3 and −7.8 mg/dL. Concentration scaling predicts −6.59 and −12.04, with MAE 4.26 versus 5.05 for a common curve. Scaling by total milligrams gives MAE 8.92. Both extrapolations confound other juice constituents, sugar concentration and protocol differences. These exploratory scores do not select a default hesperidin coefficient or independently validate a pressure effect. [Code](../NutriForm/Validation/Flavanone.lean)

Human comparisons of [fresh and processed juices](https://doi.org/10.1016/j.jff.2018.11.013) and [extraction versus pasteurization](https://pubmed.ncbi.nlm.nih.gov/23408388/) motivate retaining product metadata. A difference between two products cannot automatically be attributed to their heating step. No universal processing penalty is assumed.

## 4. Fructose and adaptation submodels

- [Fructose routing](FRUCTOSE.md) uses human tracer measurements for splanchnic capture and mixed-meal appearance as glucose. Against the two external Delarue observations alone the 19% prediction gives a mean error of 33.35 percentage points, compared with 47.65 for the simplistic 100% baseline. The additional 26.5% observation in the command shares participants with the calibration arm. Glycogen, lactate and lipid allocations remain scenario assumptions. First-pass capture combines intestine and liver. [Theytaz](https://pubmed.ncbi.nlm.nih.gov/25029210/), [Delarue](https://pubmed.ncbi.nlm.nih.gov/8477880/)
- [Daily adaptation](ADAPTATION.md) retains exercise response, training, sleep debt and surplus. Across eight endpoint ratios in five excluded studies the descriptive MAE fell from 0.296 to 0.234. Three endpoints worsened, including a sleep-restriction hepatic result whose direction both models missed. These ratios pool distinct proxies and repeated observations. They are separate from liver-fat and Matsuda errors. No trial here validates the combined interaction of exercise, sleep and sugar exposure.

## 5. Use the combined model

```sh
bin=.lake/build/bin/nutriform
$bin ir --help
$bin ir process strained 25
$bin ir process pomace 25
$bin ir process hpp 25 38 0.05 0.10
$bin ir course whole 50 replace 7 walk 30 70 6 3
$bin ir course oj 50 replace 7 walk 30 70 6 3
$bin ir course hfcs55 50 replace 7 walk 30 70 6 3
```

`process` takes grams of available carbohydrate per serving. Optional arguments are a gastric half-time in minutes, a hypothetical reduction in uptake fraction per gram of recorded fiber and a reduction per 100 mg of hesperidin. These overrides apply to the acute profile only. The CLI rejects nonzero coefficients when a corresponding serving quantity is missing. Changing the carbohydrate dose does not scale the recorded 5 g pomace intervention.

`course` takes a product ID, daily grams of available carbohydrate, `add` or `replace`, feeding days and optionally the activity, minutes, body mass in kg, hours in bed and recovery days. Replacement displaces equal background carbohydrate. Addition supplies four extra kcal per gram. Initial body stores and the reference diet are standardized. Recovery returns to reference food, rest and 8.5 hours in bed. The command displays end-of-day values, including the exact energy residual.

[Integration.lean](../NutriForm/Insulin/Integration.lean) connects the components. Each serving is placed two hours before a six-hour boundary. The four apparent uptake bins are summed for that step, with the remaining carbohydrate entering the next step. This coarse timing discards within-window peak detail. The acute peak test uses the first 30 minutes separately. Fructose-derived glucose enters the ordinary carbohydrate budget. Lactate supplies oxidation in the next interval up to demand. Other delayed carbon enters as glucose equivalent next interval. Hepatic glycogen above capacity is converted into modeled lipid. The exercise session occurs in block three, and activity expenditure enters once. Prior sleep opportunity affects the opening state. New surplus and exercise effects carry forward.

[IntegrationProofs.lean](../NutriForm/Insulin/IntegrationProofs.lean) proves that the total includes the two gut compartments, lactate and delayed carbon. For a successful plan, the final total equals the initial total plus cumulative added energy minus incremental activity expenditure. The tests also compare the legacy path with the previous executable engine. The formal guarantee concerns the bookkeeping and assumptions. It does not certify the physiology.
