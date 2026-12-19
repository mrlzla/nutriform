# Daily adaptation of insulin response

`NutriForm.Insulin.Adaptation` carries four quantities between days. Each day supplies a `Context.Session` and signed net energy in kcal/day. `roll` checks the opening memory and session, then returns the closing memory. A schedule can mix activity, rest, short sleep, recovery sleep, energy surplus and energy deficit. The accepted sleep opportunity is 4–12 hours in bed. The other session limits match `Context.Session.valid`.

Use `Memory.rested` for the neutral opening condition. Apply `settings base memory` to the same unadapted base settings at each call. If the preceding night is known when the day opens, use `settings base (overnight memory session.sleepHours)`. Call `roll` with the original opening memory so the night counts once. The helper `runDay` follows this convention, applying the exercise contraction signal and incremental expenditure in the third of four six-hour blocks. Its signed surplus is `4 * u.net - session.cost`. Use `runSchedule` for the closing tissue and memory trace. For a schedule with different inputs per block, a caller can use `roll`, `settings` and `activeSettings` directly and pass the sum of the actual block energy balances to `roll`.

## Daily update

The exercise stimulus is gross MET × kg × hours for non-sitting sessions and zero for sitting. The ledger continues to add only the incremental cost above sitting. The stimulus for adaptation is capped at one full dose per 350 kcal of exercise. The response coefficients leave the energy ledger unchanged.

| Memory | Range | Daily update before clipping |
| --- | ---: | --- |
| Residual exercise | 0–1 | 0.375 × previous + exercise dose |
| Fitness | 0–1 | (27/28) × previous + exercise dose / 14 |
| Sleep debt | 0–9 h | 0.9 × previous + 8.5 h − sleep opportunity |
| Surplus | 0–2 | (6/7) × previous + surplus dose / 7 |

The surplus dose is the positive part of signed net kcal/day divided by 1,250, capped at 2. At maintenance or deficit the surplus memory decays at the same rate. Fitness is a bounded response state with a slower decay than the residual effect. Its units are dimensionless and it has no direct mapping to measured aerobic capacity.

For debt `D = sleepDebt / 4.5`, surplus (S), residual (R) and fitness (F), the equations multiply the original response settings by

- Hepatic factor ( [1-(1-36/44)D]/[1+1.081S] )
- Peripheral factor ( [1+0.3375R+0.175F][1-(1-325/407)D][1-0.106S] )

The hepatic coefficient affects suppression of glycogen release in `Dynamics`. The peripheral coefficient affects glucose uptake and carbohydrate oxidation. The post-exercise carryover is peripheral in this formulation. Acute contraction uses the session's fuel share and affects only its active block.

The proofs establish bounded updates and validity of successful schedules, positivity of both controller factors, validity of resulting `Dynamics.Settings`, neutral rested settings, the quiet-day decay equations, strict sleep-debt reduction when a positive debt is followed by at least 8.5 hours of opportunity, accumulation under repeated exercise, and exact energy conservation of any successful `runDay`.

## Human study anchors

Each calibration targets a ratio within a study. The input dose is a reported protocol level where available. Model coefficients and retained fractions are scenario parameters.

