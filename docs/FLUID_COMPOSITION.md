# Dynamic body composition

[Sodium, potassium, sweat and systolic pressure](SALT_RESPONSE.md)

`NutriForm.Validation.FluidComposition` takes daily energy, carbohydrate and sodium intake together with a reference maintenance expenditure, reference carbohydrate and sodium intake, and opening fat mass. `State.rested` initializes a schedule, `step` advances one day, `run` returns every daily ledger, and `project` returns the closing state for a constant diet. Intake is absolute in kcal/day, g/day of carbohydrate, and mg/day of sodium. Output mass is in kg, and `State.massChange` reports change against the same baseline reference. `suites` exposes the three controlled-feeding comparisons.

## Daily state and balance

Scale-weight change is the sum of changes in fat, hydrated lean tissue, glycogen, glycogen-associated water and extracellular water. The model starts with 0.5 kg of glycogen and zero water deviation. It assigns 2.7 kg of water per kg of glycogen and 4,200 kcal/kg to the glycogen itself. The lean tissue compartment includes its ordinary hydration and excludes the explicitly modeled glycogen and extracellular fluid compartments. [Hall et al. 2011 model appendix](https://www.niddk.nih.gov/-/media/Files/BWP/Hall_Lancet_Web_Appendix.pdf).

With carbohydrate ratio `r` relative to the reference, the glycogen pool moves halfway each day toward `max(0, 0.5 + g × (r − 1)/(r + 1))`. Extracellular water moves three-fifths of the remaining distance each day toward `n × (sodium change in g/day + 4 × (r − 1))`. The latter carbohydrate term represents carbohydrate-associated changes in renal sodium excretion. The rational saturation and one-day relaxation are approximations to the published continuous equations. [Hall et al. 2011 model appendix](https://www.niddk.nih.gov/-/media/Files/BWP/Hall_Lancet_Web_Appendix.pdf).

The expenditure ledger reuses the thermic, resting and activity terms from [AdaptiveEnergy](ADAPTIVE_ENERGY.md). Hydrated lean tissue contributes to the resting mass cost and all compartments contribute to the movement mass cost. The daily intake minus expenditure goes first to glycogen change. The remainder is partitioned between fat and hydrated lean tissue using the current fat mass `F`, with a lean energy fraction that approximates `C/(C + F)`, where `C = 10.4 × 1100/9300 kg`. The fraction is truncated at four decimal places for exact rational evaluation. The energy densities of 9,300 and 1,100 kcal/kg retain the project's adaptive baseline conventions. The sum of expenditure and changes in stored fat, lean tissue and glycogen energy equals the day's intake deviation exactly. [Hall et al. 2011 model appendix, equations 3 and 5](https://www.niddk.nih.gov/-/media/Files/BWP/Hall_Lancet_Web_Appendix.pdf).

## Calibration and excluded studies

The fit uses only these study-level weight differences. It estimates the sodium coefficient first, then holds it fixed while estimating the glycogen coefficient.

| Calibration | Data and objective | Fit |
| --- | --- | --- |
| DASH-Sodium | Table 2 low-minus-high weight contrasts of −0.17 and −0.26 kg after four weeks under the DASH and control diets. Least squares on `n` from 0 to 0.2 kg per g/day in 0.0025 increments. Sodium menu levels of 1150 and 3450 mg/day at 2100 kcal/day scale with the high-sodium calorie provision. The modeled intake contrast uses the reported +6.13 and +14.09 kcal/day and holds carbohydrate fixed. | `n = 0.085 kg per g/day`. Predicted contrasts −0.22 and −0.20 kg. [Juraschek et al. 2020, Methods and Table 2](https://pmc.ncbi.nlm.nih.gov/articles/PMC7278848/#T2) |
| Hall 2015 | The controlled ward crossover reduced dietary carbohydrate or fat for six days. Both restriction menus provided 1918 kcal/day after a 2740 kcal/day reference diet. Carbohydrate was 350 g/day at reference, 140 on reduced carbohydrate and 352 on reduced fat. The fit minimizes absolute error on the reduced-carbohydrate minus reduced-fat scale-weight contrast, searching `g` from 0 to 0.70 kg in 0.01 increments. | `g = 0.26 kg`. Predicted contrast −0.552 kg against −0.55 kg observed. Absolute changes are underestimated by about 0.77 kg in each arm. Fat observations use the day-six DXA changes. [Hall et al. 2015, Tables 1–3](https://www.cell.com/cell-metabolism/fulltext/S1550-4131(15)00350-2) |

- **Hall 2016** follows the inpatient switch from a high-carbohydrate diet to an isocaloric ketogenic diet. Rows use the reported day-15 and day-28 changes in scale weight and DXA fat. The intervention provides 2738 kcal, 35.8 g carbohydrate and 4910 mg sodium per day. Reference carbohydrate and sodium are 338 g and 2665 mg/day. The trial already showed negative energy balance before the switch, so the model uses the pre-switch doubly labeled water expenditure of 2995 kcal/day as the reference expenditure and opens the switch with rested adaptation terms. The sensitivity scenarios use 2911 and 3079 kcal/day, corresponding to ±84 kcal/day from the reported pre-switch imbalance standard error. [Hall et al. 2016, Tables 1–2 and Figure 2](https://pmc.ncbi.nlm.nih.gov/articles/PMC4962163/#F2).
- **Buga 2021** contributes both randomized ketogenic diets with and without ketone salts at weeks two, four and six. Rows use changes from Table 3 means at interim visits and reported absolute changes at week six. Menus provide 1845 and 1752 kcal/day, 40 and 38 g/day carbohydrate, and 6100 and 2351 mg/day sodium. Reference expenditure is inferred from the protocol's 75% of estimated maintenance prescription. Reference carbohydrate and sodium are assumed at 260 g/day and 3000 mg/day because the pretrial diet composition was unavailable. The scenarios combine ±10% reference expenditure with 220 or 300 g/day carbohydrate and 2500 or 3500 mg/day sodium. [Buga et al. 2021, Methods and Tables 1–3](https://pmc.ncbi.nlm.nih.gov/articles/PMC8044842/#T3).

## Performance against adaptive expenditure

Both models use the same central reference and intervention calories. Fat-free observations are scale-weight changes minus DXA fat changes. Every study counts equally within a suite, so multiple visits within one study share its weight. The scenario interval bounds error across the supplied reference input alternatives, using independent row extrema and the central prediction.

| Excluded endpoint | AdaptiveEnergy MAE (kg) | Dynamic composition MAE (kg) | Scenario MAE bounds (kg) | Study wins |
| --- | ---: | ---: | ---: | ---: |
| Scale weight | 2.887 | 2.010 | 1.529–2.494 | 2/2 |
| Fat-free mass | 2.008 | 1.003 | 0.849–1.162 | 2/2 |
| DXA fat mass | 0.976 | 1.012 | 0.733–1.344 | 1/2 |

At day 15 of Hall 2016, the model predicts −1.19 kg of scale change and −0.21 kg of fat change. The study observed −1.60 kg and −0.20 kg, and `AdaptiveEnergy` predicts −0.37 kg and −0.32 kg. At week six of Buga 2021 the model predicts −3.20 and −3.33 kg of scale change against −7.30 and −8.00 kg observed. All tested reference input scenarios underestimate the week-six scale loss in both arms. [Hall et al. 2016](https://pmc.ncbi.nlm.nih.gov/articles/PMC4962163/#F2), [Buga et al. 2021](https://pmc.ncbi.nlm.nih.gov/articles/PMC8044842/#T3).

The calibration fits scale contrasts that mix tissue and fluid changes. The glycogen response depends on the specified hydration factor and carbohydrate-driven sodium response. Separate liver and muscle glycogen and visit-level fluid changes remain unverified. The model omits gut contents, exercise-driven glycogen use and direct effects of protein intake on tissue partitioning. The two excluded trials test transfer among short controlled feeding protocols with arm-level means. Individual trajectories and broader intake ranges remain unvalidated.
