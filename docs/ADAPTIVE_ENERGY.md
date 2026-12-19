# Adaptive expenditure and body mass

A daily model tracks the thermic effect of food, the changing cost of maintaining and moving body mass, and two slower responses to sustained intake changes. In three independent feeding studies, adding the slower responses reduced mean absolute weight error from **2.78 to 1.95 kg** and increased fat-mass error from **0.46 to 1.49 kg**. In the two studies with comparable expenditure data, expenditure error fell from **165 to 134 kcal/day**. The adaptive model also reduced weight error versus the earlier Hall-based projection in two held-out ultra-processed food (UPF) trials. Each UPF prediction uses intake reported during the trial.

## Model and calibration

The input \(I\) is the daily change in metabolizable intake from pre-intervention maintenance, in kcal/day. All expenditure terms are changes relative to that same baseline. The daily calculation uses opening changes in fat \(F\) and fat-free mass \(L\), in kg.

| Expenditure component | Daily calculation in kcal/day |
| --- | --- |
| Thermic effect of food | \(0.136 I\) during increased intake and \(0.10 I\) during decreased intake |
| Cost of maintaining and moving the changed mass | \(3.2F + 22L + 10(F+L)\) |
| Resting metabolic adaptation | Previous value plus one seventh of the difference from the current target |
| Spontaneous activity-related adaptation | Same update with its own target |

