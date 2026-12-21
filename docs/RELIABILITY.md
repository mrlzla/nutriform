# Which findings survive unreliable study inputs?

[Expanded 56-cohort analysis](EXPANDED.md) · [Download the interactive explorer](https://raw.githubusercontent.com/mrlzla/nutriform/main/docs/expanded.html) · [Source checks](SOURCE_GATE.md)

**The most stable directions in this catalog concern three specific comparisons.** The selected diet and activity programs had lower diabetes incidence, the selected plant-based meat substitutes had lower LDL-C than animal meat, and weight change at 12 months favored low carbohydrate in the three selected low-fat comparisons. All three directions passed through the 15% reversal scenario and narrowly missed at 20%. Their clinical implications differ substantially.

[Download the offline explorer](https://raw.githubusercontent.com/mrlzla/nutriform/main/docs/reliability.html) · [Frozen analysis plan](RELIABILITY_PLAN.md) · [Study inventory](EVIDENCE_INVENTORY.md) · [Original seven answers](CLAIMS.md)

## Two separate questions

1. **Would a conclusion keep its direction?** After scoring the forecasts, reverse each cohort's treatment and comparator independently with probability p. Count a tie as losing the original majority. Require at least 90% retention, agreement between the fixed cautious forecast and every excluded point estimate, and a stable majority after dropping any one cohort. The threshold is an analyst choice recorded before running this benchmark.
2. **Would a robust fit predict new studies better?** Fit only to 13 source cohorts and score the same 14 excluded studies as the earlier comparison. Keep the excluded results unchanged. Test the original inputs, simulated comparator errors, and large positive or negative errors. The model's probability of a high-variance input is a scenario parameter. No study is accused of reporting an error.

These are retrospective tests using published aggregates and existing splits. The scenarios do not estimate the percentage of unreliable papers. A reversal probability of 20% can produce zero, one or several reversals. It does not force exactly one in five reports to be wrong.

## The seven original questions

Percentages in the table are probabilities of keeping the original strict majority under comparator reversals. Bold results pass the complete rule. Direction counts use one point estimate per cohort. The 27 estimates come from 11 families covering narrower endpoints than the original questions.

| Question and direction in the selected studies | Cohorts | 5% | 10% | 15% | 20% |
|---|---:|---:|---:|---:|---:|
| 1. Glucose vs fructose, fasting insulin | 2 | Tie at baseline | — | — | — |
| 1. Insulin sensitivity change lower with saturated vs monounsaturated fat | 2 | **90.25%** | 81% | 72.25% | 64% |
| 1. Lower diabetes incidence with combined diet and activity programs | 3 | **99.28%** | **97.20%** | **93.93%** | 89.60% |
| 1. Smaller glucose area with walking breaks vs sitting | 2 | **90.25%** | 81% | 72.25% | 64% |
| 1. Short sleep vs normal sleep, liver glucose production | 2 | Tie at baseline | — | — | — |
| 2. Modified fat vs usual diet, coronary death | 2 | Tie at baseline | — | — | — |
| 3. More day-one sunburn on the SPF 50+ side vs SPF 100+ | 2 | **90.25%** | 81% | 72.25% | 64% |
| 4. Lower LDL-C with plant alternatives vs animal meat | 3 | **99.28%** | **97.20%** | **93.93%** | 89.60% |
| 5. Lower LDL-C change with specific vegan diets | 4 | **98.60%** | **94.77%** | 89.05% | 81.92% |
| 6. Greater 12-month weight loss on low-carb vs low-fat diets | 3 | **99.28%** | **97.20%** | **93.93%** | 89.60% |
| 7. Higher LDL-C on very-low-carb diets high in saturated fat | 2 | **90.25%** | 81% | 72.25% | 64% |
| **Number passing** | | **8** | **4** | **3** | **0** |

[Lean decisions](reliability-directions.csv) · [Exact vote probabilities and omission tests](direction-stress.csv) · [Independent replay](DIRECTION_STRESS.md)

**Why the repeated percentages?** With unanimous signs and the same reversal probability, only the number of votes matters. A three-cohort majority survives one reversal. With four cohorts, two reversals produce a tie, which counts as a loss. At 20% the vegan comparison has 81.92% retention, 15.36% tie probability and only 2.72% reversal probability. An even number of cohorts can score lower under this tie rule. The 89.60% results would pass an 89% threshold. These figures measure sensitivity of directions and convey neither clinical importance nor statistical confidence.

### Scope and uncertainty

* **Insulin resistance.** The [DPP](https://pubmed.ncbi.nlm.nih.gov/11832527/) and [Da Qing](https://pubmed.ncbi.nlm.nih.gov/7796655/) are bundled interventions in at-risk groups. Their incidence results do not isolate sugar, fat, exercise or any specific causal pathway. The catalog lacks matching intervals for all three crude rate ratios. The conflicting sugar and sleep comparisons differ in dose or duration.
* **Cardiovascular outcomes.** The two coronary death estimates concern different intervention packages. They cannot invalidate the [combined-event review](https://www.cochrane.org/evidence/CD011737_effect-cutting-down-saturated-fat-we-eat-our-risk-heart-disease). That review was excluded from the vote because it addresses a different endpoint and may overlap individual trials. No sunflower oil, oil processing or lifetime hazard conclusion receives a pass.
* **Sunlight.** The comparison concerns two sunscreen formulations and short-term sunburn. It does not test optimal sun exposure, SPF versus no sunscreen or cancer prevention.
* **Meat and plant diets.** Two of the three substitution contrasts have entered intervals excluding zero. The [Toh study](https://pubmed.ncbi.nlm.nih.gov/38599522/) contributes the direction of a small difference calculated from rounded means, with an inconclusive interaction test. Three of the four vegan LDL-C intervals exclude zero. Longer-term disease outcomes and overall diet quality remain separate.
* **Macronutrients.** Only one of the three weight intervals excludes zero. The [DIETFITS](https://pubmed.ncbi.nlm.nih.gov/29466592/) estimate was 0.7 kg with a 95% interval from −0.2 to 1.6 kg for low-fat minus low-carb weight change. A stable sign cannot identify an optimal macronutrient ratio.
* **Keto.** Both entered LDL-C contrasts have intervals above zero, yet one reversal erases the majority. These particular diets were high in saturated fat. The analysis does not measure long-term safety, triglycerides, HbA1c or clinical events.

The [inventory](evidence-inventory.csv) retains all 53 records, including 26 outside these fits. Of the 27 used contrasts, 16 lack an entered interval for that exact estimate. The paper checks performed on other studies do not certify these records. The remaining questions, including orange juice versus HFCS and peaks independent of AUC, need compatible independent studies.

## Does robust calibration help?

**Keep the existing forecast as the default.** At the reference scale, the new robust fit never beat all three earlier alternatives on unchanged data in a family at any tested probability. It performed better in simulations with large input errors. These are findings about predictions on excluded cohorts, separate from the sign table.

| Assumed probability | Unchanged data | Reversed sources | Large errors | Unchanged data, better than prior cautious forecast | Unchanged data, better than all three earlier alternatives |
|---|---:|---:|---:|---:|---:|
| 5% | 4/11 | 5/11 | 7/11 | 4/11 | 0/11 |
| 10% | 4/11 | 5/11 | 8/11 | 4/11 | 0/11 |
| 15% | 4/11 | 5/11 | 8/11 | 5/11 | 0/11 |
| 20% | 4/11 | 6/11 | 8/11 | 4/11 | 0/11 |

The first three result columns count lower family mean absolute error against the same model with zero wide-component probability. The earlier alternatives are no change, the raw source average and the existing cautious forecast. Comparisons use a tolerance of 0.000001 in reported units. Scores average excluded cohorts equally inside a family and never combine units. In the 20% unchanged setting, the robust method beat the earlier cautious forecast on 5 of 14 individual exclusions and 11 of 27 secondary rotating exclusions. Rotations reuse the same data.

**What changes in practice?** At 20%, robust calibration increased mean absolute error for the diabetes incidence-rate ratios from 0.117 to 0.284 against the regular model. For the meat substitution comparison, the unchanged LDL-C error stayed at 1.46 mg/dL, while the expected error with simulated large input mistakes fell from 6.16 to 2.51 mg/dL. Robustness can discard real signal as well as dampen a bad input.

**Sensitivity to scale.** At 20%, halving and doubling the assumed fitting scale gave 4 and 5 wins against regular calibration on unchanged inputs, and 7 and 9 with gross errors. The number of unchanged wins against all three earlier alternatives ranged from zero to one. No scale was selected on these outcomes.

[Per-cohort predictions and fitted uncertainty](reliability-rows.csv) · [All family errors](reliability-stress.csv) · [Model](../NutriForm/Validation/ReliabilityFit.lean) · [Exclusion and scenario code](../NutriForm/Validation/Reliability.lean)

## Model and replay

Work on log ratios or raw differences. For a common family effect θ and scale s, use a zero-centred normal prior with SD s. Each source effect has mean θ and either SD s or SD 5s, with independent probability p of the wider component. Enumerate the assignments, integrate θ analytically, and weight the conditional means and variances by their marginal likelihoods. Forecast on the source scale by exponentiating the mean log effect for ratios. At p = 0 the fitted effect is the sum of working-scale observations divided by one plus the sample count. This differs from the older arithmetic shrinkage rule for ratios.

The model uses stipulated scales because one or two sources per fixed fit cannot identify sampling variance, between-study variation and reporting errors separately. The [plan](RELIABILITY_PLAN.md) gives the scale for each unit. A membership value in `source_wide` is conditional on this model. It is not a credibility rating. `working_sd` measures posterior uncertainty in θ on the working scale. It omits new-study variation.

For comparator errors, invert ratios and negate differences. In a separate scenario, add or subtract five reference scales with equal probability conditional on an error. Refit every method on each altered source configuration and average absolute error with its scenario probability. This is a numerical stress test. Some large shifts may be physiologically unrealistic. The simulations assume independent errors, with no modelling of selection bias or coordinated errors across papers.

Run from the repository root on the build server. No participant files or downloads are required for these checks.

```sh
lake build
nf=.lake/build/bin/nutriform
"$nf" claims reliability directions
"$nf" claims reliability rows
"$nf" claims reliability stress
python3 -B scripts/evidence_inventory.py --check
python3 -B scripts/reliability_report.py
PYTHONPATH=scripts python3 -B -m unittest test_evidence_inventory test_direction_stress test_reliability
```

The [independent tests](../scripts/test_reliability.py) reconstruct the posterior via covariance matrices, check every released forecast and expected loss, verify exact direction probabilities against an independent enumeration, and reproduce the offline explorer. Numerical tests cover the floating-point mixture. Its rounding error has no formal certificate.
