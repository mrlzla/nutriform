# Directional replication across the selected cohorts

Four narrow comparisons agreed across three or four cohorts and kept their strict majority after any one comparator reversal. Four others agreed across two cohorts and tied after one reversal. The remaining three families started with a one-to-one disagreement. The [claim ledger](CLAIMS.md#calibration-and-exclusion-ledger) identifies the studies and the assumptions behind each matched comparison.

| Original question | Family and observed contrast | Study votes | Minimum flips to lose majority | Preserve at 20% | Tie at 20% |
|---|---|---:|---:|---:|---:|
| 1. Insulin resistance | Sugar, fasting insulin on glucose vs fructose | 1 lower, 1 higher | — | — | 68% |
| 1. Insulin resistance | Fat type, insulin sensitivity change on saturated vs monounsaturated fat | 2 lower | 1 | 64% | 32% |
| 1. Insulin resistance | Lifestyle, diabetes incidence under diet and activity programs vs control | 3 lower | 2 | 89.60% | 0% |
| 1. Insulin resistance | Walking, glucose iAUC with walking breaks vs sitting | 2 lower | 1 | 64% | 32% |
| 1. Insulin resistance | Sleep, clamp glucose production after short vs normal sleep | 1 lower, 1 higher | — | — | 68% |
| 2. Cardiovascular outcomes | Heart, coronary death on modified fat diets vs usual diets | 1 lower, 1 higher | — | — | 68% |
| 3. Sunlight and sunscreen | SPF, excess day-one worse sunburn on the SPF 50+ side vs the SPF 100+ side | 2 higher | 1 | 64% | 32% |
| 4. Meat and replacements | Meat, LDL-C with plant alternatives vs animal meat | 3 lower | 2 | 89.60% | 0% |
| 5. Plant-based diets | Plants, LDL-C change with vegan vs comparison diets | 4 lower | 2 | 81.92% | 15.36% |
| 6. Macronutrient intake | Macros, 12-month weight change on low-fat vs low-carb diets | 3 higher | 2 | 89.60% | 0% |
| 7. Ketogenic diets | Keto, LDL-C on very-low-carb high-saturated-fat diets vs controls | 2 higher | 1 | 64% | 32% |

All eight unanimous directions survived every one-cohort omission. In the two-cohort families, each omission leaves a single observation. In the three tied families, omitting either study leaves that remaining study's direction, so the two omissions yield opposite answers. For vegan diets, two flips are enough to create a tie and three create the opposite majority. This accounts for the lower preservation probability with four unanimous cohorts than with three.

These are sign checks on the particular contrasts in the ledger. The lifestyle result applies to bundled diet and activity programs. The meat and vegan diet results concern LDL-C. The macro trials address 12-month weight change and cannot establish an optimal macronutrient mix. The SPF result applies to paired ratings for two formulations from trials with a shared sponsor. The high-saturated-fat keto contrast addresses LDL-C. The mixed coronary-death signs concern two historical diet packages.

## How to read the stress test

After the existing forecast scoring, the analysis takes one observed contrast per cohort from the rotation ledger and checks the fixed training and excluded labels against it. The vote combines the 13 training and 14 excluded cohorts within their respective families. It uses no predictions or fitted parameters. Each ratio votes relative to one and each difference relative to zero. A strict majority requires more than half of all cohorts to vote in the same direction. Null estimates count toward the total. The leave-one-cohort-out check deletes a single cohort and recomputes the vote.

A hypothetical comparator reversal inverts a ratio or negates a difference, which exchanges higher and lower votes. The analysis enumerates all flip masks within each family, with each unique cohort independently flipped at 0%, 5%, 10%, 15% or 20%. A mask with `k` flips among `n` cohorts has weight `p^k (1 - p)^(n - k)`. The [CSV](direction-stress.csv) includes exact higher, lower and tie probabilities at each rate. The preservation probability and minimum flips are blank for families with no starting majority.

The flip rates are stipulated scenarios. Their probabilities describe stability of this selected set of point estimates under those scenarios. The vote gives cohorts equal weight, disregards effect size and uncertainty intervals, and offers no statistical confidence level or prediction for a new study. Family-specific differences in populations, comparators and endpoints remain relevant. [Study-level contrasts](claim-holdouts.csv) · [Scope and evidence](CLAIMS.md)

To regenerate and verify the CSV from the repository root, run

```sh
python3 -B scripts/direction_stress.py > docs/direction-stress.csv
python3 -B -m unittest discover -s scripts -p test_direction_stress.py
```
