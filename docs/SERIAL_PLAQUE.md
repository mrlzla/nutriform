# Repeated ApoB, coronary plaque burden and composition

**Adding repeated ApoB to serial LDL-C failed to improve prediction consistently.** In two excluded drug trials the on-treatment ApoB value helped estimate average plaque change. Including both baseline and on-treatment ApoB erased that benefit. The result depended on the studies used for calibration. Baseline cap thickness gave little extra information about later plaque volume.

[Source rows](serial-plaque-inputs.csv) · [Held-out predictions](serial-plaque-predictions.csv) · [Lean model](../NutriForm/Validation/SerialPlaque.lean) · [Tests and splits](../NutriForm/CLI/SerialPlaque.lean)

See the [six arterial mechanisms and participant-level tests](ARTERY.md) for additional public imaging cohorts, lesion-level validation and tests of transfer across studies.

## What was predicted?

The unit of prediction is a **published arm or subgroup**. The principal comparison holds out every arm of HUYGENS and PACMAN-AMI. Those trials were already known to the project from the [previous LDL-C study](PLAQUE.md). The present test is a retrospective refit with their data excluded. No participant-level training or prospective blinding was possible. The 597 prediction rows represent repeated tests of 13 study populations including the separate OPTIMAL check.

Each model estimates change over the imaging interval. The lipid models include the starting value of the corresponding scan and elapsed time. The baseline models use only the starting lipid concentrations at a specified interval. Serial models also use the observed treatment-period levels, so they answer a conditional question once those measurements are available. These are group-level summaries, often time-weighted averages. They do not reconstruct an individual's exposure integral.

### Mean absolute error on excluded studies

Lower is better within each row. Study counts refer to distinct studies providing the specific endpoint. Every training study has total weight one. Test errors are averaged within study, then across studies.

| Change predicted | Fit → test | Training mean | Serial LDL-C | Add achieved ApoB | Add both ApoB readings |
|---|---:|---:|---:|---:|---:|
| IVUS percent atheroma volume (PAV), percentage points | 9 → 2 | 0.7225 | 0.5681 | **0.5296** | 0.6401 |
| OCT minimum fibrous cap thickness, µm | 2 → 2 | **17.745** | 35.555 | 36.794 | 37.116 |
| OCT maximum lipid arc, degrees | 2 → 1 | 23.050 | **15.115** | 15.384 | 15.391 |
| NIRS maximum 4-mm lipid core burden index, points | 1 → 1 | 42.110 | 42.110 | 42.110 | 42.110 |

The bold entries compare only the columns shown. The arc test uses HUYGENS. Only PACMAN-AMI contributes to the NIRS test. Its sole calibration group, YELLOW II, supplies no between-group variation. An unpenalized intercept absorbs the single response and every slope is zero. This test cannot determine the predictive value of ApoB for NIRS.

**How the models missed.** Here are PAV changes for the four excluded arms. A negative change denotes regression in the imaged segment.

| Trial / arm | Observed | Serial LDL-C | Add achieved ApoB | Add both ApoB readings |
|---|---:|---:|---:|---:|
| HUYGENS control | −0.61 | −1.24 | −1.33 | −1.84 |
| HUYGENS evolocumab | −2.29 | −1.54 | −2.20 | −2.39 |
| PACMAN-AMI control | −0.92 | −1.42 | −1.66 | −1.79 |
| PACMAN-AMI alirocumab | −2.13 | −1.74 | −2.69 | −2.49 |

The achieved-ApoB improvement came from HUYGENS. Both PACMAN-AMI predictions worsened. In the cap-thickness test the full serial model predicted more thickening in the control arm of each trial. The actual results favored the active arms by 21.2 µm and 29.65 µm using the published treatment estimates. Only two training groups contributed cap data, with very different follow-up intervals. Do not use the fitted cap coefficients to simulate a treatment.

### Do these results transfer?

