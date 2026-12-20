# Adipose expansion, mobilization and ectopic fat

See [longitudinal intervention tests](INTERVENTIONS.md) for prospective timing, repeated measurements and comparisons on excluded studies.

There are three distinct tests here. A feeding experiment measures lipid distribution after overfeeding. A longitudinal study estimates the association of measured visceral adiposity with subsequent diabetes. A six-hour accounting model tracks transfers between stores. Only the first two have independent empirical comparisons. Their parameters do not identify a personal storage ceiling.

## Human calibration and excluded trial

[Rosqvist et al. 2014, LIPOGAIN, Table 2](https://pubmed.ncbi.nlm.nih.gov/24550191/) supplied palm-oil or sunflower-oil muffins for seven weeks to young, normal-weight adults. Mean consumption was 3.1 muffins/day. The MRI arm means represent 19 and 18 participants respectively. [Rosqvist et al. 2019, LIPOGAIN-2, results and Figure 2](https://pubmed.ncbi.nlm.nih.gov/31369090/) reported eight weeks of similar feeding in 60 independent adults with overweight or obesity, 30 per group, averaging 2.9 muffins/day. Both trials titrated intake to weight gain. Their muffins supplied roughly 51% of energy as fat, 44% as carbohydrate and 5% as protein. These are whole-food interventions, not pure fatty-acid doses.

Fit an MRI response per muffin consumed to the first trial only. The test multiplier is `(56 × 2.9)/(49 × 3.1)`. The comparator uses the mean across the two calibration arms for both oils. The oil-specific model uses the corresponding arm. This assumes a linear relationship with exposure and transfers the group-wide average dose to each arm. The ±20% rate variation is an illustrative sensitivity check, not an estimate of sampling variability.

| MRI change | Training palm / sunflower | Excluded palm / sunflower | Predicted palm / sunflower | Pooled MAE | Oil-specific MAE |
|---|---:|---:|---:|---:|---:|
| Total body fat, L | 1.50 / 0.97 | 2.22 / 1.77 | 1.604 / 1.037 | 0.675 | 0.675 |
| Visceral fat, L | 0.22 / 0.11 | 0.37 / 0.26 | 0.235 / 0.118 | 0.139 | 0.139 |
| Liver fat, percentage points | 0.56 / 0.04 | 1.54 / −0.09 | 0.599 / 0.043 | 0.815 | 0.537 |

Both volume models underestimated both arms. Equal mean absolute errors follow because the two models share the same average prediction and all errors have the same sign. The liver-fat improvement persists across the assumed sensitivity range, yet the palm-arm increase was substantially underpredicted. LIPOGAIN-2 reported a between-group difference for liver fat and statistically inconclusive differences for visceral and total fat. These three endpoints share a cohort.

For the conditional partition test, the visceral shares of measured total fat gain in LIPOGAIN were `0.22/1.50` and `0.11/0.97`. The pooled share was `0.33/2.47`. Multiply each by the **observed** total fat gain in LIPOGAIN-2 to test distribution alone. Oil-specific predictions of 0.326 and 0.201 L had MAE 0.0518 L against 0.0485 L pooled. Using actual total gain excludes that feature from the list of outcomes predicted in this conditional test. These are ratios of changes in group means.

## Adipose dynamics

[Adipose.lean](../NutriForm/Insulin/Adipose.lean) refines the [existing insulin-sensitive turnover model](DYNAMICS.md). Six-hour gross mobilization, restoration, oxidation, export and clearance still run in the body ledger. Visceral fat is a subset of adipose energy. Positive net gain is split into visceral and residual stores. Loss shrinks both in proportion to opening amounts. The residual includes subcutaneous fat and has no separate measurement of each anatomical depot.

The whole-diet scenario uses the midpoint of the two experimental visceral shares. Applying MRI volume shares to energy and to mixed diets is an explicit assumption. Initial visceral energy is an illustrative 8,000 kcal within the prior 80,000 kcal adipose store. There is no default capacity limit. If a spare-capacity scenario is supplied, additional residual-depot deposition above the ceiling is debited once from adipose and divided between liver and muscle. The illustrative 50:50 split, ceiling and simulated changes in individual organs have no fitted clinical interpretation. [Lean proofs](../NutriForm/Validation/AdiposeProofs.lean) verify that redistribution preserves the energy total.

The separate `clampReleaseRatio` uses the [Luukkonen et al. overfeeding study, Figure 2C](https://pmc.ncbi.nlm.nih.gov/articles/PMC7082640/). Hyperinsulinemic glycerol appearance changed from 2.08 to 2.31 and 2.59 to 2.14 µmol/kg/min in the saturated-rich and unsaturated-rich arms. The function interpolates between the two corresponding fatty-acid compositions. Fasting lipolysis did not show the same finding. We keep the clamp contrast separate from spontaneous daily energy mobilization and have no independent clamp replication here.

## Longitudinal association check

[Boyko et al.](https://pubmed.ncbi.nlm.nih.gov/10857936/) reported an adjusted diabetes odds ratio of 1.60 (95% CI 1.10–2.30) per cohort standard deviation of baseline intra-abdominal fat area in the second-generation Japanese American group. Carry that estimate to two separate cohorts and compare with a null association of 1.

- [IRAS Family](https://pubmed.ncbi.nlm.nih.gov/19641896/) reported an adjusted OR of 1.68 (1.22–2.33) for visceral adiposity, with 90 incident cases over five years. The association became inconclusive in a joint model including insulin sensitivity and acute insulin response.
- [Dallas Heart Study](https://pubmed.ncbi.nlm.nih.gov/22990274/) reported an adjusted OR of 2.42 (1.59–3.68) per SD of visceral fat mass in adults with obesity, with median follow-up of seven years.

The transferred estimate has mean absolute difference 0.45 in OR units against 1.05 for the null. The range uses the training OR confidence limits and holds excluded estimates fixed. This is a descriptive check of published associations. Imaging measures, adjustment, populations, follow-up and the absolute size of one SD differ. The result cannot convert a modeled change in visceral kcal into a person's diabetes probability. The [Japanese American analysis of five-year changes](https://diabetesjournals.org/care/article/36/2/289/38189/Change-in-Visceral-Adiposity-Independently) addresses a different exposure in an overlapping cohort and is excluded from scoring.
