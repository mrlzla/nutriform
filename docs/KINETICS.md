# Can longitudinal data identify the six arterial mechanisms?

**Keep the existing scenario defaults.** The new fits improved some one-year calcium predictions and reduced a few imaging errors slightly. They did worse for calcium at two and three years. Lipid, inflammatory and cap response speeds moved to the search boundaries even after the range was widened. The apparent gains do not justify substituting these rates into the [arterial simulator](ARTERY.md).

[Tracer, repair and clot results](kinetics-turnover.txt) · [Tissue profiles and predictions](kinetics-tissue.txt) · [Participant CT validation](kinetics-calcium.txt) · [Lesion transitions](kinetics-lesions.txt)

See [uncertainty and model comparison](FORECAST.md) for interval calibration on excluded cohorts, comparisons across plausible rates and uncertainty in event ranking.

## What is identified?

| Mechanism | Quantitative information | Main limitation |
|---|---|---|
| Arterial retention | Exchangeable LDL tracer loss of 0.11–0.13 per hour in human carotid surgical material | Loss from an extractable pool can include further sequestration. It cannot determine years of coronary retention. |
| Lipid material | The slowest normalized response fit best, with a large observation scale | The fitted scale compensates for slow turnover. Lipid arc is an angle. |
| Local inflammation | Faster response fit PACMAN-AMI and slower response fit COLOCT | The direction reversed across trials. OCT signal and circulating CRP measure different aspects of inflammation. |
| Fibrous cap | All nine speed multipliers were within 5% of the lowest training error | The training mean predicted the excluded cohorts better. Formation and loss remain confounded. |
| Calcification | CT growth exponent 1.00 in NOCTx and 0.80 in Gong for both readouts | The preferred growth curve varied by cohort and interval. |
| Rupture and thrombosis | Apparent healing, clot-volume decay and binary scan transitions were estimated separately | Too few new lesions and no direct measure of clot production. Treatment and follow-up differ across cohorts. |

### Why three scans can matter

For one scalar stock, the simulator's implicit update satisfies `finish × (1 + dt × loss) = start + dt × source`. Increase the loss rate by any positive amount and add that amount times the final stock to the source. The same endpoint still fits exactly. The [Lean proof](../NutriForm/Validation/KineticProofs.lean) also shows that two successive updates with **constant shared rates**, nonzero intervals and different terminal stocks have at most one compatible rate pair. It proves uniqueness conditional on existence in this rational scalar model. In real studies, treatment changes, hidden stocks, observation scales and measurement error limit that argument.

## 1. Human tracer transfer

