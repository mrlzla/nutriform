# Which features of processed food improve predictions?

See the [six adaptation models and their excluded-study results](ADAPTIVE_PROCESSING.md) for the next set of tests.

See [food processing and health outcomes](PROCESSING_HEALTH.md) for the linked mortality analysis, trial transfers, satiety and mitochondrial measurements.

**Texture improved estimates of how much people ate in a meal.** Adding a texture-based estimate of eating speed to energy density cut mean absolute error from 14.36 to 9.65 percentage points across four excluded studies. The largest miss came when both texture and processing level changed. The rule also underestimated the drop in daily intake in all three longer comparisons.

**The evidence for chemical exposures ends much earlier in the causal chain.** The calculations estimate amounts in food. They do not establish how much reaches tissue, whether an exposure causes disease, or whether seed oil in a processed food changes cardiovascular risk. The [oil and mortality analysis](OIL_CONTEXT.md) addresses a different question.

[Scores](upf-scores.csv) · [Calibration and test rows](upf-rows.csv) · [Exposure checks](upf-exposures.txt) · [Lean model](../NutriForm/Food/Processing.lean) · [Study comparisons](../NutriForm/Validation/UPF.lean)

## Seven mechanisms and their limits

| Mechanism | What the engine estimates | What happened on excluded data |
|---|---|---|
| Food structure | Relative change in eating rate for harder vs softer texture | Error fell from 25.20 to 12.05 percentage points vs predicting unchanged pace. Three of four studies improved. |
| Eating rate | How a change in pace alters intake at a given density | Texture plus density beat density alone in all four meal studies. A measured-pace diagnostic gave 9.80 points of error. |
| Energy density | How offered kcal/g changes energy intake | At matched texture, error fell from 25.08 to 20.94 points vs holding grams fixed. Only one excluded sandwich trial. |
| Short-term satiety | How many fewer kcal people eat in a main course after a first course | Weight-based error of 56.41 kcal slightly exceeded 54.92 for a calorie-based rule. Both outperformed zero compensation at 165.38 kcal. |
| Emulsifier exposure | Separate ingested mg by ingredient and portion | Assay-based calculations only. No independent measurement of individual intake was available for this comparison. |
| Frying and oxidation products | Transfer of total polar compounds (TPC) to edible fat, plus a separate measured aldehyde dose | TPC error fell from 2.28 to 1.93 points vs copying fryer values. Simple mixing gave 2.03. No confirmed independent replication for the individual aldehyde. |
| Intestinal responses | Carrageenan contrasts in two separate markers | A proportional dose rule badly missed one small trial. The other marker could not distinguish the tested rules within figure-reading precision. |

These are retrospective tests on selected published group summaries. Each comparison fits on the indicated studies and evaluates on other studies. We average absolute errors within each study group, then average the group errors equally. A win means a strictly smaller group error. Some research teams recur. The 23 comparisons share data across endpoints, controls and sensitivity analyses. Their 102 test rows include repeated contrasts. They cannot be counted as independent replications.

A percentage-point error is the absolute gap between two percentage changes. For example, a predicted drop of 15% and a measured drop of 39% differ by 24 points. Results describe average prediction errors, without a significance test or an individual prediction interval. The CSV bounds describe sensitivity to model assumptions where available. Equal endpoints denote a point value. They are never confidence limits.

## Meal size, pace and energy density

The [meal implementation](../NutriForm/Validation/ProcessingMeals.lean) uses two calibration experiments.

