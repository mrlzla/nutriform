# Early energy intake and later outcomes in two NIH ward trials

First-week energy intake improved held-out prediction of later scale-weight change in the released Hall 2019 sample. It worsened held-out fasting HOMA-IR and Matsuda prediction in both trials. The fasting HOMA-IR indirect-effect intervals spanned zero in both trials. The weight result supports a study-specific hypothesis about early intake and later weight.

## Trial periods and outcomes

Hall 2019 (UPF) compares the ultra-processed diet with the unprocessed diet in 20 participants (10 per first-period arm). Hall 2021 (LCLF) compares the animal-based ketogenic low-carbohydrate diet with the plant-based low-fat diet in the reduced public release (10 LC-first and 6 LF-first). The latter sample represents 16 of the 20 participants who completed both periods in the published trial. The trial contrasts were randomized. Inference for outcome-complete subsets and the reduced release depends on their selection. [Hall 2019](https://doi.org/10.1016/j.cmet.2019.05.008), [Hall 2021](https://doi.org/10.1038/s41591-020-01209-1)

The mediator is the mean of seven recorded daily ad libitum energy-intake totals in the first assigned period. The script checks study day, day within period, and assignment sequence before averaging. It uses no second-period exposure or outcomes because the trials switched diets directly. This avoids carryover from the alternate trial diet into the mediator.

| Later outcome | Baseline adjustment | Measurement |
| --- | --- | --- |
| Fasting HOMA-IR | Baseline fasting HOMA-IR | Fasting glucose in mg/dL × fasting insulin in µIU/mL ÷ 405 |
| Scale-weight change | Baseline body weight | Morning of day 14 minus morning of day 8 |
| Matsuda index | Baseline fasting HOMA-IR | End-of-period OGTT index from the release. Both releases lack a pre-exposure Matsuda measure. |
| Fasting NEFA | Baseline fasting NEFA | Nonesterified fatty acids in mmol/L |

The UPF fasting visits agree with randomized diet order and the released visit number. The paper places fasting outcomes and the OGTT near the end of the period. Exact dates are absent from the assay tables. One participant per UPF arm lacks first-period fasting insulin, yielding 18 HOMA-IR values. LCLF has 15 HOMA-IR values after dropping one pair with glucose and insulin recorded on different dates. [Hall 2019 methods and Table 3](https://doi.org/10.1016/j.cmet.2019.05.008), [Hall 2021 methods](https://doi.org/10.1038/s41591-020-01209-1)

LCLF dates for first-period labs and OGTT match the intake calendar on days 12, 14 and 15. Day 15 is the first day of the alternate diet on the intake calendar. The paper describes end-of-period testing after an overnight fast, and the release labels these day-15 tests with the closing diet. Within-day ordering for all fasting assays remains unresolved in the release. The CSV includes a sensitivity analysis restricted to days 12 and 14. This changes the set of participants, so the comparison also reflects selection and smaller samples. [Hall 2021 methods](https://doi.org/10.1038/s41591-020-01209-1)

## Model and uncertainty

Each study and outcome has two additive regressions. Intake is modeled from assignment and the listed baseline covariate. The outcome is modeled from assignment, baseline and intake. If the assignment coefficient for intake is `a` and the intake coefficient for the outcome is `b`, the indirect estimate is `a × b`. The assignment coefficient in the second regression gives the direct estimate. Their sum equals the assignment coefficient in the baseline-adjusted regression that omits intake. The CSV includes both the raw randomized-group contrast and the baseline-adjusted contrast on the same endpoint-complete rows.

The nominal 95% percentile intervals come from 4,000 deterministic bootstrap draws with participant resampling within first-period arms. Each accepted draw fits all terms jointly. The CSV provides the number of nonsingular draws. Intervals are pointwise and exploratory given the sample sizes and multiple endpoints. The report checks marginal support by counting people whose intake falls within the opposite arm’s observed range. Conditional support after baseline adjustment can be narrower.

A causal indirect effect would require consistency for the energy intervention, sufficient overlap, and no unmeasured confounding of intake and outcome after conditioning on assignment and baseline, including confounders produced by the assigned diet. The possible confounders include baseline energy requirements and diet-induced metabolic adaptation. Early intake may also predict later intake. The direct remainder captures pathways outside the modeled early-intake term and any model bias.

The residual-correlation sensitivity varies the assumed correlation `rho` between disturbances in the linear intake and outcome models. The CSV gives the indirect estimate at −0.2 and +0.2 and the `rho` at which the fitted indirect estimate reaches zero. This quantifies sensitivity under the stated linear model and assumed correlations. [Imai, Keele and Yamamoto](https://doi.org/10.1214/10-STS321)

## First-period results

Effects are active minus reference. Intervals are nominal 95% bootstrap intervals. The prediction column reports the percentage drop in RMSE from adding early intake. A negative value indicates higher RMSE. Both models are refit from scratch for every held-out participant within the same study.

| Study | Outcome | Adjusted total (95% interval) | Indirect (95% interval) | Held-out RMSE drop |
| --- | --- | ---: | ---: | ---: |
| UPF | Fasting HOMA-IR | +0.509 (−0.197, +1.033) | +0.028 (−0.333, +0.470) | −4.4% |
| UPF | Weight change, kg | +0.440 (−0.042, +0.892) | +0.403 (+0.039, +0.734) | +19.9% |
| UPF | Matsuda | +0.089 (−1.042, +1.542) | −0.055 (−0.846, +0.737) | −3.9% |
| UPF | Fasting NEFA, mmol/L | −0.228 (−0.534, +0.004) | −0.111 (−0.403, +0.009) | +0.04% |
| LCLF | Fasting HOMA-IR | −0.860 (−1.443, −0.099) | −0.079 (−0.287, +0.314) | −9.8% |
| LCLF | Weight change, kg | −0.087 (−0.610, +0.343) | −0.027 (−0.385, +0.112) | −13.3% |
| LCLF | Matsuda | +0.243 (−2.120, +2.305) | −0.130 (−1.765, +0.760) | −23.9% |
| LCLF | Fasting NEFA, mmol/L | +0.483 (+0.255, +0.787) | +0.030 (−0.145, +0.261) | +2.4% |

In the full released weight samples, the raw first-week intake contrasts were +752 kcal/day (+13, +1,603) for UPF and −119 kcal/day (−820, +581) for LCLF. This LCLF contrast describes the 16 released participants during their first seven days on their assigned diets. The published primary LCLF intake contrast used both two-week periods among 20 completers. [Hall 2021 primary trial](https://doi.org/10.1038/s41591-020-01209-1)

For UPF weight, adding intake reduced held-out RMSE from 0.636 to 0.510 kg. The modeled indirect term crossed zero at residual correlation +0.605. The adjusted total interval included zero, and this single-study estimate concerns a six-day scale-weight change. For LCLF fasting HOMA-IR, baseline adjustment materially changed the assignment estimate from a raw −0.022 (−1.038, +0.942) to −0.860 (−1.443, −0.099). The pre-switch-day restriction left 4 people per arm and gave an adjusted total of −0.972 (−1.710, +0.085). The LCLF fasting NEFA adjusted total remained positive under the date restriction, while the indirect interval continued to span zero.

The side-by-side prediction scores describe the incremental value of measured intake inside each trial. The diet interventions and samples differ, and every fitted model is study-specific. They summarize prediction in the released samples over a single ward period.

[Aggregate estimates, intervals, overlap counts and prediction scores](mediation-ward.csv)

## Reproduction

```sh
python scripts/prepare_mediation_ward.py
lake exe nutriform ir mediation ward
```

Preparation uses the checksum-pinned [UPF archive](https://osf.io/download/fsqb7) and [LCLF archive](https://osf.io/download/2c3sz) already used by the feeding analysis. The Lean run reads the ignored panel under `data/build/mediation-ward/` and writes only aggregate CSV rows to standard output.
