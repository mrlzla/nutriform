# Does carbohydrate dose modify the orange pomace effect?

For glucose peak, the dose-proportional forecast has a held-out mean absolute
error of **1.16 mg/dL**, compared with **2.31 mg/dL** for the additive forecast.
Guzman Study 2 used the calibration dose, so both models make the same forecast
there. All of the difference in error comes from Huang's 10-person crossover
at a higher carbohydrate dose. In Chen's mixed breakfast, scaling by all
reported carbohydrate overestimates the peak reduction for both pomace arms.

## Data and calibration

The response is the pomace arm mean minus its matched control mean. Each
juice trial contributes one contrast per endpoint. Guzman Study 1 calibrates
both models independently for glucose `Cmax` and 0–2 h glucose iAUC. Study 2
enrolled different participants at another site. The study authors use the
reported total sugars as their 19.3 g estimate of available carbohydrate. The
third arm of each crossover, whole orange fruit, changes the matrix and shares
the participants and juice control, so it contributes no contrast to this
benchmark. The 45-person 2019 conference abstract describes Guzman Study 2.
The benchmark uses estimates from the full report. [Guzman et al. 2021,
Methods, Tables 1 and 3, and Results](https://doi.org/10.1093/jn/nxab017),
[Guzman et al. 2019, conference abstract](https://doi.org/10.1093/cdn/nzz044.P08-080-19).

Huang reported 24.2 g available carbohydrate in both arms, with 5 g pomace
fiber added. Reported total fiber was 5.5 g with pomace and 0.8 g in the
control, so the intervention dose and the difference in measured total fiber
are distinct. The independent participants provide a held-out contrast, but
this pilot informed the Guzman Study 1 sample size and cannot serve as a
prospectively blinded replication. The earlier 10-person conference abstract
reports the same experiment. Lean converts glucose or glucose iAUC reported
in mmol/L or mmol·min/L using 18.0156 mg/dL per mmol/L.
[Huang et al. 2019, Table 1 and Results](https://doi.org/10.1038/s41387-019-0091-z),
[Edirisinghe et al. 2018, OR29-04](https://pmc.ncbi.nlm.nih.gov/articles/PMC6265822/).

| Juice crossover | Completers | Available carb (g) | Added pomace fiber (g) | Pomace / control Cmax (mg/dL) | Pomace / control 0–2 h iAUC (mg·min/dL) |
| --- | ---: | ---: | ---: | ---: | ---: |
| Guzman Study 1, NCT04369716, calibration | 17 | 19.3 | 5 | 115 / 124 | 825 / 920 |
| Guzman Study 2, NCT03685201, holdout | 45 | 19.3 | 5 | 128 / 136 | 892 / 974 |
| Huang 2019, NCT02962375, holdout | 10 | 24.2 | 5 | 117.10 / 129.71 | 243.21 / 873.76 |

## Forecasts

Let `C` be the carbohydrate dose in grams, `F` the added pomace fiber in
grams, and `D` the observed Guzman Study 1 contrast at the chosen endpoint.
Use `D × (F/5)` for the additive model and `D × (F/5) × (C/19.3)` for the
proportional model. The resulting additive coefficients are −1.8 mg/dL per g
fiber for peak and −19 mg·min/dL per g fiber for iAUC. At 5 g fiber the
proportional peak forecast is the existing [Matrix model](MATRIX.md) peak
forecast, because the 0–30 min absorption contrast scales linearly with
carbohydrate for fixed juice transit and uptake fractions. The linear fiber
scaling at other doses is an extrapolation. iAUC has its own empirical
coefficient and has no readout from the absorption ledger.

The constrained family mixes these forecasts as
`(1 − w) × additive + w × proportional` for `0 ≤ w ≤ 1`. This is an assumption
that the separate additive and carbohydrate-proportional terms both attenuate
the outcome. Every weight fits the calibration equally well, and each
forecast lies between the two displayed alternatives. This envelope describes
model choices at fixed inputs and has no interpretation as a confidence interval.

| Endpoint | Held-out crossover | Observed | Additive | Proportional |
| --- | --- | ---: | ---: | ---: |
| Cmax (mg/dL) | Guzman Study 2 | −8.00 | −9.00 | −9.00 |
| Cmax (mg/dL) | Huang | −12.61 | −9.00 | −11.28 |
| 0–2 h iAUC (mg·min/dL) | Guzman Study 2 | −82.00 | −95.00 | −95.00 |
| 0–2 h iAUC (mg·min/dL) | Huang | −630.55 | −95.00 | −119.12 |

| Holdout MAE | Zero effect | Additive | Proportional |
| --- | ---: | ---: | ---: |
| Cmax (mg/dL) | 10.31 | 2.31 | 1.16 |
| 0–2 h iAUC (mg·min/dL) | 356.27 | 274.27 | 262.21 |

The MAEs weight the two holdout cohorts equally within each endpoint and use
published point estimates. Peak and area measure different aspects of the
same time courses. The proportional model misses Huang's iAUC contrast by
511.43 mg·min/dL. Guzman reported no significant difference in iAUC between
pomace and juice in either cohort, whereas Huang reported a significant
reduction. Guzman Study 1 used serum, both other studies used plasma, and the
juice studies tested two carbohydrate levels in separate cohorts. Between-study
differences in dose, population, formulation, sampling and analysis can all
contribute to the difference in contrasts. Identification of a causal
interaction would require matched pomace and control servings at multiple
carbohydrate doses under a common randomized protocol, with other components
held fixed. [Guzman et al. 2021, Methods and Results](https://doi.org/10.1093/jn/nxab017),
[Huang et al. 2019, Methods and Results](https://doi.org/10.1038/s41387-019-0091-z).

## Mixed-meal transfer

Chen et al. studied 34 overweight men in a three-arm crossover with 0,
2.55 and 5.48 g of fiber from the test drinks. The control was an orange-flavored
placebo and the pomace drinks also supplied flavonoids. The breakfast was
high in fat and contained the same foods at each visit. The two contrasts
share one cohort and placebo. The authors report 6.12 g of carbohydrate in the
beverage and 70.12 g including breakfast. The proportional forecasts substitute
those reported carbohydrate values to compare a beverage-only exposure with a
whole-breakfast exposure. The original model calibrates against available
carbohydrate in a fasting juice challenge. [Chen et al. 2017, §2.3 and Tables 1
and 3](https://doi.org/10.3390/nu9020130).

| Chen breakfast Cmax (mg/dL) | Observed | Additive | Proportional, beverage carb | Proportional, whole breakfast carb |
| --- | ---: | ---: | ---: | ---: |
| 2.55 g added pomace fiber | −4.50 | −4.59 | −1.46 | −16.68 |
| 5.48 g added pomace fiber | −9.30 | −9.86 | −3.13 | −35.84 |

The additive forecasts are numerically closest in both Chen arms. The study
reported no statistically significant first-peak difference between treatments.
The fixed-carbohydrate design probes fiber dose and transfer across meal
contexts. Its glucose AUC is total area, so it contributes no 2-hour iAUC
score. [Chen et al. 2017, Figure 2 and Table 3](https://doi.org/10.3390/nu9020130).

Dong et al. tested a separate high-fat breakfast crossover (NCT01963416,
36 men at elevated cardiometabolic risk). The OJ and pomace drinks supplied
23.0 and 23.2 g of sugars alongside 64 g reported breakfast carbohydrate.
The drinks differed in both measured total fiber (0.7 and 5.4 g) and other
constituents. The published 0–330 min baseline-relative maximum glucose
increases were 2.33 and 1.91 mmol/L, respectively, a contrast of −7.57 mg/dL.
The endpoint and time window differ from the 2-hour absolute `Cmax` used in
this benchmark. The later lunch measurements came from the same visits and
followed a breakfast-only pomace dose. [Dong et al. 2016, Methods and Tables 1
and 3](https://doi.org/10.3945/jn.115.226001).

This benchmark applies to orange pomace formulations. At 24 g matched
available carbohydrate, adding 5 g of apple pomace fiber to apple juice gave
a glucose peak contrast of −0.4 mg/dL in a 58-person crossover reported in a
conference abstract. Its dose and fiber amount are close to Huang's, with a
different fiber ingredient and juice matrix. [Guzman et al. 2020, apple
pomace conference abstract](https://doi.org/10.1093/cdn/nzaa049_028).

## Lean checks

`NutriForm.Validation.FiberInteraction.summary` reports the forecasts and
holdout MAEs from rational inputs. Build `NutriForm.Validation.FiberInteractionProofs`
to verify that the family fits the anchor, that the two alternatives bound
all constrained forecasts, and that the predicted contrast of contrasts is
proportional to the change in carbohydrate. The module also checks the
published contrasts, the Matrix peak forecast at the calibration and Huang
doses, the exact MAEs, and the Chen projections.
