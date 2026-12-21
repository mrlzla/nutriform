# How well does the response of circulating fatty acids repeat?

[Visceral redistribution and lipid toxicity tests](LIPID_CAPACITY.md)

[Meal results](adipose-long.csv) · [Expansion threshold results](adipose-expansion.csv) · [Intervention forecasts](INTERVENTIONS.md) · [Lean dynamics](../NutriForm/Validation/AdiposeLong.lean)

**Earlier fatty acid measurements were usually a stronger predictor than insulin alone.** Personalizing the insulin response improved the second-visit prediction slightly in the smaller cohort. It made errors substantially larger in the other direction.

## Two challenges per person

- **Bath.** Baseline and week 12 of a randomized dietary intervention. We used the first 120 minutes of the standardized mixed meal from the [Hengist study](https://doi.org/10.1016/j.xcrm.2024.101667) and its [public workbook](https://researchdata.bath.ac.uk/1366/). Forty-one of 60 participants had positive, complete insulin and nonesterified fatty acid (NEFA) measurements at both visits. Insulin in pmol/L is divided by six for an approximate µU/mL scale. Glycerol permits a separate check.
- **Maastricht.** Before and after ten days of cold acclimation in people with type 2 diabetes. Eight of nine participants had all required measurements in Figure 2 of the [Remie study](https://www.nature.com/articles/s41467-021-21813-0). The workbook labels free fatty acid (FFA) concentrations in mmol/L, while its values are in the hundreds. We retain the numbers and divide by the fasting value within each visit. This cancels a constant unit conversion. There is no comparison of absolute Maastricht and Bath fatty acid concentrations.

The measured grid is 0, 15, 30, 45, 60, 90 and 120 minutes. Each visit's suppression is `100 × (1 − concentration / fasting concentration)`. The score averages absolute errors at the six post-meal points within a person, then across people. The additional 120-minute comparison uses a single measurement per person.

## An insulin-driven model

Circulating fatty acids reflect release, uptake and other processes. Insulin-mediated inhibition of lipolysis is one contributor. A glycerol tracer study provides context for the distinction between proxy measurements and rates of appearance. [Validation of adipose insulin sensitivity measurements](https://pubmed.ncbi.nlm.nih.gov/28465607/)

At each interval take the average of its two insulin readings and subtract the visit's fasting insulin. Let `x` be this difference floored at zero. The hypothesized steady suppression is `B = 100 x / (K + x)`. With initial suppression zero, the exact update under that constant drive is

```text
S(next) = B + (S(previous) − B) exp(−minutes / τ)
```

The source fit minimizes squared errors of the first-visit curves only. It tests 20 half-rise levels from 1 to 200 µU/mL and nine time constants from 5 to 120 minutes. The test cohort supplies no global calibration data. For personal estimates, retain the source time constant and refit only K to that person's first visit. The held-out second FFA trajectory never enters a fit.

| Excluded study | People | Source K | Source τ | Copy earlier curve | Prior insulin fit | Concurrent insulin | Concurrent personal |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Maastricht | 8 | 5 | 45 | 14.03 | 13.19 | 29.80 | 13.71 |
| Bath | 41 | 12 | 120 | 17.64 | 29.25 | 35.58 | 29.25 |

Errors are in percentage points of suppression. The prior insulin fit reuses the fitted first-visit curve as a forward forecast. The two concurrent estimates use insulin measured during the second visit, with either the source K or personal K. They estimate an unobserved fatty acid response given observed insulin. They cannot forecast a new meal before the insulin readings arrive.

The prior insulin fit gained 0.83 ± 1.38 points in Maastricht and lost 11.60 ± 3.04 in Bath, using paired participant standard errors. At the 120-minute endpoint the corresponding gains were +0.26 and −9.87. The Maastricht time constant reached the upper search limit. With that lag fixed, 38 of 41 Bath personal K estimates reached a grid limit. This indicates weak identification. The model also cannot represent fatty acid concentrations above fasting. A separate Bath check applies the fitted FFA suppression to glycerol with no glycerol-specific calibration. At 120 minutes the personal concurrent model scored 33.35 versus 29.04 for copying previous glycerol suppression. Neither assay measures absolute lipolytic flux here.

## Can previous fat gain identify a storage limit?

The [storage model](../NutriForm/Insulin/Storage.lean) limits deposition by surplus energy, available adipose space and throughput. The [Lean proofs](../NutriForm/Insulin/IdentificationProofs.lean) show that a realized deposit bounds the available space from below under the model. Any two sufficiently large capacities give the same allocation. Direct estimates of maximum adipose storage capacity would require more measurements.

We tested a narrower implication using the 71 [diet histories](INTERVENTIONS.md). Calculate the earlier net DXA fat gain in grams divided by starting fat mass in kg and 14 days for NIH or 28 days for Bath. Total DXA fat change is a proxy for expansion. Its measurement does not distinguish depot quality or lipid overflow. Only 24 participants gained fat in the first interval.

The [threshold test](../NutriForm/Validation/ExpansionIR.lean) retains the trained diet forecast and adds a nonnegative correction on the log scale. For each threshold in 0, 0.5, 1, 2, 3, 4 and 6 g/kg/day, regress the source log residual on the positive part of gain rate minus threshold. Use equal study weights, unit slope penalty and no new intercept. Select the least penalized loss in the training studies. If responses tie, take the earliest threshold. The ledger displays all settings with the selected row flagged. A positive slope is a testable restriction, and a fitted zero can also reflect incompatible data.

| HOMA1-IR test | Selected threshold | Source people above threshold | Test people above threshold | MAE gain |
| --- | ---: | ---: | ---: | ---: |
| NIH processing | 4 | 1 | 1 | +0.0001 |
| NIH low-fat vs ketogenic | 3 | 5 | 1 | +0.0042 |
| Bath | 3 | 2 | 4 | −0.0001 |

The gain was negligible and the fitted threshold rests on very few people. There is no defensible individual capacity estimate here. Biomarkers, intervention, sensor timing and fat measurement methods differed across trials.
