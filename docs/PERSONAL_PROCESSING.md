# Glucose response to specific preparation changes

`nutriform personal processing` prints a CSV of matched preparation comparisons and excluded-study checks. A scenario takes a response to the reference preparation from the same person, then estimates their response to the alternative under the source conditions. The estimate uses a shared study effect. The available matched fruit crossover contains one visit per person for each preparation, so it cannot identify a person's stable sensitivity to blending.

```sh
lake exe nutriform personal processing
lake exe nutriform personal processing whole-to-blended-mixed-fruit 12
lake exe nutriform personal processing fresh-to-reheated-white-rice 140
lake exe nutriform personal processing coarse-to-fine-cooked-wheat-porridge 330
lake exe nutriform personal processing whole-to-juiced-apple-peak 120
```

The example reference inputs are illustrative. Match the CSV endpoint, preparation, dose, and experimental context when choosing a reference response. `cohort_ratio` rows apply a ratio of published cohort means and have blank `low` and `high` fields. The studies give too little information to estimate individual prediction intervals from those aggregates.

## Paired CGM forecast

Hutchins and colleagues tested 15 healthy adults in a randomized crossover. The WHOLE and BLEND visits each provided 50 g carbohydrate and 5 g fiber from the same combination of apples, mango, banana, orange, and passion fruit. The whole fruit was served with added water. The average time to consume it was seven minutes versus four minutes for the blended preparation. The matched contrast therefore includes changes in how the fruit was consumed. [Trial methods and Table 1](https://doi.org/10.1016/j.ajcnut.2025.02.024), [participant workbook, CC BY 4.0](https://doi.org/10.17632/3m82byt9s3.1).

The replay uses the 0–120 minute CGM trace on the workbook's five-minute grid. It subtracts the time-zero CGM reading, integrates the signed increment by trapezoids, divides by 120 minutes, and converts mmol/L to mg/dL. The trapezoid spans the one missing interior reading. This analysis defines its own signed mean endpoint. The published iAUC, which uses a sparser sampling grid, and the general NutriForm meal forecast against the preceding 30-minute baseline are different endpoints.

Mean observed response was 11.54 mg/dL whole and 14.06 mg/dL blended. The scenario adds the mean paired difference of 2.51 mg/dL to an individual's measured whole-fruit response within the study reference range of approximately −3.15 to 34.91 mg/dL. For the example reference of 12 mg/dL, the projected response is 14.51 mg/dL and the empirical residual range is 8.88 to 21.43 mg/dL. The range uses the nearest-rank 10th and 90th percentiles of held-person errors while treating the input response as known. Its coverage in new studies is unknown.

Each held-person evaluation estimates the offset using the other 14 participants and sees the held person's whole-fruit response before predicting their blended response. The unchanged reference scored **4.24 mg/dL MAE** and **5.76 mg/dL RMSE**. The estimated offset scored **4.60 mg/dL MAE** and **5.55 mg/dL RMSE**. The gain depends on the error metric, and this result covers one recipe and one study. The direction of the preparation contrast can differ by recipe, measurement method, and endpoint.

The optional replay requires Python and `openpyxl`. It checks the source workbook's checksum and emits aggregate values. The exported TSV holds one paired response per row under the ignored `data/build/personal-processing/` directory. The Lean calibration recomputes the offset, leave-one-person-out errors, and empirical range from these pairs and checks them against the frozen aggregates used offline.

```sh
python3 scripts/prepare_personal_processing.py --export-pairs
lake exe nutriform personal processing calibrate
```

## Excluded-study comparisons

These checks apply the source alternative/reference mean ratio to the excluded study's reported reference mean. The source and target use the same endpoint, with recipe, protocol, and population differences described below. An absolute error here is an error on one cohort mean in that endpoint's units.

| Transfer | Endpoint | Excluded reference → observed alternative | Forecast | Absolute error, unchanged → forecast |
| --- | --- | ---: | ---: | ---: |
| Hutchins → Redfern, mixed fruit blending | Capillary glucose 0–120 min GI | 66.2 → 32.7 | 64.06 | 33.50 → 31.36 GI points |
| Sonia → Lu, rice cooling and reheating | Capillary glucose 0–120 min iAUC | 94.9 → 83.5 | 78.04 | 11.40 → 5.46 mmol·min/L |
| Elbalshy → Mete, coarse vs fine wheat milling | Capillary glucose 0–180 min iAUC | 259 → 282 | 375.51 | 23.00 → 93.51 mmol·min/L |

- **Mixed fruit.** Recalculate arithmetic mean GI in Hutchins by the positive capillary area relative to each person's glucose control using the paper's seven iAUC time points. Whole and blended give 56.52 and 54.70. Redfern used 25 g sugar, a different mixture of six fruits, and frozen/thawed preparations. Its 19-person mixed fruit arm is the excluded study contrast. Its separate nine-person mango arm gave mean GI 31.1 whole and 37.6 blended. This direction difference and the large mixed-fruit prediction error limit transfer. [Hutchins methods](https://doi.org/10.1016/j.ajcnut.2025.02.024), [Redfern results and Figure 2](https://doi.org/10.1038/nutd.2017.36).
- **Rice.** Sonia's 15 healthy participants ate equal portions of freshly cooked or cooled/reheated IR-64 white rice with an omelette, giving 152 and 125 mmol·min/L. Lu tested 28 healthy adults and the two arms here both used the same parboiled long-grain rice at 140 g. The direct parboiled comparison gave 94.9 versus 83.5 mmol·min/L, with no statistically significant pairwise difference. The fresh medium-grain white rice arm in Lu uses a different product and is excluded from this cooling-only contrast. [Sonia methods and results](https://apjcn.qdu.edu.cn/24_4_24.pdf), [Lu Table 1](https://doi.org/10.3390/nu9050475).
- **Wheat.** Elbalshy's 18 adults with type 2 diabetes ate 50 g available carbohydrate from a hot cooked coarse-kibbled or fine-milled wheat porridge, giving 369 and 535 mmol·min/L. Mete's 23 participants were mostly normoglycemic adults with risk factors for type 2 diabetes. The coarse stoneground and fine roller-milled breads each provided 50 g available carbohydrate. The products and populations differ, and the forecast overshot the excluded bread result. [Elbalshy Table 1](https://doi.org/10.1007/s00125-021-05400-y), [Mete Table 4](https://doi.org/10.3390/nu13082579).

## Other quantified preparation scenarios

| Comparison | Endpoint | Reference → alternative | Scope |
| --- | --- | ---: | --- |
| Coarse wheat porridge, uncooked → cooked | Capillary 0–180 min iAUC (mmol·min/L) | 94 → 369 | Matched coarse grain, 50 g available carbohydrate, 18 adults with type 2 diabetes. [Elbalshy Table 1](https://doi.org/10.1007/s00125-021-05400-y) |
| Structured → finely milled whole-grain assortment | CGM meal 0–180 min iAUC (mmol·min/L) | 423 → 466 | Free-living 14-day periods with oats, rice, and bread, 28 adults with type 2 diabetes completed both arms. [Åberg Table 3](https://doi.org/10.2337/dc20-0263) |
| Whole apple → 100% apple juice | Absolute plasma 0–120 min glucose maximum (mg/dL) | 121.3 → 121.2 | Carbohydrate matched at 24 g, 58 adults. The conference abstract reported no significant difference in peak or iAUC between treatments. The iAUC means were unavailable. [Guzman trial abstract](https://pmc.ncbi.nlm.nih.gov/articles/PMC7259041/) |

The audit leaves the Crummett apples-and-blackberries crossover outside the 120-minute transfer because it reports a 60-minute capillary iAUC. It leaves out the Hodges pasta crossover because its reported area is total glucose AUC, and the Reynolds bread report because it shares a trial registration with Elbalshy. Each listed preparation change has an experimentally specified comparator. Food purchase records without preparation information cannot establish those contrasts. [Crummett Table 1](https://doi.org/10.3390/nu14214565), [Hodges results](https://doi.org/10.3390/foods9010023), [Reynolds trial registration](https://doi.org/10.2337/dc19-1466).
