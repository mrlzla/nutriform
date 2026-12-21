# Dietary 18:2, blood EPA and later cardiovascular death in the same participants

**The added measurements did not reliably improve prediction.** In the primary excluded survey cycle, the EPA model reduced mean squared probability error by 0.0000118. Its estimated sampling SE was 0.0000385. The ARA/EPA model improved by 0.0000174 with an estimated SE of 0.0000394. These small changes are too uncertain to establish predictive value. Neither estimate measures a mediated effect.

[Protocol](OMEGA_CVD_PLAN.md) · [Lean models](../NutriForm/Validation/OmegaJoint.lean) · [All 120 fits and tests](omega-joint.csv) · [Sensitivity errors](omega-joint-uncertainty.csv) · [Clinical evidence](OMEGA_CVD.md)

## Data and timing

NHANES day-one dietary recalls cover the preceding day. Blood was collected at examination. Only survival was measured prospectively in this analysis. The main panel requires ages 40–79, positive fatty-acid subsample weights and measured EPA, arachidonic acid (ARA), linoleic acid (LA) and DHA, eligible death linkage, complete clinical covariates and a reliable day-one recall. EPA, LA, ARA and DHA concentrations are in µmol/L. Serum and plasma are different specimen types. We did not calibrate a conversion between them.

