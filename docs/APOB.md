# Cumulative ApoB exposure

[LDL-C, ApoB discordance and intervention tests](PARTICLE_TRANSPORT.md)

**The engine integrates measured ApoB histories.** Evidence from CARDIA links greater early-adult exposure to a higher subsequent event rate. Our separate trial-level tests found no predictive advantage from multiplying an achieved ApoB difference by study duration. Those trials did not provide measured lifetime trajectories for external validation.

See [why outcomes vary at similar measured ApoB](VASCULAR_RISK.md) for the NHANES analysis, five candidate explanations and independent blood-pressure trial comparisons.

The [serial coronary imaging analysis](SERIAL_PLAQUE.md) tests baseline and on-treatment ApoB alongside LDL-C, including plaque burden, fibrous cap thickness and lipid content.

## What is accumulated?

```sh
.lake/build/bin/nutriform diet apob 20=100 25=80 40=60
```

Each entry is a year or age and an ApoB concentration in mg/dL. [ApoB.lean](../NutriForm/Insulin/ApoB.lean) requires at least two strictly increasing, nonnegative times and nonnegative concentrations. It integrates only the observed interval, with straight lines between readings. For each adjacent pair it adds `elapsed years × (first ApoB + last ApoB)/2`. The example gives 1,500 mg·year/dL over 20 years, or a time-weighted average of 75 mg/dL.

The 15-year gap matters. If concentrations remained between the two adjacent measurements throughout each interval, the total could be anywhere between 1,300 and 1,700 mg·year/dL. These are endpoint-based bounds conditional on that assumption. Real concentrations can leave the interval. These bounds have no statistical coverage. Lean checks the trapezoid bounds, nonnegativity, constant histories, invariance to midpoint insertion and two histories with matching final readings but different cumulative exposure. [Proofs](../NutriForm/Validation/ApoBProofs.lean).

ApoB, LDL cholesterol, and the normalized LDL apoB pool in the [dietary fat model](CHOLESTEROL.md) have distinct meanings and units. Do not feed a modeled LDL-C value or normalized pool ratio into this calculator as a measured blood ApoB concentration.

## Direct longitudinal evidence

[CARDIA, Tables 1–2 and adjusted model](https://doi.org/10.1093/eurheartj/ehaf472) used repeated measurements and participant-specific spline estimates from age 18 to 40. Among 4,366 participants, 241 first ASCVD events occurred after age 40 over a mean 19.3 years of follow-up. The adjusted hazard ratio was 1.30 (95% CI 1.15–1.46) per 287.5 mg·year/dL greater exposure. The table below recomputes crude rates from the published event counts and person-time. Quartile medians are descriptive, not risk cutoffs.

| Exposure quartile | Median cumulative ApoB, mg·year/dL | Events | Person-years | Events per 1,000 person-years |
|---|---:|---:|---:|---:|
| 1 | 1519.6 | 36 | 21632.8 | 1.664 |
| 2 | 1736.4 | 39 | 21236.7 | 1.836 |
| 3 | 1916.7 | 64 | 20704.3 | 3.091 |
| 4 | 2166.4 | 102 | 20529.1 | 4.969 |

All four groups have the same 22-year exposure window. Integrated area and time-weighted mean therefore give identical rankings. These results cannot distinguish the effect of duration at the same mean. The engine does not refit a personal risk model to four aggregate groups. Its linear interpolation is separate from the study's spline method.

## Excluded statin trials

[Thanassoulis et al., Table 1](https://doi.org/10.1161/JAHA.113.000759) gives the one-year treatment and control ApoB values and selected coronary composite hazard ratios. [Khan et al., Table 1](https://doi.org/10.1177/2047487319871733) provides follow-up duration for the same trials. The two publications share trials. We combine complementary columns and count each trial once. The endpoint definitions vary across trials, including different combinations of coronary death, infarction, unstable angina, resuscitated arrest and revascularization.

| Trial | Role | Control / treatment ApoB at year 1, mg/dL | Years | Observed HR | Gap only | Gap × years |
|---|---|---:|---:|---:|---:|---:|
| 4S | Fit | 117 / 81 | 5.4 | 0.66 | 0.675 | 0.677 |
| LIPID | Fit | 134 / 104 | 6.1 | 0.76 | 0.729 | 0.696 |
| AFCAPS/TexCAPS | Fit | 123 / 96 | 5.2 | 0.63 | 0.757 | 0.767 |
| HPS | Fit | 120 / 84 | 5.0 | 0.76 | 0.675 | 0.701 |
| CARDS | Test | 111 / 80 | 3.9 | 0.63 | 0.720 | 0.799 |
| SPARCL | Test | 130 / 81 | 4.9 | 0.80 | 0.558 | 0.601 |
| JUPITER | Test | 105 / 71 | 1.9 | 0.56 | 0.693 | 0.893 |

[The estimator](../NutriForm/Validation/ApoB.lean) fits `1 − HR = k × exposure` by equal-trial least squares through zero. Both models estimate one slope on the same earlier four trials. The simpler exposure is the one-year absolute ApoB gap. The duration model treats that gap as sustained over reported follow-up. Its alternative ramps linearly from zero to the achieved gap over the first year and refits the slope. The test outcomes are absent from all three fits.

Mean absolute errors in HR units were **0.1552 gap only** and **0.2336 duration**. Duration helped only in SPARCL. The alternative-onset envelope was 0.2321–0.2431. Repeating the test with each of the seven studies excluded once gave 0.1257 versus 0.1595. Prediction errors were particularly large for JUPITER. These are retrospective checks with different populations, baseline risks, follow-up, and treatment effects. A hazard ratio does not mechanically scale with duration. One-year group means cannot reveal the actual treatment difference at every earlier or later visit. These results therefore challenge this duration rule, without testing the causal effects of lifelong exposure or the independent contribution of ApoB at fixed LDL-C.

## Imaging comparison using ApoB

[GLAGOV, Tables 2 and 3](https://jamanetwork.com/journals/jama/fullarticle/2584184) supplies the sole calibration contrast. With 76 weeks of treatment, on-treatment ApoB was 83.5 vs 42.4 mg/dL and the active-minus-control change in percent atheroma volume (PAV) was −1.00 percentage point. The separate LDL-C plaque fit uses the 78-week imaging window. [PACMAN-AMI, Tables 2 and 3](https://pmc.ncbi.nlm.nih.gov/articles/PMC8978048/) supplies the excluded 52-week comparison, with ApoB of 72.6 vs 32.3 mg/dL and observed PAV contrast −1.21 points.

Scaling the calibration contrast by the achieved ApoB gap alone predicted −0.981 points. Scaling by gap times treatment duration predicted −0.671 points. MAE increased from 0.2295 to 0.5391 points. A three-month linear onset scenario gave −0.642 points. On-treatment levels proxy the treatment-period average. Both studies also appear in the [LDL-C plaque experiment](PLAQUE.md). The single excluded comparison cannot establish that either biomarker is a better plaque predictor.

The input contrasts reflect drug interventions. Applying any of these fitted slopes to the LDL effect of a cheese, butter or oil exchange would require separate evidence.
