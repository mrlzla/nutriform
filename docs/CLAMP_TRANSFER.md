# Fasting markers and measured clamp glucose infusion

This analysis asks how well fasting glucose and fasting insulin predict the glucose infusion rate (GIR) measured during a hyperinsulinemic–euglycemic clamp in an excluded study. GIR is a continuous physiological endpoint in mg glucose per kg body weight per minute. A lower GIR under a fixed clamp protocol indicates a lower insulin-stimulated capacity to dispose of glucose, subject to residual endogenous glucose production and the achieved insulin and glucose concentrations. The studies differ in these conditions, so the endpoint remains protocol-specific. The analysis does not estimate a diagnostic cutoff or determine whether the fasting markers identify a person's hepatic or peripheral insulin resistance. [Endotext clamp methods](https://www.ncbi.nlm.nih.gov/books/NBK278954/)

## Sources and measurement

| Study held out | Included visits | Fasting measurements | Clamp outcome and protocol |
| --- | ---: | --- | --- |
| Ohashi et al. (2015), Kobe | 121 | Glucose (mg/dL) and immunoreactive insulin (µU/mL) at time zero before either clamp. Supplementary Table 6, `C-PG(0)` and `C-IRI(0)`. | Published `GIR` from the last 30 minutes of a 120-minute euglycemic phase. Insulin at 40 mU/m²/min, euglycemic target 90 mg/dL or the participant's lower fasting glucose in eligible groups. This phase followed a 90-minute hyperglycemic clamp and a 10-minute interval. |
| Nicolaisen et al. (2025), Copenhagen | 11 | Plasma glucose and insulin at clamp time zero, after the 120-minute fasting tracer baseline. Extended Data Figure 4 panels e/f and g/h, habitual higher-protein diet visit. | Published last-60-minute GIR, Figure 4e/f, habitual higher-protein diet visit. The 120-minute clamp used a 9 mU/kg insulin bolus followed by 1.0 mU/kg/min and used the individual's fasting glucose target. |

