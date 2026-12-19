# Which features of processed food improve predictions?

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
