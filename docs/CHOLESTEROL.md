# Dietary fat substitution and LDL cholesterol

Additional endpoints are documented in [ApoB exposure](APOB.md), [plaque trajectories](PLAQUE.md) and [dairy matrix](DAIRY_MATRIX.md).

**Audit finding.** The previous formula treated a difference in percentage changes as a final ratio. It also recomputed production and clearance from the directed swap each time. Starting at 3.000 mmol/L, the original DIVAS MUFA swap and its reverse returned 3.0495. The revised estimator uses a common reference level for each diet. The [Lean proof](../NutriForm/Validation/CholesterolProofs.lean) checks reciprocal changes for positive levels, and tests cover the three-diet path and the numerical round trip. Run `diet cholesterol` for the audit or [inspect oil processing](OILS.md).

`Insulin.Cholesterol.forecast baselineLdl reference candidate` returns the
steady-state LDL-C proxy and its change in mmol/L. Supply a positive reference
LDL-C and the three fatty-acid shares as percentages of total dietary energy,
in SFA, MUFA, PUFA order. For example, an exchange of 8% of energy from SFA
to MUFA changes `⟨17, 11, 4⟩` to `⟨9, 19, 4⟩`. At a reference LDL-C of
3 mmol/L the fitted change is −0.309 mmol/L. The comparison assumes matched
calories and broadly stable intake outside the exchange. The function checks
nonnegative shares, sums up to 100%, a change of at most 12 points for each
class, an actual increase and decrease among classes unless the diets are identical, and an absolute change of at most 1.5 points in the sum of the three
classes. The latter accommodates small differences in reported trial intakes.
Use the endpoint for linoleic-acid-rich PUFA exchanges like those in the trials.

## ApoB-100 turnover

Hepatic secretion enters the VLDL pool. Shares of VLDL exits enter IDL and LDL.
A share of IDL exits enters LDL. Remaining exits from those precursor pools
clear from plasma. LDL leaves via receptor-mediated and background rates.
`step` returns the updated pools, hepatic secretion, system clearance,
production into LDL and receptor-mediated clearance for the supplied interval.
Pool units are common apoB units with one reference steady-state LDL pool equal
to 1. Every accepted step conserves apoB as previous amount plus secretion
minus clearance. The validity checks bound exits by the available donor pool.
A 1-hour (`1/24` day) step works for the reference rates.

