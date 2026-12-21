# Can biomarker changes predict an intervention’s clinical result?

**A cholesterol-only forecast missed the direction of harm in ILLUMINATE. Adding a separate blood pressure term reduced the size of that error, yet still predicted a benefit.** These are retrospective tests of transferred equations conditional on measured biomarker changes. They cannot identify mediation, prescribe a drug or estimate personal risk.

[Lean particle comparison](../NutriForm/Validation/ParticleTransport.lean) · [Lean intervention comparison](../NutriForm/Validation/InterventionTransport.lean) · [All held-out predictions](mechanism-results.csv) · [Earlier ApoB analysis](APOB.md)

## 1. Discordance between cholesterol content and particle burden

The inputs are achieved year-one LDL-C and ApoB in mg/dL and selected coronary composite hazard ratios from [Thanassoulis et al., Table 1](https://pmc.ncbi.nlm.nih.gov/articles/PMC4187506/). Follow-up durations are from [Khan et al., Table 1](https://pmc.ncbi.nlm.nih.gov/articles/PMC7489462/). Keep the original four calibration trials (4S, LIPID, AFCAPS/TexCAPS and HPS) and three exclusions (CARDS, SPARCL and JUPITER). These seven are reused from the prior ledger. The model here fits log hazard ratios rather than the earlier arithmetic hazard difference.

Each treatment change is treated minus control. At control composition, the LDL-C change predicted from ApoB is ΔApoB × control LDL-C / control ApoB. The residual is the measured cholesterol change minus that term. This is a proxy for discordance. Total ApoB includes other atherogenic particles, so the ratio cannot identify cholesterol per LDL particle directly.

We fit equal-trial least squares through zero. The two-predictor model first removes the training relationship between the composition residual and ΔLDL-C, then fits the remaining signal. A separate duration test multiplies the one-year ApoB gap by years as a constant-exposure scenario. The existing integrator handles actual measured histories.

| Predictor | Excluded mean absolute log error |
|---|---:|
| LDL-C change | 0.200 |
| ApoB change | 0.215 |
| LDL-C and composition residual | 0.287 |
| ApoB change times follow-up | 0.309 |

The composition model lost all three comparisons. This small, highly correlated set cannot rank LDL-C and ApoB for clinical care. In particular it does not test whether an individual whose LDL-C and ApoB disagree is at elevated risk. The [existing individual analysis](VASCULAR_RISK.md) addresses an adjacent question about other predictors at similar ApoB.

## 2. Transfer to nonstatin trials

We reuse the statin coefficients without learning from any of the following outcomes. The table shows ratios on their original scale for readability. The last column also applies a systolic pressure coefficient calibrated on [SPRINT, ACCORD BP and BPROAD](VASCULAR_RISK.md). All three interventions lower pressure. Applying their slope to a drug-induced increase extrapolates beyond those trials. The pressure term assumes additive effects on the log scale.

| Trial | LDL-C change | ApoB change | SBP change, mmHg | Observed | LDL only | ApoB only | ApoB + pressure |
|---|---:|---:|---:|---:|---:|---:|---:|
| [IMPROVE-IT](https://pubmed.ncbi.nlm.nih.gov/26039521/) | −12.8 | −11 | — | 0.936 | 0.918 | 0.888 | — |
| [FOURIER](https://pubmed.ncbi.nlm.nih.gov/28304224/) | −54.1 | −39.9 | — | 0.85 | 0.697 | 0.650 | — |
| [ODYSSEY Outcomes](https://pubmed.ncbi.nlm.nih.gov/30403574/) | −38.7 | −24 | — | 0.85 | 0.773 | 0.772 | — |
| [ILLUMINATE](https://pubmed.ncbi.nlm.nih.gov/17984165/) | −22.4 | −11 | +5.4 | 1.25 | 0.861 | 0.888 | 0.968 |
| [dal-OUTCOMES](https://pubmed.ncbi.nlm.nih.gov/23126252/) | 0 | 0 | +0.6 | 1.04 | 1.000 | 1.000 | 1.010 |
| [ACCELERATE](https://pubmed.ncbi.nlm.nih.gov/28514624/) | −29 | −14.6 | +1.2 | 1.01 | 0.824 | 0.854 | 0.871 |
| [REVEAL](https://pubmed.ncbi.nlm.nih.gov/28847206/) | −10.37 | −12 | +0.7 | 0.91 | 0.933 | 0.879 | 0.888 |

Lipid differences use [Khan et al.](https://pmc.ncbi.nlm.nih.gov/articles/PMC7489462/), with two special cases. Use zero for negligible dalcetrapib differences. For REVEAL, use the beta-quantified relative LDL-C difference of 17% times the baseline 61 mg/dL, as other assays can overstate the change. See [CETP lipids, Table 1](https://pmc.ncbi.nlm.nih.gov/articles/PMC9409323/) and [assay comparison](https://pubmed.ncbi.nlm.nih.gov/23172660/). Pressure inputs follow [CETP outcomes, Table 2](https://pmc.ncbi.nlm.nih.gov/articles/PMC6354546/), including the reported 5.4 mmHg rise in ILLUMINATE. They are approximate summaries with differing measurement windows and baseline adjustments. No pressure is assumed for the first three trials.

Different trials used different cardiovascular composites, populations, timings and effect measures, including a rate ratio in REVEAL. They are a transport stress test, not a pooled treatment effect. The dalcetrapib and evacetrapib intervals include one. A ratio just above one is not evidence of demonstrated harm.

Across seven trials the mean absolute log errors were 0.108 for predicting no change, 0.136 for LDL-C and 0.143 for ApoB. On the four CETP trials, adding pressure to ApoB reduced error from 0.146 to 0.115, improving all four errors. Predicting no effect on that subset still scores about 0.092. The combined model fails to predict the adverse direction in ILLUMINATE and the near-null ACCELERATE result. These failures limit deployment even when the comparison against ApoB alone passes a reversal stress test.
