# Sodium, potassium and systolic blood pressure

Adding an inverse potassium term reduced leave-one-study-out mean absolute error from 1.85 to 1.73 mmHg across seven randomized trial cohorts. It improved magnitude in four cohorts and lowered directional agreement from seven of seven cohorts to six of seven. In Berry 2010 all three potassium interventions had positive systolic point estimates with confidence intervals spanning zero. The extended model predicted decreases for all three. Both models substantially underestimated the pressure reduction in the Indian salt-substitution trial. [Berry et al.](https://doi.org/10.1017/S0007114510002904) · [Yu et al.](https://doi.org/10.1093/ajcn/nqab054)

## Trial comparison

The response is the intervention-minus-comparator difference in systolic blood pressure (SBP) in mmHg. A decrease is negative and the null is zero. The exposure features are the differences in achieved 24-hour urinary sodium and potassium, both expressed in mmol per day. The model converts elemental grams using 22.98976928 mg/mmol for sodium and 39.0983 mg/mmol for potassium.

The sodium-only comparison fits `βNa × ΔurineNa`. The extended model fits `βNa × ΔurineNa − βK × ΔurineK`. Both fits go through zero, use identical training cohorts, and constrain their coefficients to be nonnegative. Before fitting, the direction constraints, trial list, endpoint selection, and exclusions were fixed. A randomized human crossover experiment found lower abundance of the sodium-chloride cotransporter and its phosphorylated form in urinary extracellular vesicles during potassium chloride supplementation. This supports investigating a renal potassium effect. The fitted potassium coefficient is a summary association across achieved exposure contrasts. It estimates neither transporter activity nor the magnitude of natriuresis. [Wu et al.](https://doi.org/10.1016/j.ekir.2023.03.011)

The [curated table](../data/curated/studies/salt-response.tsv) preserves published units and source locators. This convenience panel uses adult randomized comparisons with at least four weeks of intervention and numerical contrasts for both 24-hour urinary electrolytes and systolic pressure. The extraction uses the published adjusted contrast where available and reported group or period values otherwise.

| Study | Extracted comparison and endpoint |
| --- | --- |
| [DASH-Sodium](https://doi.org/10.1056/NEJM200101043440101) | Low versus high sodium within each assigned diet. Sodium and potassium use differences of the rounded arm means. Whole-diet comparisons were left out because they change many exposures. |
| [Berry 2010](https://doi.org/10.1017/S0007114510002904) | All three arms versus placebo, using differences of published urinary sodium geometric means and potassium arithmetic means, with 24-hour ambulatory SBP contrasts. |
| [Gijsbers 2015](https://doi.org/10.1017/S0007114515002986) | Sodium and potassium supplementation separately versus placebo, using the repeated-measures urinary and 24-hour ambulatory SBP contrasts. |
| [School-EduSalt](https://doi.org/10.1136/bmj.h770) | All adult family members, using adjusted differences in change over one school term. |
| [SSaSS](https://doi.org/10.1016/j.ahj.2019.12.020) | Mixed-model estimates from the three-year interim analysis of salt substitution. |
| [Salt Substitute in India](https://doi.org/10.1093/ajcn/nqab054) | Adjusted contrasts for salt substitution after three months. |
| [AppSalt](https://doi.org/10.1136/bmj-2021-066982) | All adult family members, using adjusted differences at 12 months. |

The main SSaSS report and the Gijsbers companion report reuse their respective trial populations. The China Rural Health Initiative worked in the same regions as SSaSS with closely related sampling frames, and participant overlap could not be ruled out. AppSalt represents the Action on Salt China programme here, for which the home-cook trial and town-level trial took place in overlapping regions and years. The Peru stepped-wedge trial reports sodium and potassium changes from baseline to study end, a different comparison from its randomized SBP estimate. The available TOHP potassium report gives significance for SBP without a numeric SBP contrast or complete electrolyte contrasts. Wu's mechanistic crossover used five-day periods. [SSaSS main report](https://doi.org/10.1056/NEJMoa2105675) · [Gijsbers companion report](https://doi.org/10.1038/jhh.2015.3) · [China Rural Health Initiative](https://doi.org/10.1371/journal.pone.0166620) · [Home-cook trial](https://doi.org/10.1136/bmj-2022-074258) · [Town-level trial](https://doi.org/10.3390/nu14214698) · [Peru stepped-wedge trial](https://doi.org/10.1038/s41591-020-0754-2) · [TOHP potassium trial](https://doi.org/10.1016/1047-2797(94)00053-V) · [Wu et al.](https://doi.org/10.1016/j.ekir.2023.03.011)

Each fit minimizes the sum of within-study mean squared errors with an entire study held out. The score averages absolute errors within each study before averaging across studies. Directional agreement requires correct signs in a strict majority of that study's contrasts. This keeps both shared-placebo contrasts and multiple feeding contrasts from receiving extra votes. The held-out scores condition on achieved urinary contrasts measured after randomization. They evaluate prediction across this small set of study-level exposure responses and do not identify an independent causal potassium effect, validate individual estimates, or pool intervention effects with sampling uncertainty. Differences in measurement protocols, diets, and follow-up limit comparability.

## Renal and sweat accounting

The ledger tracks sodium and potassium separately. For each electrolyte, net daily storage equals intake minus urinary excretion, sweat loss, and other losses. Sweat loss is sweat volume in litres per day multiplied by whole-body sweat concentration in mmol per litre. The residual presumes the supplied losses and intakes are measured over the same period. An exercise study measured both electrolytes with whole-body washdown and illustrates why sweat concentration and sweat volume are independent inputs. [Baker et al.](https://doi.org/10.1007/s00421-018-4048-z)

When net storage is set to zero, the ledger solves for the urine required by mass balance. A negative required excretion makes the proposed steady state infeasible. In the trial comparison the urinary exposures are measured directly. The study inputs do not supply a consistent sweat or fecal loss series, so no additional correction or fitted excretion fraction is applied.

For an illustrative scenario, use a reference intake of 100 mmol/day Na and 60 mmol/day K, and compare it with 80 Na and 70 K. The example uses 0.5 L/day of sweat at 20 Na and 4 K mmol/L and 5 mmol/day of other loss for each electrolyte in both arms. The reference urine required for steady state is 85 Na and 53 K mmol/day, and the intervention urine is 65 Na and 63 K mmol/day. If measured reference urine were 90 Na and 55 K instead, the ledger would record net storage changes of −5 Na and −2 K mmol/day.

| Relative sodium sensitivity | Scenario SBP change |
| --- | --- |
| 0.5× | −1.16 mmHg |
| 1× | −1.83 mmHg |
| 1.5× | −2.51 mmHg |

The table uses the descriptive full-panel slopes of 0.06719 for sodium and 0.04904 for potassium in mmHg per mmol/day. The multipliers act on the sodium slope only. The inputs and multipliers illustrate how the calculation works. The trial panel was used to fit cohort slopes, and it supplies no calibration for individual salt sensitivity, sweating, dynamic renal compensation, serum electrolytes, or blood pressure during exercise.