`ratesFor` translates the substitution into relative production and clearance.
The effective LDL-directed shares of VLDL and IDL exits scale together with
production. The background part of clearance stays at 25% of the reference
LDL exit rate. The reference rates use tracer means of 7.79, 20.5 and 0.37
pools/day for VLDL, IDL and LDL and routing values 48.5%, 33.5% and 26.5%
for VLDL→IDL, VLDL→LDL and IDL→LDL. The tracer routing values are treated as
effective branch fractions for the reduced model. The resulting LDL equilibrium
ratio is the production ratio divided by the clearance ratio. The LDL-C
forecast uses this ratio with a constant cholesterol-to-apoB scale within
each comparison. Particle cholesterol loading, HDL metabolism, and cholesterol
synthesis, absorption and excretion are outside the modeled plasma pools.
[Drouin-Chartier et al., 2018, Table 3](https://doi.org/10.1093/ajcn/nqx013).

## Calibration

- Drouin-Chartier et al. measured apoB-100 turnover in 30 men with
  insulin-resistance-associated dyslipidemia in a double-blind randomized
  crossover feeding study. The 4-week substitution raised total PUFA from
  4.5% to 11.8% of energy. The reported LDL apoB-100 production change was
  −10.1%, used to set the relative production slope at −0.101/7.3 per point
  of added PUFA. The mean reported LDL fractional catabolic rate was 0.37
  pools/day on both diets. Precursor fractions and rates in the model use
  the SFA arm. [Drouin-Chartier et al., 2018, Tables 1 and 3](https://doi.org/10.1093/ajcn/nqx013).
- DIVAS randomized 202 adults at moderate cardiovascular risk to 16-week
  diets with SFA, MUFA, n-6 PUFA targets of 17:11:4, 9:19:4, and 9:13:10
  as percentages of energy. The two published relative LDL-C contrasts with
  SFA were −11.3 and −13.6 percentage points of change from baseline. SFA-arm
  LDL-C rose 9.8%. Treating these as differences in changes gives normalized
  response ratios of 0.985/1.098 and 0.962/1.098, or −10.29% and −12.39%.
  These are approximations constructed from rounded summaries. Baseline means
  differed across randomized groups. Neither ratio is a directly measured
  individual response or a raw ratio of end-of-study mean concentrations.
  The achieved SFA contrasts were larger, at 9.5 and 9.6 points. Given the tracer production slope, the two
  DIVAS contrasts determine the two clearance slopes algebraically. The fitted
  clearance response is a residual conditional on those assumptions. DIVAS
  supplies an LDL-C endpoint and does not resolve receptor kinetics.
  [Vafeiadou et al., 2015, Results and Fig. 2](https://pubmed.ncbi.nlm.nih.gov/26016869/), [full manuscript](https://centaur.reading.ac.uk/39975/), [Weech et al., 2014](https://pubmed.ncbi.nlm.nih.gov/24717370/).

For SFA, MUFA and PUFA percentages S, M and P, subtract one third of the mismatch
`S + M + P − 32` from each class. This projects the exchange onto the
constant-total plane, a modeling choice within the 1.5-point tolerance.
Use m and p for the corrected MUFA and PUFA offsets from 11 and 4.
Let production be `F = 1 − k p` and clearance be `C = 1 + a m + b p`.
The exposure index is `F/C`. The forecast multiplies the supplied LDL-C
by the candidate index divided by the reference index. If either diet has
a nonpositive factor the forecast fails. Particle routing is also checked
before simulating the one-hour steps. No measured apoB series was inferred
from the user-supplied LDL-C.

## External comparison

The simpler comparator fits a common saturated-fat slope using both
DIVAS contrasts. At the reference 17% SFA, one percentage point less SFA
corresponds to approximately 1.417% less modeled LDL-C. Its candidate and
reference levels are also divided to give a reversible comparison.

| Study and comparison | Observed relative change | ApoB proxy | SFA baseline |
|---|---:|---:|---:|
| RISSCI-1, lower vs higher SFA | −14.79% | −15.30% | −14.04% |
| Mensink–Katan, MUFA-rich vs SFA | −17.90% | −9.66% | −8.78% |
| Mensink–Katan, PUFA-rich vs SFA | −12.90% | −11.71% | −9.20% |
| Brassard, MUFA vs butter | −8.18% | −8.56% | −10.01% |
| Brassard, PUFA vs butter | −13.94% | −11.18% | −10.01% |

RISSCI-1 followed 109 men through two sequential, four-week diets. The achieved
shares were 19.1:11.1:3.7 and 8.9:13.4:11.1. The endpoint divides the reported
Friedewald LDL-C change of −0.50 mmol/L by the higher-SFA mean of 3.38 mmol/L.
[Koutsos et al., 2024, Table 1 and achieved intakes](https://doi.org/10.1016/j.ajcnut.2024.07.032).

Mensink and Katan studied 58 adults given a shared SFA-rich diet, then assigned
either a MUFA-rich or PUFA-rich diet for 36 days. Reported shares were
19.3:11.5:4.6 in the shared run-in, 12.9:15.1:7.9 during the MUFA phase and
12.6:10.8:12.7 during the PUFA phase. The contrasts share one study weight.
[Mensink and Katan, 1989, abstract](https://doi.org/10.1056/NEJM198908173210705).

The additional [Brassard et al. crossover, Tables 1 and 3](https://doi.org/10.3945/ajcn.116.150300) supplies two matched-fat contrasts from one cohort. The butter, MUFA and PUFA menus each provided 32% of energy from fat. The three fatty-acid class shares were 12.4/12.3/4.8, 5.8/19.6/4.8 and 5.8/12.6/11.5. We compare arm means 3.03 and 2.84 mmol/L to the 3.30 butter mean. Reversing the direction of a relative change requires changing the denominator. The cheese arm had slightly more SFA and MUFA than butter and unchanged PUFA. The model now declines such unmatched substitutions. Despite nearly equal saturated fat, mean LDL-C was 3.19 versus 3.30 mmol/L. A specific dairy matrix coefficient remains unidentified.

| Sensitivity analysis | Simple MAE | Detailed MAE |
|---|---:|---:|
| Previous estimator, DIVAS fit, two excluded studies | 3.1437 | 2.6696 |
| Revised estimator, same two excluded studies | 3.5816 | 2.6124 |
| Revised estimator, DIVAS fit, all three excluded studies | 3.3473 | 2.2633 |
| Revised estimator, same three tests, achieved SFA displacement sensitivity | 4.5590 | 3.7274 |
| Rotation of the original three studies, revised estimator | 3.9851 | 4.5639 |
| Rotation of all four studies, revised estimator | 3.3653 | 2.9149 |

Errors are percentage points with equal study weight. The achieved-dose sensitivity holds the reference fixed and replaces 9.5 points by MUFA or 9.6 points by the assigned 1:3 MUFA/PUFA mix. It does not reconstruct the complete measured diet. The fixed DIVAS fit has a ±25% LDL-response sensitivity envelope of 0.97–5.25 points. That range spans the simple comparator. Rotating exclusions refits the two coefficients via `C(candidate) = z × C(reference)`, where z is the production ratio divided by the observed response ratio. The full four-study result improves on average, while RISSCI-1 favors the simple model. The change in direction on adding Brassard makes study selection an important uncertainty. These checks are retrospective. Within-week particle trajectories, personal predictions and dietary effects on clinical events remain unvalidated.

## Longitudinal association with myocardial infarction

The event benchmark transfers the direction of the association between measured
apoB and subsequent myocardial infarction (MI). In 389,529 untreated primary
prevention participants in UK Biobank, the clinically and lipid-adjusted HR per
SD higher apoB was 1.27 (95% CI 1.15–1.40), over median follow-up of 11.1 years.
[Marston et al., 2022, Table 2](https://doi.org/10.1001/jamacardio.2021.5083).

The independent Copenhagen City Heart Study followed 9,231 asymptomatic
adults for 8 years and recorded 278 incident MIs. The HR comparing the upper
with the lower apoB tertile was 2.6 (95% CI 1.4–4.7) in women and 2.4 (95% CI
1.5–3.6) in men. The benchmark gives each direction a value of +1 and compares
the transferred UK Biobank direction with a no-association baseline of 0. Both
Copenhagen strata agree with the transferred direction. Because exposure
contrasts and adjustment models differ, the comparison supports direction
only. Simulated dietary LDL-C changes do not enter the event benchmark.
[Benn et al., 2007](https://pubmed.ncbi.nlm.nih.gov/17170368/).
