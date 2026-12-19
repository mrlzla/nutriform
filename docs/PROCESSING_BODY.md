# Food processing, energy intake, and body composition

See the [six adaptation models and their excluded-study results](ADAPTIVE_PROCESSING.md) for the next set of tests.

When a diet changes eating rate or the energy density of the food people eat, it can change daily intake. This benchmark tests the next step, from a sustained intake contrast to changes in scale weight and whole-body fat mass. The fitted rule greatly overpredicts the 56-day weight contrast in UPDATE. Fat-mass error is lower than a zero-effect comparator when the held-out studies supply their reported intake, and the ordering changes across the intake sensitivity ranges.

## Calibration and held-out trials

Each row uses the difference in change between diet periods, oriented as UPF minus the comparison diet. A positive value can mean more gain or less loss. Durations are days per diet period and exclude washout. The predictors and outcomes are published group estimates.

| Trial and role | Days | Participants | Intake contrast (kcal/day) | Weight contrast (kg) | Fat-mass contrast (kg) | Source |
| --- | ---: | --- | ---: | ---: | ---: | --- |
| Hall 2019, calibration | 14 | 20, inpatient | +508 | +1.80 | +0.70, DXA | [Hall et al., Figure 3 and Results](https://pmc.ncbi.nlm.nih.gov/articles/PMC7946062/) |
| Hamano 2024, held out | 7 | 9, inpatient | +813.5 | +1.10 | +1.10, bioimpedance | [Hamano et al., Figure 2A/B/D](https://dom-pubs.onlinelibrary.wiley.com/doi/full/10.1111/dom.15922) |
| UPDATE 2025, held out | 56 | 50, intention-to-treat in a free-living trial | +327.3, self-reported | +0.96 | +0.98, bioimpedance | [Dicken et al., Table 2 and Diet intake and adherence](https://pmc.ncbi.nlm.nih.gov/articles/PMC12532614/) |

Hall’s rounded arm changes give +1.80 kg for weight (`+0.9 − (−0.9)`) and +0.70 kg for DXA fat mass (`+0.4 − (−0.3)`). The study found a relationship between sodium intake and changes in weight and fat-free mass. Hamano reports a 95% confidence interval of 0.20 to 2.0 kg for the weight contrast and −0.02 to 2.1 kg for the fat-mass contrast. In UPDATE, both arms lost weight. The reported weight and fat-mass contrasts reverse the signs in Table 2, which presents minimally processed minus UPF. The trial detected a diet-order effect on its primary percentage weight-change endpoint. Food diaries were completed by 32 participants on the minimally processed diet and 35 on the UPF diet. [Hall Results](https://pmc.ncbi.nlm.nih.gov/articles/PMC7946062/), [Hamano Figure 2B](https://onlinelibrary.wiley.com/doi/pdfdirect/10.1111/dom.15922#page=6), [UPDATE Results](https://pmc.ncbi.nlm.nih.gov/articles/PMC12532614/)

## Intake-to-mass model

For `d` days and a mean difference of `q` kcal/day, the model multiplies the two Hall mass contrasts by `d × q / (14 × 508)`. This gives 0.253 kg of scale weight and 0.0984 kg of fat mass per 1,000 additional reported kcal. The fitted 1.10 kg fat-free residual at the Hall contrast may include water and glycogen. The coefficients describe the net short-term response to reported intake, incorporating whatever differences in expenditure, absorption, and fluid balance were present in the calibration.

- **Reported intake.** Supply the held-out trial’s intake contrast and duration. This tests transfer conditional on intake observed during the trial. The ranges use Hamano’s published 342.4–1,284.7 kcal/day intake confidence interval and UPDATE’s diary estimate ±1.96 × 110.2 kcal/day. They omit uncertainty in the Hall fit and measurement error in the mass outcomes.
- **Hall intake.** Use 508 kcal/day in both held-out trials, with each trial’s own duration. This tests the full diet-label-to-intake-to-mass rule using only the exposure direction and duration from the held-out trial. The benchmark reports a fixed point scenario.

## Held-out predictions

All masses are in kg. Brackets show the range from varying the intake input.

| Study | Endpoint | Observed | Reported intake | Hall intake |
| --- | --- | ---: | ---: | ---: |
| Hamano 2024 | Weight | +1.10 | +1.44 [0.61, 2.28] | +0.90 |
| Hamano 2024 | Fat mass | +1.10 | +0.56 [0.24, 0.89] | +0.35 |
| UPDATE 2025 | Weight | +0.96 | +4.64 [1.58, 7.70] | +7.20 |
| UPDATE 2025 | Fat mass | +0.98 | +1.80 [0.61, 2.99] | +2.80 |

| Endpoint | Zero-effect MAE | Reported intake MAE | Reported intake error range | Hall intake MAE |
| --- | ---: | ---: | ---: | ---: |
| Weight | 1.03 | 2.01 | 0.31–3.96 | 3.22 |
| Fat mass | 1.04 | 0.68 | 0.11–1.44 | 1.29 |

The mass response and the transported daily intake both contribute to the large UPDATE weight error. Even with the reported intake, the center prediction is 3.68 kg above the observed contrast. The design offers one training trial and two held-out trials. Diets, setting, follow-up, and composition methods vary, and the trials cannot identify which of those differences explains the prediction errors.

## Texture mechanism check

RESTRUCTURE randomized 41 completers to slow- and fast-eating diets, both predominantly UPF, for 14 days each. The slow diet reduced intake by 369 kcal/day (95% CI 221 to 517). Applying the unchanged Hall rule gives a slow-minus-fast change of −1.31 kg in weight and −0.51 kg in fat mass. The paper reports a nonsignificant weight contrast (`P = 0.316`) and a 0.43 kg fat-mass reduction on the slow diet. The latter is described as a within-diet change, while the benchmark needs the slow-minus-fast difference in changes. The two diets are outside the UPF-versus-comparison contrast definition, so the trial is interpreted here as a texture mechanism check and excluded from the scored study set. [Forde et al., Table 3 and Figure 6](https://pmc.ncbi.nlm.nih.gov/articles/PMC13084570/)

The calibration estimates a trial-level energy-to-mass association. The texture trial supports the intake link under a targeted manipulation. Acute meal experiments, gut assays, and food chemistry assays lack comparable longitudinal mass outcomes. The model covers short trial horizons and carries no estimated coefficients for individual additives, clinical outcomes, or body-fat distribution.

The study rows and exact arithmetic are in [`NutriForm.Validation.ProcessingBody`](../NutriForm/Validation/ProcessingBody.lean). Build with `lake build NutriForm.Validation.ProcessingBody` from the repository root.