- Ohashi retained all 121 rows with complete observed measurements, including eight flagged as outliers by the authors' fitted dynamic model. The first clamp was hyperglycemic. The analysis uses the GIR declared for the second, hyperinsulinemic–euglycemic phase. The dataset includes end-phase serum insulin and plasma glucose. The study did not report a tracer measurement of endogenous glucose production for this endpoint. [Ohashi et al.](https://doi.org/10.1371/journal.pone.0143880) · [Supplementary Table 6](https://doi.org/10.1371/journal.pone.0143880.s010)
- Nicolaisen retained a single visit per man, after the habitual higher-protein diet. This gives five visits from study 2 and six from study 3. Measurements from the preceding protein-restriction visit do not enter the analysis. The labeled-glucose experiment recorded hepatic glucose production separately in Figure 4g/h. One study 3 participant lacked the tracer measurement and had observed GIR. Insulin was measured at 90 and 120 minutes, and this analysis uses their average for descriptive reporting. Glucose is converted from mmol/L to mg/dL using the conventional factor 18 to match the HOMA1-IR denominator of 405. [Nicolaisen et al.](https://doi.org/10.1038/s42255-025-01236-7) · [Figure 4 source data](https://pmc-oa-opendata.s3.amazonaws.com/PMC11946896.1/42255_2025_1236_MOESM4_ESM.xlsx) · [Extended Data Figure 4 source data](https://pmc-oa-opendata.s3.amazonaws.com/PMC11946896.1/42255_2025_1236_MOESM8_ESM.xlsx)

Kobe enrolled adults spanning normal and impaired glucose tolerance and type 2 diabetes. Copenhagen recruited healthy lean men and ran dietary interventions. These are separately recruited cohorts. Published source workbooks do not include common participant identifiers. Both Copenhagen substudies stay together when the entire research program is held out.

### Copenhagen linkage

The Copenhagen fasting glucose, fasting insulin and GIR panels represent each person's time series in the same-sized diet and protocol blocks, with five or six adjacent columns per block. The pointer between workbook panels is the column position within its block. Published IDs are absent. The extractor checks the block labels, time points, cohort sizes and agreement of the GIR summary with its 15-minute trace. This validates ordering inside the GIR panel. The alignment across workbooks remains an assumption, so all Copenhagen-dependent estimates are exploratory. [Nicolaisen Fig. 4 and Extended Data Fig. 4](https://pmc.ncbi.nlm.nih.gov/articles/PMC11946896/)

The linkage sensitivity retains each fasting glucose–insulin pair and permutes the observed GIR labels independently within the five- and six-person Copenhagen strata. For each frozen model trained on Kobe, the best and worst target MAE cover every possible GIR assignment within the two strata. The reported rank upper-tail fraction is the proportion of the 86,400 assignments yielding Spearman correlation at least as large as the positional match. The constant predictor has no rank correlation. Its MAE does not depend on order. This calculation measures dependence on the GIR alignment, conditional on the published fasting panels sharing participant order. It does not validate the assignment or account for sampling uncertainty. When Copenhagen is used for training, its fixed positional linkage is an input to the fit.

## Evaluation and results

For each direction, only the training study contributes to the fitted coefficients. The baselines use the training mean, log fasting glucose, log fasting insulin, or log HOMA1-IR. The final model fits separate coefficients for log fasting glucose and log fasting insulin. Each fit predicts GIR on its original scale, with a free intercept and fixed ridge penalty of 0.01 on each slope. The test compares MAE, RMSE, signed bias (predicted minus observed), and Spearman rank correlation. The companion sensitivity excludes Ohashi visits with a final clamp glucose outside 70–110 mg/dL in either train or test. This interval is an analysis choice for detecting marked departures from the clamp target. It is not a physiological cutoff for insulin resistance.

| Training → held out | Training mean MAE | Glucose MAE | Insulin MAE | HOMA1-IR MAE | Separate coefficients MAE |
| --- | ---: | ---: | ---: | ---: | ---: |
| Ohashi → Nicolaisen | 2.671 | 2.583 | 2.926 | 2.954 | 2.801 |
| Nicolaisen → Ohashi | 3.046 | 3.008 | 3.070 | 3.110 | 2.912 |

Fasting HOMA1-IR gave higher MAE than the training mean in both directions. Its Spearman correlations were −0.282 and −0.358 and remained negative after the late-glucose restriction. In the first direction, the HOMA1-IR MAE ranged from 2.954 to 3.185 across Copenhagen GIR assignments, all above the training-mean MAE of 2.671. The separate-coefficient model improved MAE in the Kobe test, conditional on the exploratory Copenhagen training linkage. It raised MAE in Copenhagen. Absolute errors include between-study offsets because outcome calibration uses the training study alone. Mean GIR was 8.398 vs. 5.800 mg/kg/min and mean late insulin was 113.8 vs. 64.3 µU/mL in Kobe vs. Copenhagen. End-phase glucose was outside 70–110 mg/dL for 17 of the 121 Kobe visits. The two protocols and populations limit interpretation of raw GIR transfer. [Results](clamp-transfer.csv) · [Protocol diagnostics](clamp-transfer-diagnostics.csv)

## Reproduction

Run from the `nutriform` directory after loading the repository's Lean environment. Add `--offline` to use the verified workbooks from an earlier download.

```sh
uv run scripts/prepare_clamp_ir.py
lake build NutriForm.Validation.ClampTransfer
cat >/tmp/nutriform-clamp-transfer.lean <<'LEAN'
import NutriForm.Validation.ClampTransfer
def main : IO UInt32 := NutriForm.Validation.ClampTransfer.run
LEAN
lake env lean --run /tmp/nutriform-clamp-transfer.lean
```

The extractor checks all three source files against pinned SHA-256 digests, verifies the source layout and writes paired measurements to the ignored `data/build/clamp-ir/participants.tsv`. The Lean runner reads that table and writes aggregate CSVs in `docs/`.