* **One whole study excluded at a time.** Across 11 PAV studies, error was 1.2679 for the training mean, 1.4737 for serial LDL-C, 1.4784 with achieved ApoB and 1.5527 with both ApoB readings. Across four cap studies the corresponding errors were 38.56, 54.70, 53.97 and 54.31 µm. Across three lipid-arc studies serial LDL-C and both serial lipids yielded 16.90° and 17.05°.
* **Before treatment results are known.** Adding baseline ApoB to baseline LDL-C changed PAV error from 0.7187 to 0.7052 on the two excluded trials and from 1.5009 to 1.5446 on rotation. The [Lean invariance theorem](../NutriForm/Validation/SerialPlaque.lean) verifies that changing the two follow-up lipid values cannot change baseline features at fixed interval.
* **Can plaque composition help predict plaque burden?** On the identical three eligible studies (YELLOW II, HUYGENS and PACMAN-AMI), rotating the excluded study and adding initial cap thickness changed PAV error from 1.0179 to 1.0225 using baseline lipids and from 0.8460 to 0.8384 using serial lipids. No follow-up scan enters the predictors. The source papers did not always measure cap thickness and PAV in the same participants.
* **Study selection.** Omitting JAPAN-ACS, with unusually large regression in short focal segments, changed the serial LDL-C versus both-serial comparison to 1.0130 versus 0.6136. Omitting the two trials reporting medians gave 0.6092 versus 0.5727. Varying the slope penalty from 0.1 to 10 changed these comparisons from 0.9035 versus 2.7143 to 0.7248 versus 0.6602. The direction is sensitive to modeling choices.
* **Separate external check.** After fitting all 11 primary PAV studies, the error in OPTIMAL was 0.2310 with serial LDL-C and 0.3572 with both serial lipids. OPTIMAL defined its two groups by ApoB response, which limits interpretation.
* **Precision.** These folds overlap and the fixed tests have only one or two studies each. Small MAE differences cannot establish superiority. Reported digits make the calculations reproducible. The study summaries cannot support reliable participant-level confidence intervals, within-person adjustment or inference about plaque rupture and heart attacks.

## Randomized treatment contrasts

The separate treatment comparison fits six randomized trials with the control and active orders shown in the input CSV. All arms from HUYGENS and PACMAN-AMI remain excluded. Each model fits one slope through zero to active minus control PAV change, one observation per trial. For each lipid, the change gap is the difference of the arms' achieved-minus-baseline concentrations. We use marginal levels consistently even when an adjusted change was also published. The duration sensitivity multiplies the ApoB change gap by average follow-up in years.

| Predictor | HUYGENS prediction (observed −1.68) | PACMAN-AMI prediction (observed −1.21) | Two-trial MAE | Eight-trial rotation MAE |
|---|---:|---:|---:|---:|
| LDL-C change gap | −1.499 | −1.428 | **0.200** | **0.426** |
| Achieved ApoB gap | −1.389 | −1.372 | 0.227 | 0.482 |
| ApoB change gap | −1.404 | −1.520 | 0.293 | 0.475 |
| ApoB change gap × years | −0.870 | −0.979 | 0.521 | 0.538 |

The randomized comparison asks about a difference in response between groups. Shared study effects may cancel, making it easier to estimate than either group's absolute response. Achieved lipid responses themselves were not randomized. These data cannot separate the causal effects of LDL-C, ApoB and other treatment effects.

## Tissue composition and endpoint boundaries

