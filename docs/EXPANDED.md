# Which findings survived the expanded evidence check?

[Additional physiology and chemical measurements](MECHANISM_TESTS.md) use separate study groups and reversal tests.

**Four of 11 comparisons passed at 20% simulated reversals.** They concern incremental glucose area after walking breaks, LDL-C on selected vegan diets, LDL-C on very-low-carbohydrate diets high in saturated fat, and diabetes incidence in lifestyle programs. None of these tests establishes the best diet for an individual. Calibration improved relative to the earlier robust fit in some comparisons, with no consistent advantage over simpler alternatives.

[Download the offline explorer](https://raw.githubusercontent.com/mrlzla/nutriform/main/docs/expanded.html) · [Analysis plan](EXPANSION_PLAN.md) · [Original 27-cohort benchmark](RELIABILITY.md) · [Input ledger](../data/curated/studies/expanded.tsv)

## What changed

We added 29 distinct trial cohorts to 27 previously used by the comparison engine. There are now 36 calibration cohorts and 20 exclusions. The earlier 14 exclusions kept their roles. Within each expanded family, we withheld the newest added report by publication year, leaving six additional tests. In all, 23 new cohorts entered calibration. This targeted search and retrospective split are subject to selection bias. A new exclusion here means new to this benchmark. It does not imply a previously unseen publication or a new prospectively registered study.

| Source group | Added | Distinct trial cohorts now | New exclusion |
|---|---:|---:|---|
| [Diabetes prevention](RELIABILITY_PREVENTION.md) | 3 | 6 | Japan Diabetes Prevention Program |
| [Walking breaks](RELIABILITY_PREVENTION.md) | 7 | 9 | Wongpipit, Thailand |
| [Coronary death](RELIABILITY_LIPIDS.md) | 5 | 7 | STARS |
| [LDL-C on high-saturated-fat ketogenic diets](RELIABILITY_LIPIDS.md) | 5 | 7 | Retterstøl |
| [Vegan diet LDL-C](RELIABILITY_DIETS.md) | 5 | 9 | BROAD |
| [Weight change at 12 months](RELIABILITY_DIETS.md) | 4 | 7 | Foster 2010 |

The other five comparisons still have only two or three cohorts. We found no additional verified matches in this search. The [Stanhope feeding study](https://www.jci.org/articles/view/37385) describes matched groups, and the [FGF21 secondary report](https://pmc.ncbi.nlm.nih.gov/articles/PMC9572320/) presents fasting insulin as a median. [Mycomeat](https://pubmed.ncbi.nlm.nih.gov/37624376/) tested fungal protein. We did not widen the plant patty definition to include it. A different measure of insulin sensitivity, a type 1 diabetes clamp, or a later sunscreen follow-up would also change the question. These omissions are limits of the search.

## Seven questions, eleven outcomes

Percentages are the probability that a strict majority of the published point estimates keeps its original direction if each cohort independently reverses its comparison with the indicated probability. Ties lose. A reported zero remains zero and counts in the denominator. The analysis [requires](EXPANSION_PLAN.md) at least 90% retention, stability after dropping any one cohort, and agreement between the expanded arithmetic cautious forecast and every excluded point estimate. That last check uses the fixed comparator, separate from the fitted mixture. Bold values pass all three conditions.

| Original question and observed direction | Sources + holdouts | 5% | 10% | 15% | 20% |
|---|---:|---:|---:|---:|---:|
| 1. Glucose vs fructose, fasting insulin | 1 + 1 | Tie | — | — | — |
| 1. Lower insulin sensitivity change with saturated vs monounsaturated fat | 1 + 1 | **90.25%** | 81% | 72.25% | 64% |
| 1. Lower diabetes incidence under diet and activity programs | 3 + 3 | **99.78%** | **98.42%** | **95.27%** | **90.11%** |
| 1. Lower incremental glucose area with walking breaks | 7 + 2 | **100.00%** | **99.91%** | **99.44%** | **98.04%** |
| 1. Short sleep and liver glucose production | 1 + 1 | Tie | — | — | — |
| 2. Coronary deaths on modified fat diets, four lower and three higher | 5 + 2 | 83.91% | 73.65% | 67.02% | 62.57% |
| 3. More day-one sunburn with SPF 50+ than SPF 100+ | 1 + 1 | **90.25%** | 81% | 72.25% | 64% |
| 4. Lower LDL-C with plant alternatives vs animal meat | 1 + 2 | **99.28%** | **97.20%** | **93.93%** | 89.60% |
| 5. Lower LDL-C change with the selected vegan diets | 6 + 3 | **100.00%** | **99.91%** | **99.44%** | **98.04%** |
| 6. Weight change favored low carbohydrate at 12 months | 5 + 2 | **97.85%** | **92.58%** | 85.59% | 77.82% |
| 7. Higher LDL-C on very-low-carb diets high in saturated fat | 5 + 2 | **99.98%** | **99.73%** | **98.79%** | **96.67%** |
| **Passing outcomes** | **36 + 20** | **8** | **6** | **5** | **4** |

[Unrounded decisions](expanded-survival.csv). Values displayed as 100.00% are rounded. The same signs and sample counts produce the same probabilities even if the estimates have different uncertainty. The numbers are conditional on hypothetical reversals, not probabilities of scientific truth. Two findings illustrate the limits.

* Only **one of nine** walking contrasts has an estimated sampling SE in this extract. The five net-area estimates retain a majority 94.21% of the time at 20%. The three positive-only estimates retain it 89.60% of the time. One other protocol has unclear clipping. These subgroup checks concern direction alone. They do not have the same train/test design as the full sample.
* Diabetes prevention clears the cutoff by 0.112 percentage points. The meat replacement result misses by 0.4 points. Small differences around a chosen threshold do not rank the health importance of these findings.

Direction does not resolve mechanism. The glucose comparison cannot isolate the cause of insulin resistance. The [coronary mortality trials](RELIABILITY_LIPIDS.md) differ in interventions and follow-up, and both test directions occur. They cannot establish an effect on combined cardiovascular events or the safety of an individual oil. The two sunscreen trials cannot set a safe UV duration. LDL-C is a marker, and the ketogenic result applies to high-saturated-fat interventions. Five favorable, one unfavorable and one rounded null weight contrast cannot establish optimal macronutrient intake. The earlier open questions about juice, HFCS and peaks independent of AUC still need different evidence.

## What recalibration actually improved

The table gives **absolute error on each new exclusion** at 10% assumed wide-component probability. Rows have different units. Lower is better within each row. Neither the old nor the expanded fit used these six outcomes. The earlier fit uses the same archived source contrasts rounded to six decimals. The expanded fit first adds cohorts with common spread, then includes sampling variance where available.

| New test and unit | Old robust | Expanded, common spread | Expanded with SEs | Simple expanded cautious |
|---|---:|---:|---:|---:|
| Japan prevention, rate ratio | 0.215 | 0.100 | 0.194 | 0.126 |
| Walking, mean ratio | 0.051 | 0.076 | 0.072 | 0.067 |
| Coronary death, risk ratio | 0.574 | 0.620 | 0.630 | 1.225 |
| Vegan LDL-C, mg/dL | 7.946 | 7.033 | 7.187 | 6.941 |
| Weight, kg | 1.703 | 1.048 | 0.965 | 1.057 |
| Ketogenic LDL-C, mmol/L | 0.627 | 0.504 | 0.551 | 0.502 |

[All 100 predictions](expanded-predictions.csv). At 10%, the SE-aware fit beat the old robust fit in 4 of 6 new exclusions, the common-spread update in 2 of 6, the simple cautious estimate in 2 of 6 and no difference in 5 of 6. On the original 14 holdouts, averaging errors within each of the 11 families, it beat the old robust fit in seven and tied four. It beat the expanded cautious estimate in four, tied one and lost six. Comparisons tolerate one unit in the last displayed decimal (0.000001). No default was changed.

| Wide-component probability | Wins vs old robust on six new tests | Wins vs expanded common spread | Wins vs expanded cautious |
|---|---:|---:|---:|
| 0% | 3 | 3 | 2 |
| 5% | 3 | 2 | 2 |
| 10% | 4 | 2 | 2 |
| 15% | 4 | 2 | 2 |
| 20% | 4 | 2 | 3 |

The [Lean model](../NutriForm/Validation/ReliabilityFit.lean) works in native differences or log ratios. Its common effect has a zero-centred normal prior of SD s, using the [previous scales](RELIABILITY_PLAN.md). For a source with SE u, ordinary residual variance is s² + u² and wide variance is 25s² + u². Unknown SEs retain the old total spreads of s and 5s. This fallback can give more influence to poorly documented sources. The common-spread comparison exposes its sensitivity. Neither estimated sampling uncertainty nor the fitted SD includes all risk of bias. The 5–20% mixture settings model noise during calibration. Independent reversals are a separate directional stress test.

## Publication bias and selective outcome reporting

[Selection estimates](expanded-selection.csv) use the training cohorts only. We compared equal weights with twofold and fivefold higher publication probabilities for results aligned with the training mean, results opposing it, or apparently clear results (absolute working effect above 1.96 SE). Inverse-probability weights reduce the favored studies' contributions. We repeated the clarity scenario classifying every missing SE as clear or as unclear. This is a separate sensitivity calculation on arithmetic or log-scale means. It cannot infer a publication rate or reconstruct unobserved trial outcomes.

* At fivefold preference, the low-fat minus low-carb weight estimate spans +0.15 to +1.82 kg across scenarios, compared with +1.34 kg unweighted. The vegan LDL-C comparison moves from −9.92 to −6.44 mg/dL when apparently clear results are favored.
* Single-source families cannot show variation under reweighting. If all effects point the same way, favoring one sign equally also leaves that mean unchanged. These limits motivate a separate missing-study check.
* In an [additional stress test](expanded-missing.csv), fix one unpublished cohort in the opposing direction and flip only published signs at 20%. Walking and vegan LDL-C retain 91.44%, diabetes prevention 90.11%, and high-saturated-fat keto LDL-C 85.20%. With two such opposing cohorts, only walking and vegan LDL-C still exceed 90%. The unchanged percentages in some cases follow from the integer threshold for a strict majority. These scenarios hold the original eligibility checks fixed and do not invent outcome magnitudes.

## Evidence quality and reproduction

[How sources were checked](SOURCE_GATE.md) · [Physiological audit of 1,007 food days](PHYSIOLOGY_AUDIT.md) · [Trial registry and uncertainty](../scripts/prepare_expanded.py) · [Independent numerical replay](../scripts/test_expanded.py)

The [Lean comparison layer](../NutriForm/Validation/Expanded.lean) embeds the approved registry. Python rebuilds the study inputs and independently checks the numerical outputs. Run from the repository root on the build server.

```sh
python3 -B scripts/prepare_expanded.py
lake build
nf=.lake/build/bin/nutriform
"$nf" claims reliability expanded
"$nf" claims reliability survival
"$nf" claims reliability selection
python3 -B scripts/selection_audit.py
python3 -B scripts/expanded_report.py
PYTHONPATH=scripts python3 -B -m unittest test_expanded test_expanded_sources test_selection_audit test_reconcile_sources test_physiology_audit
```

These calculations have numerical regression tests. No new formal error bound or clinical decision rule was established.
