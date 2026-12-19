# Glucose peaks, exposure and appetite

The [longitudinal analysis](LONGITUDINAL.md) compares predictions of later outcomes with and without peak rise while accounting for baseline glucose AUC.

**A glucose rise after eating can be normal. No single meal metric answers every health question.** In one study of healthy participants without diabetes, mean premeal glucose was 93 mg/dL and the average post-meal peak was 130 mg/dL. Those are descriptive observations. They do not define a safe maximum. [Healthy CGM study](https://pmc.ncbi.nlm.nih.gov/articles/PMC8120054/).

For long-term diabetes management, evidence supports assessing cumulative glycemia with A1C and monitoring time above, in and below range. A two-hour meal curve alone cannot give those long-term measures. In a DCCT analysis in type 1 diabetes, within-day variability measured with quarterly glucose profiles did not predict the studied microvascular outcomes after adjustment for mean glucose. That analysis could miss brief peaks. In the San Antonio Heart Study, one-hour glucose during a standardized oral tolerance test helped identify future diabetes risk. A prognostic marker can be useful even when its independent causal effect remains unknown. [ADA Standards of Care, section 6](https://doi.org/10.2337/dc26-S006), [DCCT analysis](https://pubmed.ncbi.nlm.nih.gov/28404658/), [San Antonio cohort](https://pubmed.ncbi.nlm.nih.gov/18487478/).

For appetite, the PREDICT study found that the glucose dip two to three hours after a meal predicted hunger and subsequent food intake better than either the initial peak or two-hour incremental area. That was an association. We do not infer later dips from curves ending at 120 minutes. [Wyatt et al.](https://www.nature.com/articles/s42255-021-00383-x).

## Reading a curve

The [Lean calculator](../NutriForm/Insulin/Exposure.lean) connects consecutive observations by straight lines and rejects unordered samples, negative concentrations and missing time zero. It reports the first sampled maximum, rise from baseline, final change, minutes strictly above a user-selected level, and three areas.

| Quantity | Calculation | Limitation |
|---|---|---|
| Total AUC | Integral of glucose over the window | Starting levels and window length affect comparisons |
| Signed incremental AUC | Total minus the starting concentration times elapsed minutes | Dips can cancel excursions |
| Positive incremental AUC | Integral of the positive part of glucose minus baseline | Omits both the starting level and below-baseline excursions |

The calculator interpolates a crossing inside each segment before measuring positive area. A peak between samples can be missed. Compare the same observation window and units. For a fixed duration, total area divided by duration is the time-weighted mean. A large incremental area and a high absolute glucose level are different properties.

Two illustrative profiles start and end at 90 mg/dL over 120 minutes. A triangle reaching 150 at 30 minutes and returning to 90 by 60 minutes has the same positive incremental area, 1,800 mg·min/dL, as a broader triangle peaking at 120 at 60 minutes. Keeping the 150 peak and stretching the triangle over the full 120 minutes doubles that area. The [Lean proofs](../NutriForm/Validation/FeedbackProofs.lean) check these examples and the positive-minus-negative area identity.

## Test on participant curves

We extracted the participant panels from [Meyer-Gerspach et al.](https://doi.org/10.1371/journal.pone.0150803), [Figshare raw data v2](https://doi.org/10.6084/m9.figshare.2743669.v2). The experiment administered 10, 25 and 75 g glucose intragastrically to 12 normal-weight participants and 12 participants with obesity without diabetes. Sampling times here are 0, 15, 30, 45, 60, 90 and 120 minutes. These were glucose challenges, not ordinary mixed meals.

There were 72 challenge records. One had incomplete glucose data. Of the 71 remaining, 68 also had complete insulin and 64 had complete insulin and active GLP-1. Missing panels stay absent. Two 75 g records, IDs 9 and 24, both peak at 8.2 mmol/L. Their starting levels are 5.5 and 4.7 mmol/L and the positive areas are 88.5 and 301.5 mmol·min/L. Open the offline viewer to inspect the individual samples.

The [comparison](../NutriForm/Validation/Excursions.lean) estimates **concurrent signed two-hour insulin iAUC**, in µU·min/mL, by least squares with an intercept. Insulin area is an outcome measured in this experiment. It does not measure clinical damage, and a high insulin response alone cannot diagnose insulin resistance. The score is mean absolute error per complete challenge. The internal test leaves all doses of each training participant out together. The external column uses the second cohort of the same experiment with the training coefficients fixed. No participant crosses the split.

| Features | Training / excluded curves | Internal MAE | Excluded cohort MAE |
|---|---:|---:|---:|
| Training mean | 35 / 33 | 841.29 | 2829.24 |
| Glucose dose | 35 / 33 | **449.42** | 2393.66 |
| Rise to sampled peak | 35 / 33 | 676.28 | 2397.61 |
| Signed iAUC | 35 / 33 | 772.76 | 2406.32 |
| Positive iAUC | 35 / 33 | 734.81 | 2328.51 |
| Rise and signed iAUC | 35 / 33 | 699.04 | 2390.60 |
| Dose, rise and signed iAUC | 35 / 33 | 500.87 | **2321.83** |
| Same model on GLP-1 subset | 34 / 30 | 490.13 | 1984.34 |
| Add measured active GLP-1 net area | 34 / 30 | 499.42 | 1995.74 |

Positive area beat peak rise for six of twelve excluded participants. The difference in error, peak minus positive area, was −0.54, −87.11 and +270.33 at 10, 25 and 75 g respectively. The overall advantage came from the largest dose. Omitting each excluded person in turn kept the difference positive, between 40.87 and 96.07. These are sensitivity checks, not confidence intervals. The large shift between cohorts cautions against using these regressions for personal prediction. The last two rows compare only the matched GLP-1 subset.

## Gut hormones and satiety

[Regulation](../NutriForm/Insulin/Regulation.lean) uses [Yau et al., §3.3](https://www.mdpi.com/2072-6643/9/2/135) for first-hour total GLP-1, GIP and acylated ghrelin responses. Water sets the intercept and the 36 g pure-sugar arms set additive slopes. The sucrose and free mixture arms were excluded from fitting but share the same seven men. Against a water-only forecast, GIP error fell from 1218.45 to 74.75 and ghrelin error from 1329.90 to 676.35 pg·min/mL. Total GLP-1 tied at 315.45. Using predicted GIP alone to estimate insulin worsened error from 5234.90 to 8640.52 compared with interpolating the pure-sugar insulin means. Active GLP-1 in the participant experiment remains a distinct measurement.

The meal-size model starts from the reference meal without the caloric preload. The fraction of preload energy displaced is `scale × signal / (offset + minutes)`. Energy alone sets the signal to one. Alternative scenarios scale it by the estimated GLP-1 increment, ghrelin suppression or their equal-weight mean, each normalized to equal glucose and fructose at 36 g. These are composition proxies derived from first-hour summaries, including for meals before one hour. They do not represent measured hormone concentrations at the meal. The fitted GIP readout is excluded from the satiety controller.

Each path is fitted to two rounded compensation observations. [Gadah et al.](https://research-information.bris.ac.uk/ws/files/61187403/Gadah_et_al_2016.pdf) report 60% for the drink at a 20-minute interval. [Soenen and Westerterp-Plantenga](https://academic.oup.com/ajcn/article-pdf/86/6/1586/23916840/znu01207001586.pdf) report 45% at 50 minutes for a sucrose-based beverage with a 64:36 glucose/fructose split. Energy alone gives `54/(70 + minutes)`. Every path fits both observations exactly. Differences between studies, doses and formulations are confounded with elapsed time. The fit cannot establish hormone mediation or a universal decay constant.

The next meal responds to its preload and to the preceding meal’s realized energy deviation. The carryover term uses the same fitted time function on the preceding deviation. The model caps reductions at the 250 kcal of background carbohydrate per block. The independent single-meal comparisons start with no carryover. The repeated-drink test carries forward the entire extra drink consumed with a fixed first meal.

| Next-meal MAE in kcal | Robayo | Monsivais | Crézé |
|---|---:|---:|---:|
| No displacement | 59.05 | 39.67 | 151.00 |
| Prior daily fraction | 60.15 | **8.78** | 112.76 |
| Mean of the two short-interval anchors | 62.59 | 72.33 | **28.15** |
| Time-dependent energy | 61.85 | 15.19 | 73.18 |
| GLP-1 proxy | 61.48 | 8.99 | 80.13 |
| Ghrelin proxy | 61.29 | 10.38 | 83.01 |
| Equal-weight mixture | 61.38 | 9.20 | 81.68 |

- [Robayo et al., Table 2](https://pmc.ncbi.nlm.nih.gov/articles/PMC10819987/) compared 100% OJ and an orange drink with water 60 minutes before lunch. We assume equal sugar shares for both in this test. The model missed their different responses. The beverage composition assumption limits the hormone comparison.
- [Monsivais et al., Tables 1 and 3](https://pubmed.ncbi.nlm.nih.gov/17616770/) compared HFCS 42, HFCS 55 and sucrose colas with a no-drink condition. We use 140 minutes from the specified 10:10 serving to the 12:30 lunch. The discussion also describes an approximate 120-minute interval. Observed lunch means were 979, 969 and 957 kcal against 1008 kcal. The individual drinks were not independent replications.
- [Crézé et al., §§2.2–2.3](https://pmc.ncbi.nlm.nih.gov/articles/PMC5986495/) provided 149 kcal of sucrose with a fixed meal and another 85 kcal 210 minutes later. The buffet followed 20 minutes later. The observed energy intake was 791 kcal against 942 with water. The energy model predicted 891 without carryover and 864.18 with it. The constant fraction did better here.

## Meal phase and insulin action

[Qian et al.](https://pmc.ncbi.nlm.nih.gov/articles/PMC6167165/) separated behavioral phase, biological phase and circadian misalignment in 14 adults. Estimated insulin sensitivity fell 25.4% from breakfast to dinner in the behavioral cycle and 16.5% under misalignment. They found no statistically significant isolated circadian-phase effect on sensitivity. Total β-cell responsivity fell 14.7% in the biological evening and rose 14.7% at behavioral dinner. The controller applies those effects separately. Lunch is halfway between morning and dinner. Inverting the schedule reverses biological phase and applies the misalignment factor. The existing model’s hepatic and peripheral sensitivity multipliers use the same composite scaling. Its pancreatic feedback parameter receives the responsivity multiplier. The overnight block retains only any misalignment penalty. These transfer choices are illustrative.

The [excluded profiles reported by Hinshaw et al.](https://pmc.ncbi.nlm.nih.gov/articles/PMC3712033/) use the measured breakfast sensitivity as a reference. The healthy profile was 11.2, 7.9 and 8.1. The clock predicted lunch and dinner of 9.78 and 8.36, lowering MAE from 3.20 to 1.07. In the type 1 diabetes cohort the corresponding profile was 5.1, 7.6 and 7.2. Error rose from 2.30 to 3.27. Units are 10⁻⁴ dL/kg/min per µU/mL. These comparisons test the meal-phase component. They do not validate the inverted scenario, insulin dosing or the chronic simulator.

## Reproduce

```sh
lake build
lake test
bin=.lake/build/bin/nutriform
$bin ir validate regulation
$bin ir curve mg 120 0=90 30=150 60=90 120=90
$bin ir regulate oj 100 2 60 energy aligned
$bin ir regulate hfcs55 100 2 60 combined inverted
mkdir -p data/build
$bin ir validate regulation csv > data/build/regulation.csv
python3 -B scripts/curve_explorer.py
python3 -B -m unittest discover -s scripts
```

Open `data/build/glucose-curves.html` for interactive comparison. The script packages the results of `ir validate regulation samples`. It computes no glucose metrics. `ir curve` takes units (`mg` for mg/dL or `mmol` for mmol/L), a reference concentration and minute=value samples. `ir regulate` takes the product, available carbohydrate grams per day over three equal preloads, days, minutes from drink to food, pathway and clock. The three preloads open the first three six-hour blocks. The clock represents meal phase rather than precise wall time. The daily model combines the new feedback with previous gastrointestinal and liver kinetics. It assumes carbohydrate displacement and omits colonic salvage. The ledger proof checks energy conservation, independently of whether the physiological predictions transfer. The earlier commands keep their previous behavior.

To regenerate [the input panels](../NutriForm/Validation/Challenges.lean) on macOS, download Figshare file 4421557 and run `python3 -B scripts/prepare_challenges.py doses.pdf > /tmp/Challenges.lean`. Compare with `cmp /tmp/Challenges.lean NutriForm/Validation/Challenges.lean`. The script uses PDFKit coordinates to preserve missing participant columns. Only source extraction and visualization use auxiliary tools. The numerical models, calibration and scoring run in Lean.
