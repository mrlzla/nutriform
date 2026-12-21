# Adding coronary mortality and LDL comparisons

[Trial summaries](../data/curated/studies/reliability-lipids.tsv) follow the [expansion protocol](EXPANSION_PLAN.md). Searches covered earlier randomized secondary-prevention dietary fat trials and controlled very-low-carbohydrate diets with elevated saturated fat and LDL-C measurements. These are targeted extractions. Trial-level estimates can share research teams, reporting conventions and extraction sources even when participants are different.

## Coronary mortality

The common extraction source is [Harcombe et al., Table 1](https://pmc.ncbi.nlm.nih.gov/articles/PMC4985840/). Use only secondary-prevention trial rows with arm-specific CHD deaths and denominators. Do not count the review as a cohort. For each trial, calculate the crude risk ratio (a/n)/(b/m) and approximate log SE √(1/a − 1/n + 1/b − 1/m). This approximation can be poor with one death. Follow-up and assigned diets differ. These estimates do not isolate saturated fat.

| Additional trial | Intervention | Comparator | Design choice |
|---|---:|---:|---|
| [Rose](https://doi.org/10.1136/bmj.1.5449.1531) | 5/28 | 1/26 | Corn oil, shared control included once. Olive oil excluded. |
| [Low-fat post-MI](https://pubmed.ncbi.nlm.nih.gov/4158171/) | 17/123 | 20/129 | Reduced total fat |
| [MRC](https://pubmed.ncbi.nlm.nih.gov/4175085/) | 27/199 | 25/194 | Soya oil plus diet restrictions |
| [DART](https://pubmed.ncbi.nlm.nih.gov/2571009/) | 97/1018 | 97/1015 | Fat advice in a factorial design |
| [STARS](https://pubmed.ncbi.nlm.nih.gov/1347091/) | 1/27 | 3/28 | Diet alone versus usual care, excluding the drug arm |

Minnesota, LA Veterans and WHI are primary or mixed prevention. Oslo and Sydney already have records. The review gives Sydney 35/221 and 25/237, inconsistent with the [recovered-data report](https://www.bmj.com/content/346/bmj.e8707) at 16.3% and 10.1%. Keep the original registered rounded ratio for the test and flag the review extraction. The precise source of this discrepancy is unknown. All added CHD counts come from a single secondary tabulation and warrant original-paper checks. The simulations assume independent reversals and cannot account for shared transcription bias.

## Very-low-carbohydrate diets and LDL-C

* [Volek women](https://doi.org/10.1080/07315724.2004.10719359) and [Sharman men](https://www.sciencedirect.com/science/article/pii/S0022316623027281) used separate samples in the same research program. We use phase-end differences from randomized crossovers. No paired SE was inferred from marginal SDs.
* [Noakes et al.](https://pmc.ncbi.nlm.nih.gov/articles/PMC1368980/) supplied arm changes and SEMs at week 12. The comparison uses the very-low-fat arm, excluding the additional high-unsaturated-fat comparator to avoid reusing participants.
* [Johnston et al.](https://doi.org/10.1093/ajcn/83.5.1055) reported five increases of 0.08, 0.13, 0.41, 0.44 and 0.52 mmol/L plus four changes averaging −0.57 ± 0.18 SEM on keto. The comparator had two increases of 0.05 and 0.13 plus eight changes averaging −0.78 ± 0.21 SEM. Recombine the groups by size. Within each negative subgroup of n, the sum of squared deviations is n(n−1) SEM². Add deviations of subgroup means and positive values from their combined arm mean, then divide by N(N−1) for the arm mean variance. The contrast is +0.5282 with approximate SE 0.2697 mmol/L from rounded data.
* [Retterstøl et al.](https://pubmed.ncbi.nlm.nih.gov/30408717/) supply a three-week contrast using rounded means. The high-fat group consumed more saturated fat. One baseline SD cannot stand in for the uncertainty of a change.
* The [runner comparison](https://pmc.ncbi.nlm.nih.gov/articles/PMC8955386/) starts on day four, and [the training study](https://pmc.ncbi.nlm.nih.gov/articles/PMC9168912/) reports medians. Neither supplies a comparable mean change from a pre-diet baseline. Keto-Med percent changes remain a separate outcome.

These comparisons cover weeks to a year, varied populations and diets. None converts a lipid change into an event probability.
