# Which insulin responses can tracer measurements identify?

[Hepatic suppression results](tracer-suppression.csv) · [Day and night disposal results](tracer-disposal.csv) · [Data preparation](../scripts/prepare_tracer_ir.py) · [Lean model](../NutriForm/Validation/TracerIR.lean)

**The insulin infusion rate helped predict suppression of endogenous glucose production (EGP).** The fitted capped line reduced mean absolute error from 30.75 to 16.19 percentage points relative to a dose-blind training average. A simple average matched by dose group already achieved 16.91. Personalizing the concentration for half-maximal glucose disposal failed to improve predictions consistently on a separate visit.

## External validation of production suppression

EGP is an operational measure used here for hepatic response. The tracer measurement estimates total endogenous production and cannot localize all of it to the liver. When the source gives basal and insulin-stimulated production rates, suppression is `100 × (1 − stimulated / basal)`. The analysis retains published tracer estimates above 100%, which can arise from negative estimated residual production. Those values represent measurement and estimation limitations.

| Excluded study | People | Insulin infusion (mU/m²/min) | Observed suppression | Training mean MAE | Dose group MAE | Capped line MAE | Hyperbola MAE |
| --- | ---: | --- | ---: | ---: | ---: | ---: | ---: |
| Oxford | 24 | 10 and 50 | 52.43% | 24.92 | 18.67 | 22.59 | 17.99 |
| Maastricht aging | 50 | 40 | 92.40% | 31.35 | 16.31 | 9.48 | 16.75 |
| Maastricht cold | 9 | 10 | 41.02% | 37.16 | 10.40 | 10.41 | 13.44 |
| Lee | 4 | 40 | 89.71% | 29.57 | 22.27 | 22.27 | 22.27 |

These are 111 stages from 87 participants across four study releases. Each test excludes the entire named study. Two separate Maastricht studies share a research setting, so laboratory methods can transfer between some folds. The Oxford mean averages both stages within each person. Each study has equal weight in the summary, so the four-person study matters as much as the 50-person study. The apparent advantage over dose grouping depends mainly on Maastricht aging. In the Oxford test the capped line worsened error by 3.93 points.

### Provenance

- **Oxford.** The published source workbook includes 12 people with metabolic dysfunction-associated steatotic liver disease (MASLD) and 12 controls. We use daytime Figure 1F at basal, low and high insulin, and check row order against Figure 1G/H differences. The night measurement stays outside the production model. [Study and source workbook](https://pmc.ncbi.nlm.nih.gov/articles/PMC7619395/)
- **Maastricht aging.** Figure 2 and Figure 5 in the source workbook repeat the same older group. We require identical values for duplicates and keep one observation per participant ID. Among 53 distinct eligible IDs, 50 have measured suppression. The tracer protocol used insulin at 40 mU/m²/min for 2.5 hours. [Study and source data](https://www.nature.com/articles/s41467-021-24956-2)
- **Maastricht cold.** Use Figure 5, cells C7–C15, before the intervention. Only the low phase at 10 mU/m²/min corresponds to the supplied suppression outcome. The high phase measured a separate disposal outcome. [Study and source data](https://www.nature.com/articles/s41467-021-21813-0)
- **Lee.** The pretreatment rows 29–31 in columns B–E of the pilot workbook give fasting and clamp glucose appearance and percentage suppression. We check the ratios. These four men received the original dose. The study subsequently changed dose. [Study](https://f1000research.com/articles/6-614) · [Dataset](https://doi.org/10.5256/f1000research.11359.d159415)

### Fitted parameters

At dose `d`, fit `min(100, 50d/k)` or `100d/(k+d)` to percentage suppression. Choose `k` by minimizing mean squared loss on a 0.1–100 grid in steps of 0.1 mU/m²/min. Weight training studies equally. Within each, all people have the same number of stages and equal weight. The dose-group comparator uses the average of study means at low (10) or high (40 or 50) rates from other studies. The CSV gives gains against both baselines, with standard errors from the paired participant losses. The deletion range drops one additional study from calibration. It is a sensitivity check.

The fitted half-suppression **infusion dose** was 12.1–12.2 for the capped model and 9.0–12.6 for the hyperbola across outer folds. The capped estimate moved as high as 22.0 under further study deletion. The high doses saturate the capped model and give little information about its slope. The [Lean proof](../NutriForm/Insulin/IdentificationProofs.lean) exhibits the loss of identification at the floor of residual production. Infusion dose differs from achieved plasma concentration. These dose estimates cannot replace the original [hepatic concentration parameter](INSULIN.md#from-energy-to-liver-and-peripheral-insulin-responses).

## Oxford disposal at a separate session

For each of 24 people, estimate the parameters of the [existing saturating disposal equation](../NutriForm/Insulin/Response.lean) from three daytime stages. The response is whole-body glucose disposal normalized to lean mass in µmol/kg/min. Insulin is the measured concentration in pmol/L. The model is

```text
Rd(I) = basal component + stimulated reserve × I² / (I² + K²)
```

The basal component is the extrapolated value at zero insulin. The basal draw itself can contain insulin. We search `K` from 10 to 2,000 pmol/L in steps of five and solve nonnegative least squares for the two flux coefficients at each step. The fixed comparison estimates both flux coefficients with `K = 330` pmol/L, corresponding to the model's 55 µU/mL benchmark at an assumed factor of six. The simple baseline copies daytime disposal at the matching stage. Both fitted models use the **measured night insulin concentration**. The night disposal measurements stay withheld. This tests a conditional relationship across sessions, not a prospective prediction from clock time.

The preparer checks each of 144 insulin concentrations in Figure 5A against the ratio of Figure 2C disposal and Figure 2E insulin-normalized disposal, allowing 0.4% relative error for rounding. Figure 2D also verifies the high-dose difference across sessions. These checks support alignment where the figures lack explicit IDs. No cross-panel person match to EGP is needed.

| Night stage | Copy day MAE | Fixed K MAE | Personal K MAE | Gain vs fixed ± paired SE |
| --- | ---: | ---: | ---: | ---: |
| Basal | 4.03 | 4.87 | 3.59 | +1.28 ± 0.76 |
| Low | 7.90 | 7.19 | 6.84 | +0.35 ± 0.68 |
| High | 17.33 | 17.13 | 19.80 | −2.67 ± 2.27 |

The median fitted K was 495 pmol/L. Eight fits reached the grid limits. Three stage means for three unknowns provide little redundancy. The high-dose prediction exceeded observed disposal by 18.03 µmol/kg/min on average. A fitted concentration that changes sharply with measurement noise or study conditions is unsafe to interpret as a stable tissue property. Only Oxford supplied these paired visits. The separate [whole-study infusion benchmark](CLAMP_TRANSFER.md) tests a different endpoint.

## Reproduce

```sh
python3 -B scripts/prepare_tracer_ir.py
lake build nutriform
.lake/build/bin/nutriform ir physiology tracer
.lake/build/bin/nutriform ir physiology disposal
```