* [Bolhuis et al., 2014](https://doi.org/10.1371/journal.pone.0093370) supplies the eating-rate ratio for harder vs softer lunch, 25/37 g per minute relative to the reference. The reverse uses the reciprocal. Unchanged texture gives a ratio of one. A harder menu can change several properties at once. This binary comparison cannot locate a specific effect of industrial processing.
* [Karl et al., Table 2](https://doi.org/10.1002/oby.20075) assigned oatmeal at 20 or 80 g/min and 1.2 or 1.6 kcal/g. At the slower rate the means were 601 and 733 kcal. At the faster rate they were 697 and 999 kcal. For each input, average the two log intake ratios at fixed levels of the other input and divide by the log input ratio.

With rate ratio R and served density ratio D, the fitted energy ratio is `R^0.165116 × D^0.970725`. Report `100 × (ratio − 1)`. The program uses floating point for logs and powers, then converts the computed ratio to six decimals for scoring. In the main test only the assigned texture and offered densities enter the forecast. Measured speed often contains the same consumed mass as the outcome, so using it is a separate diagnostic.

| Excluded study | Contrasts | Density only error | Texture and density error |
|---|---:|---:|---:|
| [Heuven 2024](https://edepot.wur.nl/676088#page=6) | Breakfast and lunch | 13.40 | 6.90 |
| [Lasschuijt 2025, Tables 2 and 4](https://edepot.wur.nl/698063#page=7) | Sandwiches at two densities | 9.44 | 6.86 |
| [Teo 2022](https://pmc.ncbi.nlm.nih.gov/articles/PMC9257473/) | Soft ultra-processed vs hard minimally processed | 29.34 | 23.67 |
| [Zijlstra 2010](https://doi.org/10.1016/j.appet.2010.08.014) | Luncheon meat, meat substitute and candy | 5.25 | 1.16 |
| **Mean, percentage points** | **8** | **14.36** | **9.65** |

Heuven included water in speed. The sandwich comparison excludes optional salad. Teo's extreme meals differed in palatability and processing as well as texture. Their densities come from a [coauthor presentation, slide 20](https://www.dairycouncil.co.uk/assets/files/forde-ni_ndc_march-23.pdf#page=20). Zijlstra measured speed in a separate session. We calculated intake from eaten grams and offered density in [chapter 5](https://edepot.wur.nl/139603#page=89). Two foods showed unchanged mean pace, a clear limit of the texture rule.

* Removing Teo reduced error from 9.36 to 4.98 points with texture added. In the full set, predicting zero change gave 16.11 points. Texture alone and always applying the 13% Bolhuis lunch reduction each gave 11.59 points, with different errors per study. The combined rule beat each in three of four studies.
* The sandwich high vs low density range extends well outside the calibration range. The matched-texture tests reuse that same trial. In a separate [two-day density experiment](https://pubmed.ncbi.nlm.nih.gov/16400043/), a 25% reduction in density gave a reported 24% decrease in calories. The forecast was 24.37%.
* At matched density the harder-meal rule predicts a 6.27% reduction. Daily means excluding fixed snacks fell from 2,078 to 1,892 and from 2,450 to 1,501 kcal in the [one-day pilot](https://doi.org/10.1007/s00394-023-03202-z). Rounded daily means fell from 2,671 to 2,301 kcal in the [two-week crossover](https://pubmed.ncbi.nlm.nih.gov/41314613/). Error fell from 18.85 to 12.58 points vs no change, with all three drops underestimated. The older [whole-diet contrasts](OIL_CONTEXT.md) appear separately for context.

## Short-term compensation

[Soup, Tables 2 and 3](https://pmc.ncbi.nlm.nih.gov/articles/PMC2128765/) supplied a single anchor. Across four soups, main-course intake fell by `936 − (704 + 658 + 677 + 654)/4 = 262.75` kcal. Average assigned portions were 461.5 g and 150.5 kcal. Separate rules divide the displacement by each quantity. A single anchor cannot separate both contributions jointly. Lean bounds remaining main-course intake between zero and the reference amount.

In the excluded [apple experiment](https://pmc.ncbi.nlm.nih.gov/articles/PMC2664987/), 266 g portions displaced 315 kcal for whole apple, 224 for purée, 158 for juice with fiber and 134 for juice. The mass rule predicted about 151 kcal every time. A [300 g salad](https://pmc.ncbi.nlm.nih.gov/articles/PMC3874079/) displaced 123 kcal. These studies share a research setting. The intervals were 15 minutes for soup and apple and 20 minutes for salad. These endpoints address the next course only. The optional CLI combination of texture and a first course has no joint validation.

## Emulsifiers and frying products

For each ingredient, sum `portion g × concentration mg/kg ÷ 1000`. Keep carrageenan, carboxymethylcellulose (CMC), polysorbate 80 and soy lecithin separate. A missing concentration in a consumed portion leaves that ingredient's total unknown. The [Korean polysorbate 80 assay](https://pmc.ncbi.nlm.nih.gov/articles/PMC11339194/) reported 37.4–395.2 mg/kg in positive ice cream samples and 22.5–374.0 mg/kg in positive sausage samples. The corresponding hypothetical 100 g portions contain 3.74–39.52 and 2.25–37.40 mg. These examples apply to positive samples only. Unit conversion requires no fitted coefficient. We lack a test cohort with measured individual exposure for these food calculations.

The [frying implementation](../NutriForm/Validation/FryingTransfer.lean) estimates TPC as a percentage of lipid extracted from the finished food. If f is the share of that lipid from the fryer, the estimate is `(1 − f) × initial TPC + f × k × bath TPC`. The slope through zero from five oils after 15 fryings was 1.012622. See [Dobarganes et al., Table V](https://doi.org/10.1021/jf00028a033). Raw potato uses f = 1. Prepared foods require measured composition to estimate f. This is a conditional calculation given the bath and food assays.

* [Garrido-Polonio 1994](https://pubmed.ncbi.nlm.nih.gov/7732705/) supplied one raw potato test. The bath contained 18.7% TPC and extracted fat 21.2%. Calibration reduced absolute error from 2.50 to 2.26 points.
* [Holgado 2024, Tables 2 and 6](https://doi.org/10.3390/foods13152419) and [Ruiz-Méndez 2021](https://pmc.ncbi.nlm.nih.gov/articles/PMC8700722/) supplied nine prepared-food tests. We group these papers together because investigators overlap and initial samples may overlap. Calibrating the transfer factor slightly worsened mean error from 1.56 to 1.59 points vs simple mixing. These are separate experiments with limited laboratory independence.

TPC includes material from processes other than oxidation. To estimate a specific aldehyde dose, use its measured concentration in the finished food in µg/g and multiply by grams eaten, then divide by 1,000 for mg. [Boskou et al., Tables 2–3](https://doi.org/10.1002/ejlt.200500236) reported 5–11 µg/g trans,trans-2,4-decadienal in deep-fried potatoes across eight sunflower oil batches. That yields 0.75–1.65 mg in 150 g. Fitting food concentration against bath concentration and transferring to pan frying in the **same paper** reduced error from 4.13 to 0.79 µg/g vs a fixed mean. In [Kardemir et al.](https://doi.org/10.1016/j.foodres.2019.01.020), the fries formula at 97 µg/g in oil gives 8.67 µg/g in food vs 29 reported for chips. Product and potentially isomer definitions differ. See [thesis §3.1.1](https://etd.lib.metu.edu.tr/upload/12624921/index.pdf#page=65). Both checks stay outside the independent scores.

## Intestinal markers

The [intestinal model](../NutriForm/Validation/ProcessingGut.lean) applies only to the specified carrageenan comparisons. At positive dose D, a contrast y measured at dose d gives the family `y × (D/d) × (K+d)/(K+D)`. The constant rule uses K = 0. The proportional rule is the large-K limit. [Lean proves](../NutriForm/Validation/ProcessingProofs.lean) that all nonnegative K agree at the calibration dose. One dose cannot identify saturation. The same file checks bounds on mixing and course intake. These are mathematical guarantees conditional on the assumptions.

**Fecal calprotectin in ulcerative colitis.** [Bhattacharyya 2017, Table 3](https://journals.sagepub.com/doi/10.3233/NHA-170023) used capsules titrated from 100 to 200 mg/day. Terminal means differed by 171 − 111 = 60 µg/g in small arms of five and seven people. Follow-up could end at relapse or dropout or continue to 52 weeks. Missing measurements and timing limit interpretation. [Laatikainen 2023](https://doi.org/10.29219/fnr.v67.9575) tested 2,000 mg/day for seven days in a crossover with seven women, using an oat beta-glucan comparator. The observed mean difference was 287 − 241 = 46 µg/g. The study's log-scale test was nonsignificant. These raw differences do not recover paired changes.

Using 200 mg/day as the first nominal dose, proportional scaling predicted 600 µg/g for the second study, an error of 554. A constant contrast missed by 14 and zero by 46. Reversing the studies gave errors of 55.4, 14 and 60 respectively. Differences in formulation, selection, comparison groups and timing prevent this from identifying a causal dose curve.

**Urinary lactulose/mannitol.** [Wagner, supplement S2](https://doi.org/10.1186/s12916-024-03771-8) supplied means of 0.0196 and 0.0147 after 500 mg/day for 14 days. The active/control ratio was 1.333. The excluded [Wellens FOAM study](https://doi.org/10.1016/j.cgh.2025.08.005) used 375 mg/day for 28 days following a two-week run-in. [Figure 4C](https://ars.els-cdn.com/content/image/1-s2.0-S1542356525006986-mmc2.pdf#page=6) suggests medians near 0.0055 and 0.0041. Allowing ±0.0003 for each plot reading gives a ratio range of 1.18–1.53. This is an assumed reading tolerance and contains the fixed, daily and cumulative forecasts of 1.333, 1.25 and 1.50. Collection protocols and summary statistics differ. FOAM found no significant difference on this marker. The close point estimate cannot rank these models reliably.

## Reproduce the analysis

From the repository root with the Lean toolchain active, run the following. Python packages the display and independently checks arithmetic. Lean fits, predicts and scores.

```sh
lake build
lake test
.lake/build/bin/nutriform diet validate upf
.lake/build/bin/nutriform diet validate upf csv > docs/upf-scores.csv
.lake/build/bin/nutriform diet validate upf rows > docs/upf-rows.csv
.lake/build/bin/nutriform diet upf evidence > docs/upf-exposures.txt
python3 -B -m unittest discover -s scripts -p 'test_upf.py'
python3 -B scripts/upf_report.py
```

Open `data/build/upf.html` locally. To explore individual inputs, use the commands below.

```sh
.lake/build/bin/nutriform diet upf meal 700 1.5 1.4 harder 300 100
.lake/build/bin/nutriform diet upf dose ps80 100=215.2
.lake/build/bin/nutriform diet upf dose cmc '10=?' 15=100
.lake/build/bin/nutriform diet upf fried 150 10 0 20 1 11
```

The meal inputs are reference kcal, reference and new kcal/g, relative texture, then optional first-course grams and kcal. Each additive item gives grams and concentration in mg/kg. The frying inputs are portion grams, final fat percentage, initial and bath TPC percentages, fryer fraction from zero to one and optional whole-food aldehyde concentration in µg/g.
