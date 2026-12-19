# Early measurements and later clamp M after surgery

Calibrating early clamp M improved held-out forecasts over copying the two-week value at 12, 24 and 52 weeks after surgery. Adding two-week changes in fasting NEFA and insulin yielded a small improvement at 52 weeks in the full sample, and higher error at all three horizons when one near-zero baseline M was excluded.

## Evaluation

Gancheva et al. measured whole-body insulin sensitivity as clamp M before metabolic surgery and 2, 12, 24 and 52 weeks afterward. Figure 1 source data contain 122 observed clamps at weeks 12–52 from 44 people. Baseline M was available for 121, enabling a separate baseline-only evaluation. Both early clamps and both fasting marker changes were available for 100. Late clamp measurements provide targets for the corresponding horizon, and the forecast features use measurements through week 2. [Primary study and source data](https://doi.org/10.1038/s41467-019-12081-0), [Target and predictor coverage](surgery-ir-coverage.csv)

Each horizon fits a separate ridge regression of the target-to-anchor log M ratio with mean squared error, slope penalty 0.1 and a free intercept. Baseline-only and week-2-only calibrations use their respective log M levels. The prior-M model uses log week-2 M and the baseline-to-week-2 log M change. Marker models add baseline-to-week-2 log changes in fasting NEFA, fasting insulin, or both. Each prediction excludes the target participant from calibration. Within each sample and horizon, all model comparisons use the same held-out observations. The main sample retains all positive M. The sensitivity requires all three M values above 0.01 and excludes one person with baseline M 0.001.

| Sample | Week | People | Copy week-2 M | Calibrated week-2 M | Calibrated prior M | Prior M + NEFA and insulin changes |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Week-2 complete | 12 | 34 | 1.286 | 0.955 | 1.045 | 1.083 |
| Week-2 complete | 24 | 33 | 2.182 | 1.357 | 1.409 | 1.445 |
| Week-2 complete | 52 | 33 | 3.258 | 1.487 | 1.574 | 1.546 |
| M above 0.01 | 12 | 33 | 1.208 | 0.918 | 0.885 | 0.922 |
| M above 0.01 | 24 | 32 | 2.190 | 1.385 | 1.353 | 1.372 |
| M above 0.01 | 52 | 32 | 3.229 | 1.443 | 1.410 | 1.497 |

Errors are MAE on the workbook's clamp M scale. At 52 weeks, adding both fasting marker changes reduced MAE by 0.028 in the full matched sample and raised it by 0.087 in the sensitivity. The baseline-only model used the available baseline clamps to achieve MAEs of 1.138, 1.217 and 1.540 versus 1.389, 2.071 and 2.921 from copying baseline at weeks 12, 24 and 52 respectively. Comparisons among models using different early-visit availability belong in the matched week-2 sample. All estimates describe participant holdout within this surgery cohort. [Forecast results and single-marker ablations](surgery-ir.csv)

Among the seven participants per horizon with complete early membrane DAG 18:1/18:1 and lipid-droplet ceramide 18:0, adding both changes to prior M reduced 12-week MAE from 1.504 to 1.307 and raised 52-week MAE from 2.020 to 3.065. The six-person sensitivity showed the same directions at both horizons. The lipid subset is exploratory.

## Reproduction

Run `python scripts/prepare_surgery_ir.py` with openpyxl installed. Add `--offline` to reuse the verified source workbook. `NutriForm.Validation.SurgeryIR.run` reads the ignored visit data in `data/build/surgery-ir/` and writes the two aggregate CSVs.
