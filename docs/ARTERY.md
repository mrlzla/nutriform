# Can arterial mechanisms improve plaque predictions?

**The answer depends on the measurement and follow-up interval.** The new model improved longer-term coronary calcium forecasts in one excluded cohort and a local inflammation measurement in two small trial comparisons. It failed to improve one-year calcium prediction against a proportional rule, and it gave little or no improvement for plaque volume, cap thickness or cardiovascular event ranking. The engine is suitable for testing hypotheses. No output is a personal risk estimate.

[Mechanisms](../NutriForm/Insulin/Artery.lean) · [Participant models](../NutriForm/Validation/Artery.lean) · [Study transfer](../NutriForm/Validation/ArteryTransfer.lean) · [Participant results](artery-participants.txt) · [Trial results](artery-studies.txt)

The [parameter identification study](KINETICS.md) tests response speeds, alternative calcium growth curves, structural healing and clot clearance in additional cohorts.

The [rate sensitivity chart](FORECAST.md#how-much-of-the-observed-variation-do-the-rates-explain) compares the model with 22 excluded arm-visits. All 12 observed cap changes fell outside the tested ranges, including the wider grid.

See [uncertainty and model comparison](FORECAST.md) for interval calibration on excluded cohorts, comparisons across plausible rates and uncertainty in event ranking.

## What is identified?

| Process | Implemented dynamics | What the data support |
|---|---|---|
| Arterial lipoprotein retention | Circulating supply feeds retained particles. Clearance and conversion remove material. | [Human arterial influx](https://pubmed.ncbi.nlm.nih.gov/70686/) and [coronary tissue](https://pubmed.ncbi.nlm.nih.gov/17303781/) motivate this pathway. Entry and clearance remain confounded. |
| Lipid-rich material | Converted particles feed a pool with its own removal. | Repeated OCT lipid arc provides a proxy in degrees. Its measurement does not identify lipid mass. |
| Inflammation | Lipid material and an external stimulus activate a resolving response. | The observation scale for macrophage angular extent was fit separately by trial. [OCT bright spots](https://pubmed.ncbi.nlm.nih.gov/25499133/) have multiple possible histological sources. |
| Cap formation and degradation | Repair adds cap material. Inflammatory activity increases degradation. | Calibrated against thickness change in µm. Formation and loss rates cannot be separated from these summaries. |
| Calcification | Lipid and immune signals drive growth in the square root of the mineral index. | A one-year effective growth rate was estimated separately for CT volume and Agatston score in each study. CT alone cannot estimate the upstream coupling. |
| Rupture and thrombosis | Lipid and immune activity increase disruption, thicker caps reduce it, and healing clears breaches. Rupture or erosion can feed clot formation, with separate lysis. | Serial imaging constrains apparent healing. New rupture and thrombus observations are scarce. No myocardial infarction hazard was fit to these states. |

### How to interpret a simulation

The [Lean implementation](../NutriForm/Insulin/Artery.lean) uses dimensionless indices, Float arithmetic and 24 nominal steps per year. Each stock with loss uses `(old + dt × input) / (1 + dt × loss rate)`. Updates run from retained particles through lipids, immune response, cap, mineral, breach and clot in that order. The cap term in disruption is `1 / (0.25 + cap)`. This is a smooth assumption. No individual rupture threshold is implied.

The reference rates per year are entry 2, clearance 1, conversion 1, lipid removal 1, immune activation and resolution 2 each, cap repair and degradation 1 each, mineral root growth 0.1, disruption 1, healing 4, coagulation 2 and lysis 4. These are **scenario settings**. They keep the first four indices stable under unit supply and unit inflammatory stimulus. The measurement-specific fits below do not overwrite the defaults. Reference-state breach and clot can be positive. The indices are unbounded and cannot be interpreted as probabilities. The [earlier formal proof](../NutriForm/Validation/ArterialProofs.lean) illustrates why a net change cannot establish simultaneous entry and clearance.

## Public participant-level tests

### 1. Independent serial coronary CT studies

The strongest external check covers the same imaging endpoints at the same time. Train on one study's baseline and 12-month scans, freeze the parameters, then predict the other study from its baseline scan. Reverse the roles as a sensitivity check. We used one pair per participant per interval. Later scans from a test person never entered training.

* [Jansz et al., NOCTx](https://doi.org/10.1371/journal.pone.0244639) provided [annual CT measurements](https://doi.org/10.1371/journal.pone.0244639.s004) for 114 participants with end-stage renal disease receiving dialysis or transplantation. 113 complete one-year pairs were available.
* [Gong et al.](https://doi.org/10.1186/s12916-024-03261-x) provided [version 1 of the public workbook](https://doi.org/10.17632/srzn6fj2hz.1). Of 1,458 participants with advanced lung cancer, 246 had baseline-positive CAC and scans through month 12. All 246 imaging participants enter this test before any propensity matching. The scan protocols, selection and treatments differ from NOCTx.

Let `x` be the initial measurement. The mineral model predicts `(√x + v t)²`, with `v` the nonnegative training mean of the one-year changes in square root. Holding the unknown upstream drivers at one isolates the mineral equation. The proportional model predicts `x r^t`, with `r` the ratio of summed one-year to summed baseline measurements. The linear percentage check uses `x (1 + t (r − 1))`. Both controls have one parameter. The simple absolute increment, no-change rule and baseline-positive sensitivity are included in [the full output](artery-participants.txt).

![Coronary calcium volume prediction error by interval and excluded cohort](artery-ct.svg)

| Excluded study and time | n | Proportional MAE | Mineral MAE | Proportional minus mineral (paired SE) |
|---|---:|---:|---:|---:|
| Gong 3 months | 246 | 20.62 | 20.06 | +0.56 (0.48) |
| Gong 6 months | 246 | 22.15 | 22.44 | −0.28 (0.99) |
| Gong 1 year | 246 | 25.51 | 26.24 | −0.73 (1.74) |
| NOCTx 1 year | 113 | 74.26 | 83.52 | −9.26 (10.59) |
| NOCTx 2 years | 88 | 96.00 | 71.46 | +24.53 (11.66) |
| NOCTx 3 years | 72 | 130.30 | 89.57 | +40.73 (24.29) |

The two-year and three-year advantages in CT volume remained against the linear percentage rule (MAE 90.48 and 116.07). On the separate Agatston endpoint, one-year errors were 30.37 versus 33.18 in Gong and 104.00 versus 104.61 in NOCTx. At three years in NOCTx the corresponding errors were 182.56 versus 110.15. At one year the positive-baseline-only restriction did not reverse the volume comparison.

These are unadjusted errors in each CT measurement's native units. The paired SE uses the standard error of individual absolute-loss differences conditional on the fitted training rule. It excludes training uncertainty and systematic bias. Later observations reuse participants and become increasingly selected by survival and follow-up. The longer intervals occur in only one test cohort. They do not establish that mineral growth generally follows this curve.

### 2. Repeat lesion imaging and rare events

[Okabe et al.](https://doi.org/10.1371/journal.pone.0280383) released [matched coronary OCT and OFDI measurements](https://doi.org/10.1371/journal.pone.0280383.s001). The nonculprit follow-up flag and lesion label select 39 six-month pairs in 23 coded people. The paper reports 24 people across both lesion types. The workbook flags span 25 codes across both types. We did not try to reconcile those codes by identifying individuals. The analysis uses only paired nonculprit rows.

We held out **all lesions from one person** at a time. Each person has equal total weight during calibration and evaluation. Mean absolute error is used for continuous changes and Brier error for binary findings. For new findings, exclude lesions positive for that finding at baseline.

| Finding | Lesions / people | Training mean | Mechanistic readout | Additional comparator |
|---|---:|---:|---:|---:|
| Maximum lipid arc, degrees | 39 / 23 | 43.96 | 48.09 | No change 41.97 |
| Cap thickness, µm | 14 / 12 | 32.92 | 40.09 | No change 30.00 |
| Calcium thickness, mm | 39 / 23 | 0.0890 | 0.0950 | No change 0.1130 |
| Macrophage signal present | 39 / 23 | 0.1426 | 0.0953 | Keep baseline status 0.0942 |
| Newly visible rupture | 38 / 23 | 0.05072 | 0.05119 | Three positive lesions |
| Newly visible thrombus | 32 / 19 | 0.04389 | 0.04383 | Two positive lesions |

Only cap measurements positive at both visits enter the continuous cap comparison. A zero code could mean no measurable cap. Across all lesions the unavailable initial cap uses the reference index for other targets. Zero arc and zero calcium are retained. The scaled baseline inputs are LDL-C/100 as a supply proxy, arc/180, cap in mm/0.1, measured calcium thickness, 0.5 plus the macrophage indicator, and the rupture, erosion and thrombus flags. There is no measured ApoB here. The other drivers stay at one. Continuous observed changes are regressed on the simulated change using a training intercept and slope. Binary findings use ridge logistic regression on a training-standardized signal. With so few events and no continuous imaging between visits, new visible findings cannot identify event incidence or clot lifetime.

### 3. Population transfer to subsequent clinical events

The [Beijing study](https://doi.org/10.1371/journal.pmed.1005265) provides [two public sheets](https://doi.org/10.1371/journal.pmed.1005265.s004). The first has baseline standardized proteins and progression labels after about six years. There are 272 CAC progressors among 815 and 172 people with increased carotid plaque count among 781. Both samples come from the same 903 participants. The second sheet pools InterASIA and ChinaMUCA and lacks a separate cohort field.

The comparator uses small dense LDL and CRP, supplied as z-scores. For simulation, each becomes a positive relative driver through `2 / (1 + exp(−z))`. We add the simulated lipid, immune, cap, mineral, breach and clot features after 6.1 years to the same two measured inputs. This tests a nonlinear transformation of two markers. It cannot establish that the six states were measured or uniquely inferred. The source authors selected published markers using progression data, so internal five-fold results can be optimistic. No baseline traditional risk-factor model or ApoB history can be reconstructed from these sheets.

| Calibration endpoint | Five-fold AUC, markers → augmented | External event C, random subcohort | External ranking, all cases versus sampled risk sets |
|---|---:|---:|---:|
| Coronary calcium progression | 0.562 → 0.558 | 0.453 → 0.455 | 0.563 → 0.565 |
| Carotid plaque progression | 0.559 → 0.549 | 0.461 → 0.464 | 0.550 → 0.551 |

Each logistic fit uses an unpenalized intercept and unit ridge on slopes. For external ranking, refit on the full corresponding Beijing sample and compare scores with observed follow-up in the separate event cohort. The primary Harrell C calculation uses the random subcohort of 1,391 with 65 events. A case must occur before the comparison participant's end of follow-up. Tied times are excluded and tied scores get half credit. A sensitivity check adds 444 cases outside the random sample only as cases, retaining the random subcohort as the comparison risk set. These are different sampling designs and give materially different absolute rankings. The composite includes MI, coronary death and ischemic stroke. This is a change of endpoint and a weak transfer result. It cannot calibrate heart attack probabilities or prove that events happened by plaque rupture.

## Tests on independent published groups

We also kept the [previous study splits](SERIAL_PLAQUE.md). The reference uses baseline scan, elapsed time and both LDL-C and ApoB summaries. The extended model adds one simulated change feature to the same ridge fit. Each study has unit weight. Baseline retained material uses ApoB/100. Supply uses on-treatment ApoB/100. Only the matching baseline scan is used to initialize cap or lipid arc. For PAV the additional index is the sum of changes in retained material, lipid and mineral. It is a regression feature with no assumed physical volume conversion.

| Endpoint | Excluded trials | Reference MAE → extended | Whole-study rotation |
|---|---|---:|---:|
| PAV, percentage points | HUYGENS and PACMAN-AMI | 0.6401 → 0.6417 | 1.5527 → 1.5486 |
| Minimum cap, µm | HUYGENS and PACMAN-AMI | 37.12 → 37.19 | 54.31 → 54.56 |
| Maximum lipid arc, degrees | HUYGENS | 15.39 → 15.19 | 17.05 → 16.81 |

Changing the entry and clearance pair to 1.5 and 0.5 or to 3 and 2 preserved reference equilibrium. PAV error ranged from 0.6380 to 0.6475. The difference is too small to identify a retention time. The treatments and outcomes were previously known. These are retrospective tests.

**Local inflammation.** [PACMAN-AMI Tables 2–3](https://jamanetwork.com/journals/jama/fullarticle/2790913) and [COLOCT Tables 2, 4 and 5](https://doi.org/10.1161/CIRCULATIONAHA.124.069808) measured mean angular extent of the OCT macrophage signal. We fit one through-origin scale on the two training arms using the initial angle multiplied by simulated immune change. The external inflammatory driver uses the ratio of follow-up to baseline marginal hsCRP summaries. The studies used different summary statistics. We tested in both directions. In COLOCT, MAE was 2.42° versus 3.37° for a shared fractional decline. In PACMAN-AMI it was 3.26° versus 4.88°. Only two arms per test and concurrent lipid and CRP measurements support this exploratory result. In the participant analysis, simply carrying baseline macrophage status forward did slightly better.

**Healing and clot disappearance.** The [Rioufol IVUS series](https://pubmed.ncbi.nlm.nih.gov/15492303/) showed 14 of 28 ruptures healed over approximately 22 months. A no-new-source loss equation fit to this fraction predicted 31.5% healing at 12 months. The [independent Hong statin-treated arm](https://pubmed.ncbi.nlm.nih.gov/16584733/) observed 4 of 14, or 28.6%. Copying the original fraction would give 50%. Lesions cluster in patients, individual follow-up varies and treatment differs. The [EROSION cohort](https://pubmed.ncbi.nlm.nih.gov/27578806/) had median thrombus volume 3.7 → 0.2 mm³ in one month under antithrombotic care. Its effective loss parameter in the output is a discretization-specific transformation of two medians. It is not applied to untreated lesions. Independent validation of clinical thrombosis remains unavailable.

## Reproduce

From `nutriform` with the pinned Lean environment, Python 3, requests, pandas and openpyxl, run the following. NumPy and SciPy support the independent test. Source hashes are locked in the [preparation script](../scripts/prepare_artery.py). No raw records enter the documented aggregate results. The ignored `data/build/artery/sources` cache contains the four public releases. If a host is temporarily unavailable, `--source DIRECTORY` accepts the same byte-verified snapshots called `noctx.csv`, `malnutrition.xlsx`, `beijing.xlsx` and `cac_lung.xlsx` (Gong's version 1 `Raw data.xlsx`).

```sh
lake build
lake test
python3 -B scripts/prepare_artery.py
.lake/build/bin/nutriform diet validate artery > docs/artery-studies.txt
.lake/build/bin/nutriform diet validate artery participants > docs/artery-participants.txt
python3 -B scripts/artery_figure.py
python3 -B -m unittest discover -s scripts
```

For a scenario, supply one or more periods as `years=supply=inflammatory_drive=erosion=coagulability`. The following example changes only relative supply after one year.

```sh
.lake/build/bin/nutriform diet artery 1=1=1=0=1 0.5=0.5=1=0=1
```

The simulation reports indices only. Keep the four study designs separate and compare errors within the same outcome, unit, interval and participants. No published dataset used here links repeated ApoB, serial local tissue composition and adjudicated rupture-mediated events in the same participants.