Each target is proportional to the signed intake change, with separate coefficients for increased and decreased intake. The calculation subtracts total extra expenditure from intake to obtain kcal stored or mobilized. It assigns approximately 50% of gained mass to fat and 85.5% of lost mass to fat, with respective energy densities of 9,300 kcal/kg fat and 1,100 kcal/kg fat-free mass. At zero change in intake the two slower terms decay to zero, while the expenditure attributable to accumulated mass persists. The existing values for resting tissue costs and the approximate one-week adjustment timescale come from published energy-balance models. The movement slope of 10 kcal/kg/day is a fixed modeling assumption. [Hall and Chow, Appendix A](https://pmc.ncbi.nlm.nih.gov/articles/PMC3127505/), [Hall, adaptive thermogenesis](https://pmc.ncbi.nlm.nih.gov/articles/PMC2838532/), [Racette et al., methods](https://pmc.ncbi.nlm.nih.gov/articles/PMC3287353/)

- **Increased intake.** Levine's 16 volunteers received an extra 1,000 kcal/day for 56 days. Table 1 shows differences of +554 kcal/day in total expenditure, +79 in resting expenditure and +136 in the thermic effect of food. Weight rose 4.7 kg. The reported 389 kcal/day stored as fat corresponds to about 2.34 kg. Subtract modeled tissue-maintenance costs from resting expenditure to obtain the +19.6 kcal/day resting target. Subtract resting expenditure, food thermogenesis and the modeled cost of moving 4.7 extra kg from total expenditure to obtain the +292 kcal/day activity target. Total expenditure uses the direct before-and-after means in Table 1. [Levine et al., Table 1](https://doi.org/10.1126/science.283.5399.212)
- **Decreased intake.** In CALERIE phase 1, the baseline expenditure was 2,761 kcal/day and the estimated restriction was 24.9%, giving an approximate intake change of −687.5 kcal/day. At six months, total expenditure fell 314 kcal/day and resting metabolism accounted for 43% of that fall. Weight fell 8.6 kg and about 85.5% of lost mass was fat. With the assumed 10% food thermogenesis and the same residual calculations, the resting target is −84.1 kcal/day and the activity target is −24.2 kcal/day. The trial's estimated intake already incorporates expenditure and composition change, so the CALERIE rows are calibration checks. The adaptive model predicts a 205 kcal/day drop on day 30 and a 261 kcal/day drop on day 91, compared with reported decreases of 279 and 290 kcal/day at months 1 and 3. [Racette et al., Figure 2 and Results](https://pmc.ncbi.nlm.nih.gov/articles/PMC3287353/)

The activity terms represent expenditure residuals after accounting for resting costs and food thermogenesis. They can absorb changes in movement, movement efficiency, and errors in the other terms. Both calibration cohorts inform the partition and expenditure predictions. Their body-mass results therefore measure fit to the anchors.

## Independent feeding studies

The comparison model retains the same thermic effect, tissue partition and changing cost of mass, with both slower responses set to zero. Each study receives equal weight when computing mean absolute error, and the three Bray arms are averaged within their study. Expenditure comparisons average over the reported observation window during the model run.

| Study and arm | Intake change, kcal/day | Weight observed / adaptive / comparison, kg | Fat observed / adaptive / comparison, kg | Expenditure observed / adaptive / comparison, kcal/day |
| --- | ---: | ---: | ---: | ---: |
| Bouchard, 100 days | +840 | +8.10 / +7.46 / +11.36 | +5.40 / +3.72 / +5.66 | |
| de Boer, 56 days | −1,396 | −10.80 / −6.93 / −8.22 | −7.80 / −5.93 / −7.03 | −382 / −467 / −267 |
| Bray, low protein, 56 days | +924 | +3.16 / +5.17 / +7.66 | +3.66 / +2.58 / +3.82 | +42 / +517 / +278 |
| Bray, normal protein, 56 days | +977 | +6.05 / +5.46 / +8.10 | +3.45 / +2.72 / +4.04 | +522 / +547 / +294 |
| Bray, high protein, 56 days | +904 | +6.51 / +5.06 / +7.50 | +3.44 / +2.52 / +3.74 | +454 / +506 / +272 |
| **Mean absolute error, adaptive / comparison** | | **1.95 / 2.78** | **1.49 / 0.46** | **134 / 165** |

Bouchard provided an extra 1,000 kcal on 84 of 100 days. The model spreads that energy across all 100 days. The subsequent report on the same twins supplies fat mass. De Boer compared the end of restriction with baseline, using the 4.2 MJ/day prescription and 10.04 MJ/day measured energy intake on the baseline diet. Participants followed the prescription at home for six of eight weeks. The study excluded two of fourteen participants for suspected non-adherence. The expenditure contrast uses the last two restriction days and the corresponding baseline chamber measurement. Bray's arm-specific intake and expenditure differences come from its main table, with expenditure measured by doubly labeled water during weeks 7 and 8. [Bouchard et al.](https://pubmed.ncbi.nlm.nih.gov/2336074/), [Bouchard et al., body composition follow-up](https://www.nature.com/articles/ijo201377), [de Boer et al., Tables 2 and 4](https://doi.org/10.1093/ajcn/44.5.585), [Bray et al., Table](https://jamanetwork.com/journals/jama/fullarticle/1103993)

The model underestimates weight loss in de Boer and fat gain in the twins. It predicts much larger expenditure increases than observed in Bray's low-protein arm and cannot distinguish how the protein doses affect weight and composition. The comparisons are descriptive retrospective holdouts. The estimated activity and resting responses have no independent component-specific validation here.

## Transfer to UPF trials

The main comparison uses the [prior Hall cumulative-intake projection](PROCESSING_BODY.md) as the baseline. Both models receive the reported intake contrast and duration. The adaptive prediction treats the difference as a single intake increase from maintenance. The response is asymmetric, so this is an exposure scenario whenever separate arm-specific changes from maintenance are unavailable. For example, putting both UPDATE arms below maintenance while keeping the same 327.3 kcal/day difference gives +1.62 kg weight and +1.39 kg fat with the adaptive model. The observed loss on both UPDATE arms and the use of food diaries make that trial's exposure especially uncertain. [Hamano et al., Figure 2](https://doi.org/10.1111/dom.15922), [Dicken et al., Table 2 and Supplementary Table 9](https://pmc.ncbi.nlm.nih.gov/articles/PMC12532614/)

| Trial and endpoint | Observed, kg | Adaptive, kg | Mass feedback plus thermic effect, kg | Prior Hall model, kg |
| --- | ---: | ---: | ---: | ---: |
| Hamano, 7-day weight | +1.10 | +0.79 [0.33, 1.25] | +0.94 | +1.44 |
| Hamano, 7-day fat | +1.10 | +0.39 [0.17, 0.62] | +0.47 | +0.56 |
| UPDATE, 56-day weight | +0.96 | +1.83 [0.62, 3.04] | +2.71 | +4.64 |
| UPDATE, 56-day fat | +0.98 | +0.91 [0.31, 1.51] | +1.35 | +1.80 |
| **Weight mean absolute error** | | **0.59** | **0.96** | **2.01** |
| **Fat mean absolute error** | | **0.39** | **0.50** | **0.68** |

The adaptive model still overpredicts UPDATE's weight contrast by 0.87 kg at the reported intake. Both models underestimate Hamano's fat-mass contrast, which was measured by bioimpedance and had a 95% confidence interval of −0.02 to +2.1 kg. The brackets vary only the intake contrast, using the published Hamano interval or the UPDATE diary estimate plus or minus 1.96 standard errors. The intervals omit uncertainty in the expenditure parameters, time course, partition, and outcomes. Across these scenarios the weight error is 0–1.42 kg and the fat-mass error is 0.24–0.80 kg. The point-estimate fat-mass ordering can reverse within those bounds. Comparisons with the prior model also change the mass partition, and the mass-feedback comparison isolates the contribution of the slower terms. Glycogen, water, sodium, protein-specific effects, and changes in voluntary exercise are outside this model. [Hamano et al.](https://doi.org/10.1111/dom.15922), [Dicken et al.](https://pmc.ncbi.nlm.nih.gov/articles/PMC12532614/)

## Reproduction

Build the [Lean module](../NutriForm/Validation/AdaptiveEnergy.lean) with `lake build NutriForm.Validation.AdaptiveEnergy`. The guards check the daily energy ledger, neutral and signed inputs, decay, schedule equivalence, and study separation. The model takes signed daily intake changes from maintenance. For a varying schedule, `run` returns the closing state and expenditure ledger for each day, and `step` continues from an existing state. `project` handles constant intake and `projectContrast` runs two separate constant-intake arms.

```lean
import NutriForm.Validation.AdaptiveEnergy

open NutriForm.Validation

#eval AdaptiveEnergy.project 7 813.5
#eval AdaptiveEnergy.projectContrast 56 (-172.7) (-500)
#eval (AdaptiveEnergy.suites.getD []).map (fun s => Benchmark.score s.test)
```