| Cycle and assay | Aged 40–79 | Assayed | Linked with outcome | Clinical data | Day one | Two recalls | Deaths of interest, day-one sample |
|---|---:|---:|---:|---:|---:|---:|---:|
| [2003–04 plasma](https://wwwn.cdc.gov/nchs/data/nhanes/public/2003/datafiles/SSFA_C.htm) | 2,782 | 1,005 | 1,002 | 935 | 910 | 861 | 17 |
| [2011–12 serum](https://wwwn.cdc.gov/Nchs/Data/Nhanes/Public/2011/DataFiles/FAS_G.htm) | 3,240 | 1,363 | 1,361 | 1,280 | 1,180 | 1,092 | 9 |
| [2013–14 serum](https://wwwn.cdc.gov/Nchs/Data/Nhanes/Public/2013/DataFiles/FAS_H.htm) | 3,463 | 1,440 | 1,438 | 1,381 | 1,282 | 1,176 | 12 |

Outcome is death attributed to heart disease or cerebrovascular disease (001 or 005) within 54 months of the examination in the [2019 public mortality linkage](https://www.cdc.gov/nchs/data/datalinkage/public-use-linked-mortality-files-data-dictionary.pdf). The window keeps follow-up comparable across cycles. Other deaths are noncases. Public files can include perturbed follow-up and cause information. See the [linkage description](https://www.cdc.gov/nchs/data/datalinkage/public-use-linked-mortality-file-description.pdf). The outcome excludes nonfatal events and differs from coronary death alone. Participants with prior disease remain in the main panel. We separately restricted to participants without reported prior coronary disease, heart attack or stroke.

[DR1TP182](https://wwwn.cdc.gov/Nchs/Data/Nhanes/Public/2013/DataFiles/DR1TOT_H.htm) measures octadecadienoic acid. Its share of energy is 900 × grams / kcal. This proxy includes 18:2 isomers and does not measure habitual LA or specify a particular oil. A single high recall may be atypical. The two-day sensitivity uses the energy share calculated from the mean nutrient amounts. It omits people with incomplete second recalls. Neither analysis captures supplements as fully as food and supplement records together.

## Fitting and testing

The primary calibration used 2,090 people with 26 deaths from the first two cycles. No test-cycle person or outcome was used to fit it. We also rotated the excluded cycle. Only the 2013–14 exclusion is a forward-in-time comparison. These cycles of the same survey are not independent replications in different populations.

The linear target is log(EPA / 50). The binary target uses logistic regression. Coefficients except the intercept receive an L2 penalty of one. Context includes age, sex, BMI, systolic pressure, current smoking, reported diabetes, prior vascular history, log calories, protein and alcohol energy shares, total fat, fat other than saturated fat and 18:2, 18:3 and log-transformed preformed EPA+DHA. Holding fat and its other components fixed makes a five-percentage-point increase in 18:2 an approximate replacement of saturated fat. That contrast need not be feasible for every participant. The 10% indicator replaces the continuous term and has a different interpretation. The diet by marine interaction uses the product of the centered dose and log((1 + 10 × grams EPA+DHA)/2).

The blood terms are log(EPA / 50) or log(ARA/EPA / 15). Their predictions are conditional on having measured blood lipids. ARA/EPA is a substrate ratio and cannot stand in for oxylipin measurements. Main fits use WTSAF2YR or WTFAS2YR, normalized within each cycle. Source cycles contribute equally. Precision estimates use stratified deletion of one masked PSU, inflating the remaining units in that stratum and recomputing the fit and holdout difference. These are exploratory design sensitivities for complete cases. They do not correct dietary misclassification, missingness, specimen differences or unmeasured confounding. Estimates should not be read as national prevalence.

## Primary holdout

| Cardiovascular mortality predictor | Brier × 1,000 ↓ | ROC AUC ↑ | Mean predicted risk |
|---|---:|---:|---:|
| Clinical and dietary context | 7.104 | 0.832 | 0.691% |
| Context plus 18:2 | 7.105 | 0.829 | 0.693% |
| Context plus 10% energy indicator | 7.102 | 0.832 | 0.691% |
| 18:2 and marine intake interaction with main effects | 7.102 | 0.824 | 0.683% |
| Context and 18:2 plus measured EPA | 7.093 | 0.831 | 0.680% |
| Context and 18:2 plus measured ARA/EPA | 7.087 | 0.842 | 0.672% |

Weighted observed risk was 0.712%. Lower Brier scores are better. The AUC measures ranking, not calibration. Only 12 events contribute to discrimination in the primary holdout. The slight EPA gain versus diet disappeared when the 2003–04 cycle was held out. The ratio gain reversed when the 2011–12 cycle was held out.

The training coefficient for 18:2 predicting log EPA was +0.0080 (delete-PSU SE 0.0468) per five percentage points of energy. It was −0.0653 without survey weights. For the high-dose indicator, the weighted slope was −0.0025 (SE 0.0528). In the primary holdout, adding continuous dietary 18:2 changed log EPA MSE from 0.340450 to 0.340443. Adding EPA to the death model changed the dietary coefficient from +0.0751 to +0.0786. The estimate shifted sign in other training samples. Comparing coefficients across logistic models is not a mediation estimator. The fitted slopes cannot rule out a dietary effect.

## Reproduction

Run `make prepare-omega-joint` with the Python dependencies to fetch and verify 30 public inputs. For cached replay use `python3 -B scripts/prepare_omega_joint.py --offline`. Only the ignored analysis table contains participant measurements. No identifiers or individual predictions enter the public exports.

```sh
lake build
.lake/build/bin/nutriform omega joint > data/build/omega-joint/scores.csv
cmp data/build/omega-joint/scores.csv docs/omega-joint.csv
OPENBLAS_NUM_THREADS=1 python3 -B scripts/audit_omega_joint.py
```

[Source hashes](../data/curated/sources/omega-joint.sha256) · [Panel preparation](../scripts/prepare_omega_joint.py) · [Independent optimizer, AUC and jackknife checks](../scripts/audit_omega_joint.py). Lean returns a fit only after exact rational arithmetic bounds the distance of its coefficients from the penalized optimum, and a death risk only when the bound on its rounding and fitting error is below 10⁻⁷. The 120 certified fits take about 15 seconds on 24 cores and several minutes on one. The statistical audit independently fits all 120 combinations in Python. Its numerical agreement checks do not certify the study assumptions.
