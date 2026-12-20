# How sensitive are the findings to reporting errors?

[Evidence reliability and robust calibration](RELIABILITY.md) · [Study inventory](EVIDENCE_INVENTORY.md) · [Comparator reversals](DIRECTION_STRESS.md)

**Nine of 11 study families in the fixed comparison depend on one calibration cohort each.** This makes it important to check the source, treatment order and units. Error frequencies below are hypothetical. Neither exercise estimates how many papers are wrong.

[Internal consistency findings](PAPER_CONSISTENCY.md) · [Study comparison design](CLAIMS.md) · [Reproducible simulation](../scripts/paper_stress.py)

## What would we notice inside a table?

We resampled participant pairs with replacement from the [Edinburgh data](https://researchdata.bath.ac.uk/672/), keeping each arm's original size. Each of 10,000 synthetic summary rows randomly selects one of nine arm and marker combinations (glucose, insulin or NEFA). We calculated pre, post, change and a conventional paired t interval, then rounded to the paper's precision. A fixed seed of 20261220 makes the experiment repeatable. Only aggregates are exported.

We altered exactly 500 or 1,000 rows. In the first two scenarios we selected one of the five cells uniformly and added or subtracted either one or ten last-place units. For a glucose result printed to two decimals that means ±0.01 or ±0.10 mmol/L. In the third we multiplied the whole row by ten before rounding without changing the declared unit.

| Symmetric intervals, arithmetic and midpoint checks | 5% altered, 500 rows | 10% altered, 1,000 rows |
|---|---:|---:|
| One last-place unit detected | 57 | 113 |
| Ten last-place units detected | 500 | 1,000 |
| Whole row scaled by ten detected | 0 | 0 |
| Unaltered rows flagged per scenario | 0 / 9,500 | 0 / 9,000 |

The basic screen checks the change, endpoint order and estimate containment with rounding. The additional midpoint check assumes a symmetric interval. Perfect detection of large isolated shifts follows from the construction and thresholds. A consistent unit error needs an independent reference such as the source workbook. These detection rates apply only to this experiment.

**False alarms depend on assumptions.** For a geometry stress test we shifted both interval limits by one eighth of the interval width before rounding, keeping the estimate inside. This models asymmetry and makes no statistical coverage claim. Imposing symmetry then flagged 8,393 of 9,000 unaltered rows in the 10% scenario. The basic screen flagged zero. Treat asymmetry as a question for the methods section. [All counts](paper-injections.csv)

## Would a calibration mistake matter?

We replayed the [Lean study comparisons](claim-holdouts.csv) from printed source estimates. In each family the cautious forecast adds one null observation to the source mean. Each of 13 calibration cohorts independently has probability p of being entered in reverse treatment order. Differences change sign and ratios invert. We kept the 14 excluded cohort results fixed. We evaluated all 8,192 possible reversal patterns, weighting a pattern with k reversals by pᵏ(1−p)¹³⁻ᵏ. No forecasts used excluded outcomes for training.

| Hypothetical p per calibration cohort | Probability any forecast changes direction | Expected changed directions out of 14 | Expected directional matches out of 14 | Probability of losing at least one original family win |
|---|---:|---:|---:|---:|
| 0% | 0% | 0 | 11 | 0% |
| 5% | 43.1% | 0.7 | 10.6 | 14.3% |
| 10% | 68.6% | 1.4 | 10.2 | 27.1% |

A win means lower family mean absolute error than both the unmodified training average and the no-difference rule. The original winners were fat type, sunscreen and meat substitutions. These diagnostics concern the 11 fixed forecast families. They do not measure changes in all seven narrative answers. Comparator reversal is deliberately severe. Smaller transcription errors, selective reporting, correlated errors, bias in excluded studies and uncertainty in effect sizes require separate scenarios. [Exact weighted results](paper-reversals.csv)

## Where should we look first?

Three [excluded point estimates](paper-transfer.csv) lie on the opposite side of the null from the forecast. They concern fasting insulin after sugar exposure, hepatic glucose production after restricted sleep, and coronary mortality after dietary fat modification. Compare dose, time window, population, outcome definitions, treatment and sampling uncertainty before attempting to combine them. An opposite sign alone cannot distinguish imprecision, different true effects, a weak model or reporting error.

## Reproduce

Run `python3 -B scripts/paper_stress.py` for the public calibration analysis. Add `--paired` for the synthetic table experiment on the prepared host. Generated results go under `data/build/`. The [automated tests](../scripts/test_paper_stress.py) compare the vectorized checks against rational arithmetic, the baseline against the recorded Lean exports, the reversal probabilities against independent formulas and the prepared simulation against archived counts. No altered observations enter any fit.
