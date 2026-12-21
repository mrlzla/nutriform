# Does high omega-6 intake cause cardiovascular disease by reducing EPA?

**We did not establish that causal pathway.** Higher linoleic acid (LA) can lower plasma EPA under controlled conditions. Higher EPA biomarkers were associated with fewer coronary deaths in many cohorts. The studies do not establish that the EPA changes induced by LA increased events. The effect of replacing saturated fat also differs from the effect of replacing a high-oleic oil or adding energy to an existing diet.

[Download the offline explorer](https://raw.githubusercontent.com/mrlzla/nutriform/main/docs/omega-heart.html) · [Analysis protocol](OMEGA_CVD_PLAN.md) · [Participant models](OMEGA_JOINT.md) · [Lipid mediator evidence](OXYLIPIN_EVENTS.md)

## What would identify the pathway?

We looked for a defined change in dietary LA, subsequent EPA or oxylipin measurements, and still later adjudicated events in the same participants. An indirect effect would additionally require adequate control of mediator–outcome confounding, well-defined substitutions and sufficient support for the exposure and mediator contrasts. Randomizing diet does not randomize the mediator.

| Link | Best direct evidence we found | What remains unknown |
|---|---|---|
| Dietary LA → EPA | [Sergeant et al.](https://pmc.ncbi.nlm.nih.gov/articles/PMC13259401/) compared target LA at 10% and 2.5% of energy, with similar alpha-linolenic acid (ALA). The week-12 EPA ratio was 0.70 (95% CI 0.56–0.87). | A short-term plasma difference does not show subsequent disease. In [Ramsden's migraine trial](https://www.bmj.com/content/374/bmj.n1448), the two high marine omega-3 arms had the same median red-cell EPA despite different LA. |
| Dietary LA → lipid mediators | In the same Sergeant trial the stimulated 5-HETE/5-HEPE ratio was 1.53 times higher (1.11–2.10). Arachidonic acid (ARA) alone was 0.95 (0.87–1.04). [Supplement S4–S5](https://pmc-oa-opendata.s3.amazonaws.com/PMC13259401.1/nutrients-18-01814-s001.zip) | A change in the denominator can move a ratio. Ex vivo stimulation, plasma concentrations and actual artery exposure differ. [Courville et al.](https://pmc.ncbi.nlm.nih.gov/articles/PMC10767670/) found that LA lowering alone did not lower the two studied ARA-derived endocannabinoids. |
| EPA → events | In the [19-cohort pooling project](https://pubmed.ncbi.nlm.nih.gov/27357102/) higher EPA was associated more consistently with lower fatal than total coronary risk. The published random-effects estimates per study SD were 0.91 (0.82–1.00) and 0.94 (0.87–1.02), respectively. | A biomarker SD is not a 30% plasma decrease. Background diet, disease, treatment, specimen and laboratory methods vary. |
| Oxylipins → events | In [Singapore](https://pmc.ncbi.nlm.nih.gov/articles/PMC4918858/) adjustment for oxylipin clusters did not substantially weaken the reported fatty-acid associations with acute MI. [The mediator review](OXYLIPIN_EVENTS.md) separates individual analytes and clinical outcomes. | We could not calibrate a replicated event model for the same stimulated 5-HETE/5-HEPE response. Other oxylipins predicting other endpoints cannot fill in this link. |
| Dietary LA → events in the same people | [MESA](https://pmc.ncbi.nlm.nih.gov/articles/PMC3886748/) had diet, blood fatty acids and 189 events in 2,837 adults. The extreme-quartile estimates differed for dietary LA and plasma phospholipid LA. Our [NHANES test](OMEGA_JOINT.md) uses 3,372 participants. | Near-concurrent diet and EPA prevent establishing mediator timing. A harmful pathway could be offset by other effects even if total risk were neutral. |

No effect of LA on disease is inferred by multiplying separate links. No 5–20% reversal score can resolve an unidentified causal pathway.

## Three empirical tests

### 1. Participant-level prediction

We calibrated on NHANES 2003–04 and 2011–12, then held out 2013–14. Of 1,282 test participants, 12 died from heart disease or cerebrovascular disease within 54 months. The dietary exposure is 18:2, a proxy for LA. The high-intake indicator used 10% of reported energy. It did not reliably predict lower EPA in this setting. Substantial noise in a single recall and heterogeneity across cycles limit comparison with a controlled feeding intervention.

The dietary mortality model's Brier score was 0.007105. Adding EPA gave 0.007093 and adding ARA/EPA instead gave 0.007087. Both improvements were smaller than their estimated survey-cluster SEs. The dietary estimate changed sign across training samples. The ratio is a precursor balance, not an assayed oxylipin. [Full fits](omega-joint.csv) · [Delete-PSU sensitivities](omega-joint-uncertainty.csv)

### 2. Published cohort transport

We used [20 dietary estimates](LA_DIET_EVENTS.md) from the printed dose-response plots for a five-percentage-point energy substitution of LA for saturated fat and [27 biomarker estimates](EPA_EVENTS.md) for a one-SD higher EPA measure. Sex strata and multiple samples from the same parent cohort are excluded together. The 40 held-out rows below are cohort–endpoint combinations. Several cohorts contribute to different endpoints or papers. The four tests are never combined as independent evidence of a chain.

| Estimate being predicted | Parent cohorts | Below / at / above one | No effect | Source mean | Cautious | Precision weighted |
|---|---:|---|---:|---:|---:|---:|
| Dietary LA and coronary events | 7 | 5 / 0 / 2 | **0.354** | 0.427 | 0.396 | 0.360 |
| Dietary LA and coronary death | 9 | 5 / 0 / 4 | **0.290** | 0.328 | 0.321 | 0.310 |
| EPA and total coronary disease | 13 | 8 / 0 / 5 | **0.217** | 0.242 | 0.238 | 0.221 |
| EPA and fatal coronary disease | 11 | 9 / 1 / 1 | 0.318 | 0.330 | 0.320 | **0.276** |

Entries are mean absolute errors of log relative-risk estimates, averaging equally over excluded parents. Within each parent we average log effects. The cautious forecast gives one extra source's weight to no effect. The precision sensitivity uses log CI width divided by 3.92 and averages stratum SEs conservatively for unknown dependence. One printed zero lower bound makes that parent unavailable for training in the precision sensitivity. All parent targets stay in the scores. Predicting an imprecisely estimated contrast is different from estimating a pooled effect. A null forecast winning on average does not prove a null biological effect.

[Farvid et al.](https://pubmed.ncbi.nlm.nih.gov/25161045/) report pooled RRs of 0.91 (0.87–0.96) for coronary events and 0.87 (0.82–0.94) for death with this substitution. Their attached dose-response figures instead report 0.89 and 0.90. [Reconciliation notes](LA_DIET_EVENTS.md) explain the mismatch. We used the rows that could be verified and did not add the narrative estimate as another cohort. A separate [30-study biomarker analysis](https://pubmed.ncbi.nlm.nih.gov/30971107/) found an inverse association between LA biomarkers and total CVD. These observational estimates cannot determine what very high doses do against other replacement foods.

### 3. The randomized trial signal most consistent with harm

We added an exploratory check after seeing [Ramsden et al., supplement Figures D and J, pp. 30 and 34](https://pmc-oa-opendata.s3.amazonaws.com/PMC4836695.1/ramc027623.ww1_default.pdf#page=34). The primary five-trial analysis gave a coronary death ratio of 1.13 (0.83–1.54). In the eight-trial sensitivity analysis, Figure J reports fixed-effect ratios of 1.33 (0.99–1.79) in three LA-only trials, 0.94 (0.77–1.15) in three LA plus ALA trials, and 0.72 (0.50–1.05) in two LA plus marine omega-3 trials. The heterogeneity test across these groups was p = 0.033. The eight-trial estimate was 0.99 (0.85–1.15). Risk ratios were substituted when hazard ratios were unavailable.

All three LA-only estimates exceeded one. The very small Rose trial had ratio 4.64 (0.58–37.15). Only Sydney's interval excluded one. Our [reconstruction](omega-subgroups.csv) changes from 1.33 to 1.17 without Sydney and 1.84 without Minnesota. Trial groups differ in background fat, other foods, dosing, participant risk and follow-up. Figure J places DART under LA plus ALA while Table L calls its omega-3 increase unknown. The reported LA dose meta-regression was inconclusive. The trials randomized diets internally, not the omega-3 composition across trial populations. Some overlap [earlier diet analyses](RELIABILITY_LIPIDS.md) with different follow-up or endpoint data.

We tested whether this published grouping predicted [each omitted trial](omega-trials.csv). Using only other trials in its group lowered log error from 0.562 to 0.533 compared with the overall training mean. Both lost to predicting no difference (0.473). With inverse-variance weighting, grouped error was 0.504 versus 0.497 without grouping. The broader [Cochrane review](https://www.cochrane.org/evidence/CD011094_omega-6-fats-prevent-and-treat-heart-and-circulatory-diseases) reported RR 0.97 (0.81–1.15) for cardiovascular events with low-certainty evidence. The grouped signal merits replication without assuming it establishes an EPA mechanism.

## How much survives hypothetical error?

A reversal swaps the comparator, negating the whole cohort's log RR. The probability p applies independently to each parent study. We enumerate every reversal pattern within each panel. For prediction, only training values change, never the held-out outcome. For direction, all studies in the panel vote once. Ties lose. Bold cells exceed 90% retention with a majority that survives any one omission. These probabilities are conditional on that simulation. They are not confidence levels or estimates of the prevalence of bad papers.

| Direction tested | 5% | 10% | 15% | 20% |
|---|---:|---:|---:|---:|
| Higher LA, lower EPA at comparable ALA in [three feeding contrasts](OMEGA_RESPONSE.md) | **99.28%** | **97.20%** | **93.93%** | 89.60% |
| Higher EPA, fewer coronary deaths | **99.94%** | **99.24%** | **97.03%** | **92.76%** |
| Higher EPA, fewer total coronary events | **95.45%** | 87.68% | 80.37% | 74.20% |
| LA replacing saturated fat, fewer coronary events | **97.95%** | **93.25%** | 87.41% | 81.31% |
| LA replacing saturated fat, fewer coronary deaths | 81.19% | 70.71% | 64.63% | 60.79% |
| Higher coronary death ratio in LA-only trials | **99.28%** | **97.20%** | **93.93%** | 89.60% |
| Both LA-only higher and other Figure J trials lower | **97.88%** | **92.12%** | 83.64% | 73.40% |

At 20%, weighted EPA–fatal CHD prediction error remains below the no-effect error (0.292 vs 0.318). In the other three observational panels, none of the estimators beats no effect at that rate. The grouped trial forecast at 20% also loses to no change (0.588 vs 0.473). The tested failures include no simulated shared assay error, systematic bias, other confounding or individual death relabeling.

[All cohort scores](omega-event-stress.csv) · [Trial scores](omega-trial-stress.csv) · [Trial omission sensitivity](omega-subgroups.csv). The simultaneous trial pattern combines the four negative point estimates and one exact null across both mixed categories solely for the sign check. The forecast uses the original three groups. These secondary checks were exploratory.

## Reproduce

On the build server run `lake build` and `lake test`. The aggregate imports are committed and require no private inputs. The [NHANES analysis](OMEGA_JOINT.md) has a separate preparation target.

```sh
nf=.lake/build/bin/nutriform
"$nf" claims reliability omega-events
"$nf" claims reliability omega-trials
python3 -B scripts/omega_event_stress.py
python3 -B scripts/omega_trial_stress.py
python3 -B scripts/omega_subgroups.py
python3 -B scripts/omega_heart_report.py
OPENBLAS_NUM_THREADS=1 PYTHONPATH=scripts python3 -B -m unittest test_omega_events
```

[Lean cohort exclusions](../NutriForm/Validation/OmegaEvents.lean) · [Lean trial transport](../NutriForm/Validation/OmegaTrials.lean) · [Checks](../scripts/test_omega_events.py). The archived numerical audits verify computations and splits. They do not prove causal identification. The key missing study is an independently replicated, controlled LA substitution with prespecified omega-3 exposure, repeated mediator assays before events, a comparable control oil and adjudicated cardiovascular follow-up.
