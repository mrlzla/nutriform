# Protocol for the six mechanism extensions

These are retrospective tests. Some table values were visible during extraction. The comparisons below fix the main omega and lipoprotein models before scoring. The independently developed sodium, oil and adipose panels document their own splits. None changes the default forecasts or the [earlier evidence ledger](EXPANDED.md).

## Omega-6 and omega-3

Use final arm log ratios for EPA and DHA separately. Fit to plasma phospholipid percentages, with one vote per study. Use the paired diet rows from Wood et al. with two nutrient amounts and readable final plasma phospholipid means. Keep the larger Goyens report once. Orient the higher-ALA arm as active. At equal ALA orient higher LA as active. Retain all usable contrasts with a common reference, with divided study weights.

Compare an additive model for separate transformed ALA and LA doses with the same model plus their product. Use arm features log((0.5 + ALA)/1.5) and log((3 + LA)/8) where exposures are percent of energy. The product difference is the difference of the within-arm products. Fit through zero on arm differences with ridge 0.1 per coefficient after weighting each trial to one. The offsets and penalty are working assumptions. Use every study as a whole-study omission and separately hold out the 2026 Sergeant plasma concentration comparison. Check transfer to red-cell composition in Kontogianni and the elderly Wensing comparison. Treat those as different measurements. Compare simple ALA-only, ratio-only and shared saturable conversion rules as sensitivities. Never count multiple assays on the same people as new replications.

Use independent human contrasts at approximately fixed ALA for the direction of EPA under higher LA. Keep the separate high marine omega-3 diet comparisons and mediator forecasts distinct from that question. A ratio of dietary inputs cannot establish conversion flux, enzyme activity or disease effects.

## Lipoproteins and intervention transport

Preserve the [statin split](APOB.md). Fit log event ratio through zero against LDL-C reduction, ApoB reduction and the reduction in a proxy for cholesterol per atherogenic particle, separately or jointly as documented. Use the four earlier statin trials as calibration. Evaluate three later statin trials and other drug classes separately. Use the same achieved gaps and outcomes for comparisons. Include a cumulative exposure sensitivity. For CETP drugs add an independent pressure term fitted to the three pressure-target trials in [Vascular risk](VASCULAR_RISK.md). Test against observed clinical outcomes, including adverse and null estimates. A post-treatment biomarker forecast is conditional and cannot identify mediation or individual risk.

## Stress tests

Use per-study average absolute error within each outcome and unit. In a separate direction screen reverse all oriented outcomes from a study together with probability 0, 5, 10, 15 or 20 percent. For model improvement, compare the frozen extended and baseline losses before and after the outcome reversal. Recompute the vote for each study. A strict majority must remain after any one study is removed. Require at least 90% probability of retaining that majority. Display a single external result as insufficient replication regardless of its sign. This is a label-error stress test on excluded outcomes. It does not account for training errors or linked biases across laboratories. Separately refit the omega models under altered training contrasts and keep all target observations unchanged. No probability in these scenarios estimates whether an article is true.

**Amendment, 21 December 2026, after the results were seen.** A study win counts toward the forecast rule only if the extended model would lose on the reversed outcome. The extended model must also beat a no-change prediction. Percent changes are reversed by inverting the ratio instead of the sign. The original vote and its probability remain in the [stress table](mechanism-stress.csv) as `study_wins` and `p_majority_win`.