[Shaikh et al., Tables 2–3](https://www.ahajournals.org/doi/pdf/10.1161/01.ATV.11.3.569#page=8) provided corrected entry and apparent loss from extractable LDL in carotid endarterectomy specimens. The comparator is the mean of the 3–6-hour apparent clearances, reconstructed by multiplying each specimen's corrected clearance by its paired recovery fraction. For constant plasma tracer exposure the [kinetic prediction](../NutriForm/Validation/TracerKinetics.lean) is `K × (1 − exp(−λt)) / (λt)`. For any nonnegative plasma tracer history the fixed-rate prediction is bounded by `K × exp(−λt)` and `K`.

[Nielsen et al.](https://pubmed.ncbi.nlm.nih.gov/9157954/) found a mean three-hour LDL clearance of **0.405 ± 0.127 µL/h/cm²** in four patients. Their accessible report does not break down tissue by elevation.

| Shaikh tissue | K | λ per hour | Half-life | Empirical comparator | Kinetic | Input-shape range |
|---|---:|---:|---:|---:|---:|---:|
| Elevated, 10 specimens | 1.18 | 0.11 | 6.30 h | 0.916 | 1.005 | 0.848–1.180 |
| Nonelevated, 6 specimens | 0.55 | 0.13 | 5.33 h | 0.403 | 0.455 | 0.372–0.550 |

The kinetic estimate missed by more in both comparisons. The two rows reuse the same external target. Specimens can share patients. Nonelevated areas came from operated arteries. These scenario ranges exclude parameter uncertainty, and agreement in one tissue stratum does not establish a population match.

## 2–4. Lipid, inflammation and cap response

![Rate profiles for four fits](kinetics-profiles.svg)

The [profile search](../NutriForm/Validation/TissueKinetics.lean) changes one clock at a time. For lipid response it multiplies entry, clearance, conversion and lipid removal together. For inflammation it multiplies activation and resolution. For the cap it multiplies formation and degradation. This preserves the unit equilibrium. Other clocks stay fixed. These restrictions are assumptions and limit what the fits can distinguish.

At each speed, fit a nonnegative observation scale by least squares through zero to the starting measurement times the simulated index change. Each study has unit weight divided equally over its arm-visits. Select the speed with the lowest training mean squared error. The fixed-speed comparator refits the same scale at speed one. Test performance uses mean absolute error with the same weighting. A 5% training-loss neighborhood is a sensitivity diagnostic, without confidence coverage. Previously published results were known, so all splits are retrospective.

| Outcome and excluded studies | Training mean | Fixed speed | Fitted speed | Selected multiplier |
|---|---:|---:|---:|---:|
| Maximum lipid arc, ESCORT and HUYGENS | 17.48° | 15.53° | 15.25° | 1/16 |
| Minimum cap, ESCORT, Adage-Joto, HUYGENS and PACMAN-AMI | 27.40 µm | 44.12 µm | 43.86 µm | 16 |
| Macrophage arc, test COLOCT | 9.52° | 2.42° | 2.23° | 16 |
| Macrophage arc, test PACMAN-AMI | 9.52° | 3.26° | 3.19° | 1/16 |

Repeating at 96 instead of 24 steps per year preserved the selected boundaries. Expanding the multiplier grid from 1/16–16 to 1/256–256 moved every optimum to the corresponding new boundary. For lipid arc the fitted scale rose from about 148 to over 36,000. For cap thickness all 17 widened-grid speeds stayed within 5% of minimum training loss. Small changes in predicted error coexist with large uncertainty in the rates.

**Lipid and cap calibration.** We used [Thondapu et al.](https://doi.org/10.1016/j.amjcard.2019.02.019) at 0, 6 and 12 months, [EASY-FIT](https://www.jacc.org/doi/10.1016/j.jacc.2014.08.045) at baseline and one year, and [YELLOW II](https://doi.org/10.1016/j.jacc.2016.10.029) at baseline and approximately ten weeks. Thondapu replaces the overlapping Dong and Hou analyses of NCT01023607. The two Harbin arms each supply two follow-up measurements. For the two-scan studies we used the changes in the [serial study register](SERIAL_PLAQUE.md) and EASY-FIT's reported paired median changes. Multi-visit observations use differences of the published marginal means or medians. These summary statistics are not interchangeable at the participant level.

**Excluded scans.** [ESCORT Tables 3–4](https://www.jacc.org/doi/10.1016/j.jcmg.2017.07.011) supplied baseline, week 3 and week 36. [Adage-Joto](https://doi.org/10.1093/ehjopen/oeae055) supplied baseline, month 3 and month 9 cap values, with LDL-C from [Supplement Table S4](https://pmc-oa-opendata.s3.us-east-1.amazonaws.com/PMC11316204.1/oeae055_supplementary_data.docx). Its arc at the minimum-cap frame was excluded from the maximum-arc endpoint. ESCORT used selected frames and the Harbin analysis sampled through the lesion. [HUYGENS](https://doi.org/10.1016/j.jcmg.2022.03.002) contributed cap and maximum arc, and [PACMAN-AMI](https://jamanetwork.com/journals/jama/fullarticle/2790913) contributed cap. Each interval assumes its ending LDL-C divided by the original baseline as a constant exposure proxy, starting from normalized unit stocks. Earlier predictions do not use later intervals. These tests are conditional on lipid measurements, not baseline-only forecasts.

**Inflammation.** The [two original macrophage trials](ARTERY.md) were each excluded in turn. We used the original ApoB and hsCRP inputs at every candidate rate. Each fit has only two arms. The very different speeds give little support for transferring a single human activation or resolution constant.

## 5. Participant-level CT growth

The [calcium model](../NutriForm/Validation/CalciumKinetics.lean) fits `dX/dt = k X^p` for each measurement separately. The exponential branch preserves zero at `p = 1`. At smaller powers the model takes the immediately growing solution from zero. The earlier square-root curve is the `p = 0.5` branch with `k = 2v`. Rates at different powers carry different units.

Training uses only one-year pairs. For each of 21 powers from 0 to 1 by 0.05, try zero and the nonnegative rates interpolating individual training pairs. Select by native-unit training MAE over these discrete candidates. The original methods used mean square-root increments or ratios of summed volumes. Refitting the two fixed powers under the same loss separates a change in estimator from a change in growth shape.

| Excluded CT volume | n | Previous square root | Previous proportional | Refit proportional | Fitted power | Fitted MAE |
|---|---:|---:|---:|---:|---:|---:|
| Gong, 3 months | 246 | 20.06 | 20.62 | 20.32 | 1.00 | 20.32 |
| Gong, 6 months | 246 | 22.44 | 22.15 | 22.17 | 1.00 | 22.17 |
| Gong, 1 year | 246 | 26.24 | 25.51 | 25.23 | 1.00 | 25.23 |
| NOCTx, 1 year | 113 | 83.52 | 74.26 | 74.08 | 0.80 | 78.76 |
| NOCTx, 2 years | 88 | 71.46 | 96.00 | 91.17 | 0.80 | 85.81 |
| NOCTx, 3 years | 72 | 89.57 | 130.30 | 122.78 | 0.80 | 121.61 |

Training on [NOCTx](https://doi.org/10.1371/journal.pone.0244639.s004) gave `k = 0.1268` per year. Training on [Gong](https://doi.org/10.17632/srzn6fj2hz.1) gave `k = 0.5456` in volume units to the power 0.2 per year. The one-year improvements over the square-root rule were 1.00 and 4.76 with paired conditional SEs of 1.33 and 6.44. The three-year deterioration was 32.04 with SE 17.72. SEs use paired absolute-error differences conditional on fitted parameters. The cohorts differ in renal disease, cancer treatment, CT protocol and selection. Repeated intervals share participants and attrition changes case mix. See [Agatston, positive-baseline and near-minimum checks](kinetics-calcium.txt).

## 6. Repair and clot dynamics

**Healing.** In [Rioufol](https://pubmed.ncbi.nlm.nih.gov/15492303/), 14 of 28 baseline ruptures healed over about 22 months. A constant no-new-source loss of 0.378/year predicts 31.5% resolved after a year. This closely matches the [Hong statin group](https://pubmed.ncbi.nlm.nih.gov/16584733/) at 4/14, or 28.6%. It misses the [Kakizaki pooled OCT series](https://doi.org/10.1093/eurheartj/ehag037) at 21/41 sites, or 51.2%, where carrying forward 50% works better. The pooled trial participants overlap other imaging analyses. These comparisons concern apparent healing at a visible site, not future coronary events.

**Treated thrombus volume.** The [EROSION extension](https://doi.org/10.1161/CIRCINTERVENTIONS.117.005860) supplied matched 49-person baseline, one-month and year-one summaries. We fit continuous exponential loss to baseline and month one, separately for means (9.2 → 1.5 mm³, 0.0596/day) and medians (3.7 → 0.3 mm³, 0.0826/day). The previous illustrative implicit model used 3.7 → 0.2 in the [original report](https://pubmed.ncbi.nlm.nih.gov/27578806/) with differing denominators. The output also evaluates those original summaries with exact exponential decay to isolate the numerical effect.

| Independent OCT group | Days | Observed mm³ | Previous implicit | Exact, original summary | Exact, matched summary |
|---|---:|---:|---:|---:|---:|
| [Amabile](https://pubmed.ncbi.nlm.nih.gov/25428947/), mean | 3.9 | 3.60 | 5.20 | 6.60 | 7.61 |
| [ARISE](https://doi.org/10.1161/JAHA.125.041993), add-on median | 6 | 2.21 | 5.62 | 7.28 | 7.88 |
| ARISE, control median | 7 | 8.23 | 4.54 | 5.85 | 6.42 |

The matched model improved only the ARISE control comparison. The first-month law predicts effectively zero at one year in EROSION, where the matched mean and median were 1.3 and 0.1. Different treatment and aspiration protocols confound transfer. A ratio of medians is not the median of individual ratios. With nonnegative ongoing clot production, the no-source loss is only a lower bound. The code constructs compatible positive sources at higher loss rates. None of these treated rates replaces the general scenario setting.

## Participant-level lesion transitions

We estimated separate rates for **appearance and disappearance of OCT findings** in the [Okabe workbook](https://doi.org/10.1371/journal.pone.0280383.s001). Six-month transitions from 39 matched nonculprit lesions in 23 people are weighted equally per person within each starting state. For probabilities `a` of appearance and `b` of disappearance, the effective total rate is `−log(1−a−b)/0.5` per year, allocated in proportion to `a` and `b`. This assumes homogeneous continuous-time switching and stable reading characteristics. It cannot distinguish biological changes from differences in detection.

| Finding | Raw transitions on / off | Effective annual rates on / off | Training prevalence Brier | Transition Brier |
|---|---|---|---:|---:|
| Macrophage signal | 2/6 and 2/33 | 0.830 / 0.083 | 0.14265 | 0.09149 |
| Visible rupture | 3/38 and 0/1 | 0.104 / boundary zero | 0.05072 | 0.05072 |
| Visible thrombus | 2/32 and 4/7 | 0.136 / 1.774 | 0.04389 | 0.04389 |

All lesions of each test person were held out together. Macrophage persistence alone scored 0.09420. The other targets restrict testing to initially negative lesions. At the observed horizon the transition model then reproduces the training prevalence exactly. Removing the only participant with an existing rupture leaves no estimate of resolution. In that fold only the supported onset probability was used. This is internal validation. The rates have no independent same-endpoint replication. [Detailed estimates and delete-person sensitivity](kinetics-lesions.txt)

## Reproduction

From the repository root with the pinned Lean environment, prepare the [public inputs](ARTERY.md) if absent. Participant data and build products stay outside Git. Python prepares files, verifies calculations independently and draws the plot. Lean owns the fits and scores.

```sh
lake build
lake test
python3 -B scripts/prepare_artery.py
for panel in calcium turnover tissue lesions; do
  .lake/build/bin/nutriform diet validate kinetics "$panel" > "docs/kinetics-$panel.txt"
done
python3 -B scripts/kinetics_figure.py
python3 -B -m unittest discover -s scripts
```

The highest-value follow-up would be linked serial measurements of circulating ApoB, a direct tissue marker and lesion composition at three or more aligned visits under well-characterized treatment. Another endpoint alone cannot resolve the production and loss ambiguity.
