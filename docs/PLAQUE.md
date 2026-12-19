# Coronary plaque progression and regression

`NutriForm.Insulin.Plaque` models the change in percent atheroma volume (PAV) of a coronary artery segment measured by serial intravascular ultrasound (IVUS). PAV is 100 times the summed plaque-plus-media cross-sectional area divided by the summed external elastic membrane area. Change is in percentage points of PAV. The underlying biology involves retention of ApoB-containing lipoproteins in the arterial wall. This calibration uses achieved LDL cholesterol (LDL-C), a measure of cholesterol mass. For ApoB exposure, use measured ApoB in the cumulative exposure model. [Experimental arterial retention study](https://www.nature.com/articles/nature00804)

A step holds LDL-C constant and adds `years × LDL-C` to accumulated exposure in mg/dL-years. The step adds `slope × exposure − backgroundLoss × years` to the current PAV and bounds the result to [0, 100]. `NutriForm.Validation.Plaque.forecast` requires starting PAV, a nonnegative background loss in PAV percentage points per year, and a list of periods with nonnegative duration and LDL-C. Treat the background loss as a scenario assumption. The trials below identify a contrast slope under shared background loss and do not estimate the background loss itself. Saturation is applied each step and is outside the trial contrast fit. The fitted slope applies to comparisons over approximately one to two years in these treatment settings. Extending the absolute trajectory over decades would require independent longitudinal evidence.

The [serial coronary imaging analysis](SERIAL_PLAQUE.md) tests baseline and on-treatment ApoB alongside LDL-C, including plaque burden, fibrous cap thickness and lipid content.

## Source data

All rows compare the reported change in PAV in the active arm with the comparator arm. Changes are subtracted active minus comparator. Trials reporting a directly estimated treatment contrast use that value. Imaging and lipid timing may differ. The calculation uses mean achieved LDL-C for each arm and the planned imaging window. The programs use exact rational arithmetic.

| Role | Trial | Imaging follow-up | Comparator / active LDL-C (mg/dL) | Comparator / active PAV change (pp) | Observed contrast (pp) |
| --- | --- | ---: | ---: | ---: | ---: |
| Fit | [REVERSAL](https://jamanetwork.com/journals/jama/fullarticle/198311) | 18 months | 110 / 79 | +1.9 / +0.6 | −1.30 |
| Fit | [SATURN](https://www.nejm.org/doi/full/10.1056/NEJMoa1110874) | 104 weeks | 70.2 / 62.6 | −0.99 / −1.22 | −0.23 |
| Fit | [GLAGOV](https://jamanetwork.com/journals/jama/fullarticle/2584184) | 78 weeks | 93.0 / 36.6 | +0.05 / −0.95 | −1.00 |
| Excluded | [PACMAN-AMI](https://pmc.ncbi.nlm.nih.gov/articles/PMC8978048/) | 52 weeks | 74.4 / 23.6 | −0.92 / −2.13 | −1.21 |
| Excluded | [HUYGENS](https://www.sciencedirect.com/science/article/pii/S1936878X22001437) | 50 weeks | 87.2 / 28.1 | −0.61 / −2.29 | −1.68 |

REVERSAL Table 3 gives mean changes for the secondary PAV endpoint. The primary endpoint was relative change in total atheroma volume. SATURN Tables 2 and 3 give time-weighted least-squares mean LDL-C and median PAV changes. GLAGOV gives time-weighted mean LDL-C and least-squares PAV changes. PACMAN-AMI Tables 2 and 3 give week-52 as-treated LDL-C means and modeled PAV changes of imaged nonculprit arteries. HUYGENS Tables 2 and 7 give week-50 LDL-C means among patients who received study drug and exploratory PAV estimates from the subset of 79 patients with matched IVUS. Its protocol used a week 48–52 imaging window centered at week 50. For REVERSAL, PACMAN-AMI and HUYGENS, achieved LDL-C serves as a proxy for the time-weighted LDL-C. ASTEROID used a single treatment arm and supplies no paired contrast for this fit. [ASTEROID primary report](https://pubmed.ncbi.nlm.nih.gov/16533939/)

## Fit and excluded-study predictions

The model fits one slope through the origin by least squares over the three coronary-disease treatment contrasts. Each study contributes one residual. Larger LDL-C separations have greater leverage on this fit. The predictor is follow-up years multiplied by the active-minus-comparator LDL-C difference. The fitted slope is 0.01555 PAV percentage points per mg/dL-year. The baseline uses the training median contrast of −1.00 pp, the constant that minimizes training mean absolute error. The sensitivity intervals span the full-training prediction and the three predictions from leaving out each training trial in turn. They measure leverage and do not provide statistical coverage.

| Study | Observed (pp) | Baseline (pp) | Prediction (pp) | Sensitivity (pp) |
| --- | ---: | ---: | ---: | ---: |
| REVERSAL | −1.300 | −1.000 | −0.723 | [−1.242, −0.554] |
| SATURN | −0.230 | −1.000 | −0.236 | [−0.406, −0.181] |
| GLAGOV | −1.000 | −1.000 | −1.316 | [−2.260, −1.009] |
| PACMAN-AMI | −1.210 | −1.000 | −0.790 | [−1.357, −0.606] |
| HUYGENS | −1.680 | −1.000 | −0.884 | [−1.518, −0.678] |

Training MAE is 0.300 pp for the model and 0.357 pp for the baseline. Excluded-study MAE is 0.608 pp for the model and 0.445 pp for the baseline. The model predicts more regression in the active arm in both excluded trials and underestimates the between-arm difference in both. The excluded studies test transfer to acute-MI populations. They also differ from the training studies in imaging, baseline characteristics and lipid timing. The benchmark uses published aggregate summaries and the split was assembled retrospectively.

Treatment was randomized within each study. Achieved LDL-C is a post-randomization arm summary. Background treatment, other lipid fractions, inflammation and the immediate post-MI setting may contribute to PAV change. The fit cannot isolate the effect of LDL-C independently of these factors, translate food intake into clinical plaque change or predict clinical events.
