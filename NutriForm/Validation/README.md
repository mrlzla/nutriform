# Validation modules

Use this map to find the runtime estimator, the corresponding proof when available, and the inputs used by the Python cross-checks. The [evidence guide](../../docs/README.md) lists study reports and reproduction commands.

| Topic | Main implementation | Checks and proofs |
|---|---|---|
| Input and study selection | [Runtime TSV reader](InputTable.lean) · [Study metadata](StudyRegistry.lean) · [Meal inputs](MealInput.lean) | [Registry tests](../../scripts/test_study_registry.py) · [CLI regression tests](../../scripts/test_cli_review.py) |
| Trial effects | [Trial arms](TrialEffects.lean) · [Joint profiles](JointAssignment.lean) · [Heterogeneity](CausalHeterogeneity.lean) | [Assignment algebra](TrialEffectProofs.lean) · [Numerical comparisons](../../scripts/test_causal.py) |
| Mediation | [Sequential](SequentialMediation.lean) · [Joint](JointMediation.lean) · [Transport](MediationTransport.lean) | [Regression](MediationRegressionProofs.lean) · [Sensitivity](SensitivityProofs.lean) |
| Personal glucose | [Learning](PersonalGlucose.lean) · [Calibration](AdaptiveBands.lean) · [Coverage](LocalCoverage.lean) | [Replay and exclusions](ReplayProofs.lean) · [Band rank and window timing](BandProofs.lean) |
| Metabolic response | [Pancreatic gains](PancreasTransfer.lean) · [Adipose](AdiposeLong.lean) · [Tracers](TracerIR.lean) | [Gains](PancreasProofs.lean) · [Grid search](AdiposeGridProofs.lean) · [Disposal](DisposalProofs.lean) |
| Numerical methods | [Shared statistics](../Statistics.lean) · [Ordinary](RegressionCheck.lean) · [Weighted](VerifiedLinear.lean) · [Logistic](CertifiedLogistic.lean) | [Ordinary](RegressionProofs.lean) · [Weighted](VerifiedLinearProofs.lean) · [Logistic](CertifiedLogisticProofs.lean) |
| Prediction and uncertainty | [Intervals](Prediction.lean) · [Calcium](CalciumUncertainty.lean) · [Event replay](EventUncertainty.lean) · [Tissue profiles](TissueKinetics.lean) | [Interval scores](PredictionProofs.lean) · [Calcium](CalciumProofs.lean) · [Standard errors](EstimateProofs.lean) · [Tissue fits](TissueFitProofs.lean) |
| Ward intake | [Online updates](PersonalIntake.lean) · [Posterior estimates](AdaptiveIntake.lean) | [Online systems](PersonalIntakeProofs.lean) · [Predictive means and SDs](AdaptiveIntakeProofs.lean) |
| Long-term outcomes | [Diabetes](IncidentDiabetes.lean) · [Cardiovascular](VascularRisk.lean) · [Plaque](ArteryTransfer.lean) | [Audit commands](../CLI/Logistic.lean) · [Independent refits](../../scripts/test_logistic.py) |

## Changing study definitions

The [curated study directory](../../data/curated/studies/) contains both fitted coefficients and reviewed study designs. Lean embeds design tables at build time. Python preparation checks the same definitions using [study_registry.py](../../scripts/study_registry.py). Rebuild Lean and rerun the affected preparation and tests after editing the tables.

- [Trial arms](../../data/curated/studies/trial-arms.tsv) specify visits, participant counts and earlier assignments that must match. [Trial contrasts](../../data/curated/studies/trial-contrasts.tsv) specify comparison arms, joint assay profiles and the two studies eligible for heterogeneity transfer. Reordering primary contrasts cannot silently substitute a different study.
- [Joint mediation](../../data/curated/studies/joint-mediation.tsv) references component pathways from the [single-marker registry](../../data/curated/studies/mediation-paths.tsv).
- [Oral assays](../../data/curated/studies/pancreas-assays.tsv), [clamps](../../data/curated/studies/pancreas-clamps.tsv) and [Oxford stages](../../data/curated/studies/pancreas-oxford.tsv) specify coverage, training roles and dose increments where relevant.
- [Adipose visits](../../data/curated/studies/adipose-meals.tsv) set the repeated meal schedule and optional glycerol comparison. [Glucose studies](../../data/curated/studies/sensor-studies.tsv) map source readers to cohort names.

A new data source still needs a reader and an explicit analysis plan. The registries cannot establish that two assays or study endpoints are interchangeable.