[TRUTH](https://pmc.ncbi.nlm.nih.gov/articles/PMC5090812/) and the [SATURN virtual histology substudy](https://doi.org/10.1093/ehjci/jet251) illustrate why a single plaque score can be misleading. The tissue changes below are the paired changes reported by each study. A change in the proportion of one tissue need not imply the same change in its volume.

| Group | ApoB mg/dL | PAV change, pp | Fibrous | Fibrofatty | Necrotic core | Dense calcium |
|---|---:|---:|---:|---:|---:|---:|
| TRUTH low initial non-HDL-C | 80 → 60 | +1.50 | +0.13 | −0.26 | +0.10 | +0.16 |
| TRUTH middle | 103 → 75 | −0.85 | −0.24 | −0.22 | +0.07 | +0.11 |
| TRUTH high | 128 → 85 | −0.65 | −0.30 | −0.27 | +0.22 | +0.08 |
| SATURN substudy, 71 participants | 106.3 → 74.0 | −1.58 | −2.20 | −4.80 | +0.09 | +0.32 |

TRUTH reports mean tissue changes in mm³ per mm. SATURN reports median changes in mm³. Fibrofatty tissue decreased and dense calcium rose in all four summaries, including groups where PAV declined. We kept these tissue volumes descriptive because the denominators and summaries differ. The SATURN subset cannot serve as an independent test of SATURN. Similarly, the [HUYGENS achieved-ApoB analysis](https://doi.org/10.1016/j.atherosclerosis.2025.119145) reuses the parent cohort.

## Cohort register

See the [numeric inputs](serial-plaque-inputs.csv) for precise group values. Each row gives the start, reported treatment-period lipid values and one corresponding imaging endpoint. Follow-up is in years with an exact fractional column. Only studies with both lipid measurements and a compatible imaging result enter the model.

| Study and source | Interval and measurements | Interpretation |
|---|---|---|
| [REVERSAL, Tables 1–3](https://jamanetwork.com/journals/jama/fullarticle/198311) | 18 months, PAV | Pravastatin then atorvastatin. Final LDL-C uses table precision. |
| [ASTEROID, Tables 2–3](https://jamanetwork.com/journals/jama/fullarticle/202629) | 24 months, PAV | One rosuvastatin group. Time-weighted lipids in 346, imaging in 349. |
| [JAPAN-ACS, Tables 2–3](https://mhlw-grants.niph.go.jp/system/files/2009/093061/200926012A/200926012A0006.pdf#page=14) | 9.5 and 9.6 months, PAV | Pitavastatin then atorvastatin. Short nonintervened lesions, mean 6.7 mm. |
| [Hong, Tables 1–3](https://doi.org/10.1253/circj.CJ-10-0658) | 11 months, PAV | Atorvastatin then rosuvastatin, intermediate stenosis. |
| [SATURN, Tables 2–3](https://doi.org/10.1056/NEJMoa1110874) | 104 weeks, PAV | Atorvastatin then rosuvastatin. Time-weighted adjusted lipids, median PAV changes. |
| [PRECISE-IVUS, Tables 2–3](https://doi.org/10.1016/j.jacc.2015.05.065) | 9.7 and 10.1 months, PAV | Atorvastatin then added ezetimibe. Median changes. |
| [GLAGOV, Tables 2–3](https://jamanetwork.com/journals/jama/fullarticle/2584184) | 78-week imaging, 76-week treatment, PAV | 968 in laboratory table, 846 imaged. Use time-weighted means as published. |
| [TRUTH, Tables 2–4](https://pmc.ncbi.nlm.nih.gov/articles/PMC5090812/) | 8 months, PAV | 119 participants in three baseline non-HDL-C strata, always kept together. |
| [Dong, Table 2](https://doi.org/10.1186/s12880-016-0166-4) | 12 months, OCT cap and lipid arc | 69 patients, 97 plaques. Differences of endpoint means. |
| [YELLOW II, Table 1](https://doi.org/10.1016/j.jacc.2016.10.029) | 8–12 weeks, midpoint used, all four endpoints | One rosuvastatin group. Selected lesions. Differences of published means. |
| [HUYGENS, Tables 2, 3 and 7](https://www.jacc.org/doi/10.1016/j.jcmg.2022.03.002) | 50 weeks, PAV, cap, lipid arc | 161 treated. Use imputed OCT changes and adjusted PAV changes in 79 with paired IVUS. |
| [PACMAN-AMI, Tables 2–3](https://jamanetwork.com/journals/jama/fullarticle/2790913) | 52 weeks, PAV, cap, NIRS | 258 with as-treated lipids, 265 with IVUS, 263 with NIRS and 221 with minimum cap measurements. Arm estimates are modeled. |
| [OPTIMAL, Tables 2–3 and Figure 2](https://www.lipidjournal.com/article/S1933-2874(25)00279-X/fulltext) | 48 weeks, PAV | Separate post hoc check only. Relative NIRS changes cannot be mixed with absolute index points. |

**Coronary CT remains an evidence gap.** [ESSENCE–TIMI 73b](https://doi.org/10.1161/CIRCULATIONAHA.126.080012) reports a six-month ApoB treatment contrast and twelve-month CT change. A second comparable cohort and scan-aligned measurements would be needed for transfer. [CARDIA ApoB trajectories](https://pmc.ncbi.nlm.nih.gov/articles/PMC9694068/) and [serial calcium scans](https://pmc.ncbi.nlm.nih.gov/articles/PMC5397328/) require linked participant data available by request. We excluded the [retracted KETO-CTA report](https://www.jacc.org/doi/10.1016/j.jacadv.2026.102824). Its [public imaging release](https://doi.org/10.5281/zenodo.20999788) lacks participant-level ApoB.

## Estimation and reproduction

Lean uses exact rational arithmetic to solve weighted least squares with an unpenalized intercept and a fixed ridge penalty of 1 on slopes. Each study contributes the mean squared residual over its groups. The inputs divide PAV by 10, cap thickness by 50, lipid arc by 60, NIRS by 100, LDL-C by 40 and ApoB by 30. Time is in years. The baseline and treatment-period concentrations have separate coefficients. There are no fitted scaling constants from test data. Unconstrained regression can give implausible predictions outside the calibration range. The [independent check](../scripts/test_serial_plaque.py) recomputes predictions by numerical least squares with NumPy and verifies the rounded CSV values. The code rejects overlap between fitted and excluded study names.

```sh
lake build
lake test
.lake/build/bin/nutriform diet validate serial-plaque
.lake/build/bin/nutriform diet validate serial-plaque inputs > docs/serial-plaque-inputs.csv
.lake/build/bin/nutriform diet validate serial-plaque csv > docs/serial-plaque-predictions.csv
python3 -B -m unittest scripts.test_serial_plaque
python3 -B scripts/serial_plaque_report.py
```

Open `data/build/serial-plaque.html` locally to inspect every prediction. The report reads the two study comparisons as separate tasks. For clinical prediction, the most useful next data would be serial patient-level labs and scans with the same acquisition protocol in two independent cohorts, plus adjudicated events. No imaging model here estimates the cardiovascular effect of changing a food.