| Study and endpoint | Experimental contrast | Observed ratio | Model |
| --- | --- | ---: | ---: |
| [Newsom et al.](https://pmc.ncbi.nlm.nih.gov/articles/PMC3747878/), clamp glucose disposal per steady-state insulin | 350-kcal session at 50% peak oxygen uptake, measured about 19 hours later vs no session | 1.350 | 1.350 |
| [DiPietro et al.](https://pubmed.ncbi.nlm.nih.gov/16141382/), high-dose clamp glucose utilization | 9 months at 4 × 300 kcal/week and 80% peak oxygen uptake, measured about 72 hours after exercise vs pretraining | 1.210 | 1.210 |
| [Donga et al.](https://pure.amsterdamumc.nl/en/publications/a-single-night-of-partial-sleep-deprivation-induces-insulin-resis/), inverse clamp EGP and clamp glucose disposal | 4 vs 8.5 hours in bed for one night | 0.818, 0.799 | 0.818, 0.799 |
| [Brøns et al.](https://pmc.ncbi.nlm.nih.gov/articles/PMC2697306/), inverse fasting hepatic insulin resistance index | 5 days at +5.9 MJ/day (about +1,410 kcal/day), with 60% of energy from fat | 0.604 | 0.604 |
| [Tam et al.](https://pmc.ncbi.nlm.nih.gov/articles/PMC2927938/), clamp glucose infusion per kg fat-free mass | 28 days at +1,250 kcal/day with 45% of energy from fat | 0.896 | 0.895 |

The exercise recurrence uses a one-day residual retention of 3/8. This approximates the ratio of excess glucose disposal above the untrained mean at 38 vs 14 hours in a small detraining study, (7.78 − 6.80) / (9.40 − 6.80) ≈ 0.377, in mg/kg/min. It transfers an apparent decay observed in trained men to the short-lived state. The dose rule predicts the same ratio for Newsom's second 350-kcal arm. That arm's point estimate was 1.20 with (P=0.17), so the dose rule misses the within-study point estimate and lacks an intensity term. [Oshida et al.](https://pubmed.ncbi.nlm.nih.gov/1752716/) · [Newsom et al.](https://pmc.ncbi.nlm.nih.gov/articles/PMC3747878/)

The fitness gain and the residual gain jointly reproduce Newsom's first arm and DiPietro's high-intensity arm. The modeled training calendar uses 38 weeks of four consecutive exercise days followed by three rest days, then four sessions and two additional rest days. This approximates the reported frequency and interval to measurement. The training days within a week, the 27/28 retention and the 1/14 accumulation scale are assumptions. DiPietro's authors allow a persisting transient response as an explanation for the ~72-hour result. The estimate does not identify a physiological fitness rate. [DiPietro et al., methods and discussion](https://doi.org/10.1152/japplphysiol.00474.2005)

The sleep gains reuse Donga's clamp means of 3.6 vs 4.4 for EGP and 40.7 vs 32.5 for disposal, in µmol/kg lean mass/min. The 9-hour debt ceiling and 0.9 daily retention specify an assumed accumulation and recovery curve beyond the single-night contrast. The hepatic surplus slope rounds the slope that reproduces (68.7/113.7) after Brøns' reported exposure. The peripheral surplus slope rounds the value that reproduces (48.9/54.6) after Tam's exposure, with values in µmol/kg fat-free mass/min. The 6/7 daily retention is a scenario choice. These feeding studies change energy and diet composition together, and Tam's cohort also gained weight. [Donga et al.](https://pure.amsterdamumc.nl/en/publications/a-single-night-of-partial-sleep-deprivation-induces-insulin-resis/) · [Brøns et al.](https://pmc.ncbi.nlm.nih.gov/articles/PMC2697306/) · [Tam et al., study results](https://digital.library.adelaide.edu.au/items/9c597c00-f221-4f62-961b-89602e29505b/full)

## Study-level holdout

The original `Context.sleepSettings` is the comparison. It uses only the last night's sleep opportunity, with longer nights evaluated at 8.5 hours. For a post-exercise or overfeeding measurement, its memory-free multiplier is 1. Both versions use within-study ratios, with the control or preintervention measurement as denominator for sensitivity and the reciprocal for hepatic resistance readouts. For Rao, each model simulates or evaluates both the control and restriction sleep schedules. For Ness and Buxton, the baseline 10-hour sleep condition maps to ordinary rested values. EGP is endogenous glucose production, GDR is glucose disposal rate, and SI is insulin sensitivity.

| Held-out endpoint | Observed | Adaptation | Old |
| --- | ---: | ---: | ---: |
| [Kirwan et al.](https://pmc.ncbi.nlm.nih.gov/articles/PMC2711659/), 40 mU/m²/min clamp GDR | 1.451 | 1.416 | 1.000 |
| [Kirwan et al.](https://pmc.ncbi.nlm.nih.gov/articles/PMC2711659/), 1,000 mU/m²/min clamp GDR | 1.168 | 1.416 | 1.000 |
| [Buxton et al.](https://pmc.ncbi.nlm.nih.gov/articles/PMC2927933/), clamp SI after 7 nights of 5 h | 0.890 | 0.597 | 0.843 |
| [Ness et al.](https://pmc.ncbi.nlm.nih.gov/articles/PMC6620653/), IVGTT SI after 5 nights of 5 h | 0.620 | 0.597 | 0.843 |
| [Ness et al.](https://pmc.ncbi.nlm.nih.gov/articles/PMC6620653/), IVGTT SI after another 2 nights of 10 h | 0.612 | 0.801 | 1.000 |
| [Rao et al.](https://pmc.ncbi.nlm.nih.gov/articles/PMC4399283/), clamp peripheral SI after 5 nights of 4 vs 8 h | 0.710 | 0.657 | 0.817 |
| [Rao et al.](https://pmc.ncbi.nlm.nih.gov/articles/PMC4399283/), inverse clamp EGP in the same comparison | 1.579 | 0.694 | 0.835 |
| [Smith et al.](https://pmc.ncbi.nlm.nih.gov/articles/PMC3733854/), inverse hepatic fasting index after one surplus day | 0.761 | 0.906 | 1.000 |
| **Mean absolute ratio error** | | **0.234** | **0.296** |

Kirwan's seven daily 60-minute sessions were mapped to 30 minutes at the Context cycling MET and 30 minutes at the brisk walking MET for 90.3 kg, about 442 kcal gross per session. This is a modeled exposure estimate. The two clamp ratios divide 2.67 by 1.84 and 8.84 by 7.57 mg/kg/min. The single peripheral multiplier cannot account for the difference between the two insulin doses. The study also reported a reduction from 1.15 to 0.46 mg/kg/min in residual hepatic glucose production at the lower clamp dose, a change the exercise pathway here does not model. [Kirwan et al., clamp results](https://pmc.ncbi.nlm.nih.gov/articles/PMC2711659/)

Ness' IVGTT values use 3.80 and 3.75 relative to 6.13 in the study's minimal-model SI units. The model captures lingering impairment after the two recovery nights and overstates the improvement across those nights. Buxton's clamp measure showed a smaller loss in healthy men under a longer restriction protocol. Hepatic suppression in Rao was 88% vs 92% with (P=0.053). Residual EGP decreased from 0.30 to 0.19 mg/kg/min, so both models fail the direction of that point contrast. Small residual EGP in the denominator makes the inverse ratio sensitive to measurement variation. [Ness et al.](https://pmc.ncbi.nlm.nih.gov/articles/PMC6620653/) · [Buxton et al.](https://pmc.ncbi.nlm.nih.gov/articles/PMC2927933/) · [Rao et al., Table 2](https://pmc.ncbi.nlm.nih.gov/articles/PMC4399283/)

Smith's mean exposure was 14,625 vs 11,094 kJ, a difference of about 844 kcal using 4.184 kJ/kcal. The model underestimates the hepatic change from this one balanced surplus day. For the Brøns calibration cohort, which supplied only the hepatic target, clamp disposal changed from 12.23 to 11.78 mg/kg fat-free mass/min (p = 0.41) and the model predicts a peripheral ratio of about 0.94. Endpoints in this comparison include clamp, fasting-index and IVGTT proxies. The reported error is a descriptive mean across eight endpoints from five studies, with repeated endpoints sharing cohorts. It measures transfer of response ratios and has no patient-level uncertainty estimate. Studies with joint changes in physical activity, sleep and surplus would be needed to test the model's multiplicative combination. [Smith et al.](https://pmc.ncbi.nlm.nih.gov/articles/PMC3733854/) · [Brøns et al., Table 2](https://pmc.ncbi.nlm.nih.gov/articles/PMC2697306/)

## Reproduction

Run `lake exe nutriform ir adapt` for the eight tests and the example schedule. For a combined intervention see the [feeding and recovery guide](TRANSFER.md).

Build `lake build NutriForm.Insulin.AdaptationProofs` from the NutriForm directory and evaluate the results with Lean.

```lean
import NutriForm.Insulin.Adaptation

open NutriForm.Insulin.Adaptation

#eval IO.println summary
#eval IO.println demo
```

The example runs three exercise days with surplus and 5 hours in bed, followed by two rest days at maintenance and 10 hours in bed. Closing sleep debt reaches 9 hours on day 3 and falls to 4.44 hours by day 5. Residual exercise falls from 1 to 0.141 and fitness from 0.188 to 0.175 over the same interval. Tissue energy rises by 1,213.33 kcal across the three surplus days and is stationary across the last two days. The trace displays closing response factors for use by a subsequent block or day.
