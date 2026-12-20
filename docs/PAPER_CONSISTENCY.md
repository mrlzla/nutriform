# Which published numbers can be true together?

The [audit script](../scripts/paper_consistency.py) screens structured tables for internal inconsistencies. A conflict names the assumptions and cells to investigate. It does not identify a faulty author, establish why a mismatch occurred or justify discarding a whole paper. The two examples were selected for investigation. They cannot estimate how often papers contain errors.

[Stress tests with 5% and 10% hypothetical errors](PAPER_STRESS.md) cover detection, false alarms and the effect on excluded-study forecasts.

## Edinburgh exercise study

The [numeric extract](../data/curated/studies/edinburgh-table2.tsv) follows [Edinburgh et al., Table 2](https://academic.oup.com/jcem/article/105/3/660/5599745), training study. The index is recorded without assuming its identity. Each printed number stands for a closed interval of half a last digit on either side. The [24 row checks](paper-within.csv) use exact rational arithmetic before display rounding.

* All 24 reported changes are compatible with post minus pre at the printed precision, assuming the same participants.
* Control insulin changes by −14 pmol/L. The printed 95% interval of −7 to +8 excludes that estimate even allowing for rounding. A conventional symmetric interval could not do that.
* The carbohydrate-before-exercise NEFA and triglyceride intervals also fail the midpoint check. They contain their estimates. This check is conditional on a symmetric interval on the reported scale. Resampling, transformations or a different estimand may explain asymmetry.
* A [separate replay](paper-paired.csv) uses the [released workbook](https://researchdata.bath.ac.uk/672/) and conventional paired Student t intervals for nine changes. The nine control participants give an insulin change of −13.79 pmol/L with a paired interval of −65.82 to +38.23. This is a sensitivity calculation. The published method may differ. Both intervals include zero. No replacement interval enters the fitted model.

### Can the index be standard HOMA1-IR?

For the same n participants, mean glucose times mean insulin differs from the mean of their products by a covariance term. Cauchy–Schwarz bounds the lowest possible mean product by mean(G) × mean(I) − (n−1)/n × SD(G) × SD(I), using sample SDs. We round both means down and both SDs up within their printing intervals. Divide by the larger of the two insulin conversion factors considered (6 or 6.945 pmol/L per µU/mL), then by 22.5 for [HOMA1-IR](https://diabetesjournals.org/care/article/27/6/1487/22836/).

| Arm | Lowest compatible baseline bound | Printed index |
|---|---:|---:|
| Control | 2.9145 | 0.35 |
| Carbohydrate before exercise | 1.4429 | 0.37 |
| Exercise before carbohydrate | 1.5969 | 0.37 |

These values exclude ordinary HOMA1-IR under the matched-sample and unit assumptions. QUICKI fits all six pre/post means and SDs when using 18 mg/dL per mmol/L glucose and any tested insulin factor from 6.753 to 7.292 in steps of 0.001. The [replay test](../scripts/test_paper_consistency.py) checks this grid. The exact calculation behind the label remains unverified. Our mediation model computes HOMA1 from the released assays and does not use this index row.

## Wang two-week diet trial

[Table 2](https://doi.org/10.1371/journal.pone.0345338.t002) and [Supplementary Table 2](https://doi.org/10.1371/journal.pone.0345338.s003) supply pooled and group means. Reweight both ends of each group rounding interval by the reported sample sizes. Under the same sample, unit and unadjusted arithmetic mean assumptions, the result must overlap the pooled rounding interval. The [12 comparisons](paper-pooled.csv) agree with the [existing Lean audit](CAUSAL_LIPIDS.md). Three fail, covering fasting insulin at both visits and follow-up HOMA-IR. The clearest is follow-up insulin. Both arms report 14.9 µU/mL while the pooled table reports 12.9. The engine already excludes both endpoints from this external test.

## Run locally

`python3 -B scripts/paper_consistency.py` rechecks both tables from the public extracts. Add `--paired` on a host with `make prepare-mediation` data. Outputs go to `data/build/`. The tests compare regenerated results with the archived CSVs. Only aggregates enter the archive. The digitized input tables still require human verification against the original documents.
