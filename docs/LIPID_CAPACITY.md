# Adipose redistribution, muscle lipids and tissue insulin resistance

Adding visceral redistribution to total fat change lowered error in four of eight held-out study and tissue comparisons. Adding muscle DAG and ceramide changes to body-weight change lowered error for the two Dubé arms and for the two MISTY arm averages. The same extension increased error after metabolic surgery in Gancheva and across the 20 individual MISTY measurements.

[Lean analysis](../NutriForm/Validation/LipidCapacity.lean) · [Held-out predictions](mechanism-results.csv) · [Adipose storage model](../NutriForm/Insulin/Storage.lean) · [Biopsy assays and extraction](LIPID_SIGNALS.md)

## Adipose redistribution and tracer outcomes

The energy model fills available adipose space up to its deposition limit and allocates any remaining surplus to its other tracked store. Human imaging supplies a weaker observable quantity. We define visceral redistribution as `log(VAT_after / VAT_before) − log(fat_mass_after / fat_mass_before)`. A positive value means the visceral depot grew faster or shrank more slowly than whole-body fat. The ratio of fold changes cancels a fixed VAT mass-to-volume conversion. It measures the change in the distribution of stored fat. VAT remains an adipose depot and its expansion leaves the destination and rate of any ectopic deposition unknown. For example, mean abdominal subcutaneous fat increased from 4.1 to 5.4 kg in the Johannsen imaging subset. Deposition provides a lower bound on available storage in the energy model, and the maximum remains unidentified. [Storage identification](../NutriForm/Insulin/IdentificationProofs.lean), [Johannsen Table 1](https://doi.org/10.2337/dc14-0761)

The baseline uses observed log total-fat change. The extension adds observed visceral redistribution. We fit separate coefficients for liver, adipose and peripheral endpoints. Each arm contributes one row. Each training study receives equal total weight across its rows, with all arms and timepoints of an excluded study held out together. Both models estimate a free intercept and constrain all slopes to be nonnegative. They minimize weighted mean squared error plus `0.01 × sum(squared slopes)`. The lipid analysis below uses the same fitting rules.

| Endpoint | Excluded study | Contrasts | No change | Total fat | Add visceral redistribution |
| --- | --- | ---: | ---: | ---: | ---: |
| Hepatic | Johannsen | 1 | 0.197 | 0.113 | 0.191 |
| Hepatic | Magkos | 2 | 0.165 | 0.181 | 0.203 |
| Hepatic | Yoshino | 2 | 0.523 | 0.408 | 0.404 |
| Adipose | Magkos | 2 | 0.108 | 0.678 | 0.652 |
| Adipose | Yoshino | 2 | 0.718 | 0.579 | 0.556 |
| Peripheral | Johannsen | 1 | 0.054 | 0.236 | 0.334 |
| Peripheral | Magkos | 2 | 0.193 | 0.258 | 0.282 |
| Peripheral | Yoshino | 2 | 0.660 | 0.508 | 0.505 |

Errors are arm-level MAE in oriented natural-log fold change. Positive outcomes represent increased residual glucose or palmitate appearance under insulin, or decreased glucose disposal or infusion rate. The held-out measurements differ in protocol, insulin dose and outcome normalization. Each fold tests transport of the proxy across those differences. Co-changes use follow-up exposures and describe what happened during the intervention. They cannot forecast a response before those measurements arrive. Johannsen is the only depot study that induced fat gain. Its forecasts extrapolate from interventions aimed at weight maintenance or loss. The modest gains in Yoshino occur across larger changes than in the other studies. The adipose comparison has two studies and both arms of the same excluded study share a calibration.

- **Johannsen 2014.** Table 1 gives body fat mass and MRI visceral mass, residual endogenous glucose production (EGP) at the low dose, and glucose infusion rate during the higher clamp dose. Fat and clamp summaries cover 29 men during eight weeks of overfeeding. Abdominal depot estimates cover 26 of them. The high-dose infusion rate is a whole-body proxy for peripheral insulin action. Residual EGP at the high dose also changed, so the rate need not isolate muscle disposal. [Primary study](https://doi.org/10.2337/dc14-0761)
- **Magkos 2016.** Tables 1 and 3 give the weight-maintenance arm and the randomized arm at 5% weight loss. For liver and adipose we take the ratio of the residual fractions `100 − percent suppressed` for glucose and palmitate appearance. For peripheral action we invert the reported glucose disposal stimulation ratios. The visceral measure is intra-abdominal adipose tissue volume. The progressive weight-loss subset overlaps with the randomized weight-loss arm. [Primary study](https://doi.org/10.1016/j.cmet.2016.02.005)
- **Yoshino 2020.** Tables 1 and 3 give diet and Roux-en-Y gastric bypass arms after matched weight loss. For liver and adipose we take the ratios of glucose and palmitate appearance during stage 1 of the pancreatic clamp. For peripheral action we invert the stage 3 glucose disposal ratio. The visceral measure is intra-abdominal adipose tissue volume. [Primary study](https://doi.org/10.1056/NEJMoa2003697)

## Biopsy lipids and body-weight change

DAG and ceramide are bioactive lipid measures in the next part of the hypothesized pathway. Hepatic biopsy data in ter Horst link insulin-mediated suppression of tracer glycerol appearance to hepatic cytosolic DAG and associate cytosolic DAG with hepatic insulin resistance. The total liver DAG and ceramide associations in that cohort were weak. The muscle validation below tests observed biopsy DAG and ceramide changes as additions to observed log body-weight change. Weight is the load proxy available across these trials. Between the depot and biopsy series, no common cohort supplied both visceral redistribution and repeated tissue DAG and ceramide assays alongside the organ-specific tracer outcomes. The fits identify the two empirical contrasts separately. Estimating a numerical path from maximal adipose capacity through bioactive lipid formation to resistance would require that joint coverage. [Human liver tissue study](https://doi.org/10.1016/j.celrep.2017.05.035)

| Excluded study | Contrasts | No change | Body weight | Add DAG and ceramide |
| --- | ---: | ---: | ---: | ---: |
| Gancheva | 4 | 0.297 | 0.218 | 0.305 |
| MISTY | 2 | 0.059 | 0.058 | 0.040 |
| Dubé | 2 | 0.181 | 0.090 | 0.028 |

Gancheva and Dubé outcomes use inverse glucose-disposal sensitivity measures from clamps. MISTY uses fasting HOMA2-IR, which measures a different aspect of insulin action. The assays include lipid fractions and whole-muscle totals. The held-out Gancheva fold trained on both whole-muscle studies assigned a positive slope to DAG and predicted increased resistance at weeks 12 and 24. Observed resistance decreased at both visits. The two fits that trained on Gancheva used positive ceramide slopes and zero DAG slopes. In a separate check using only the two clamp studies, the biopsy terms left Gancheva MAE at 0.235 and lowered Dubé MAE from 0.163 to 0.039.

In MISTY, the model trained on Gancheva and Dubé gave MAE of 0.183 for body weight and 0.223 with lipids across the 20 individuals. The no-change MAE was 0.183. The paired change in MAE from adding lipids was +0.041 ± 0.028 using the participant standard error. Averaging to two arms masked this deterioration. This individual check applies coefficients fitted to study aggregates.

- **Gancheva 2019.** We average the paired changes from Figure 1 at each of four timepoints, for membrane DAG 18:1/18:1, lipid-droplet ceramide 18:0 and inverse clamp M. We use the sensitivity sample from the earlier lipid analysis, requiring M above 0.01 at both visits because one baseline M of 0.001 dominates ratio-scale estimates. This leaves 6, 4, 6 and 5 comparisons at weeks 2, 12, 24 and 52, with six people contributing across visits. Full-cohort paired percentage weight losses come from Table 1. The biopsy and clamp averages use the smaller complete-case samples. [Primary study](https://doi.org/10.1038/s41467-019-12081-0)
- **MISTY 2024.** Tables 1, 4 and 5 give weight, total DAG and ceramides in whole-muscle biopsies, and HOMA2-IR. We join by workbook participant ID and group, then average the within-participant changes in the 10 complete pairs per arm from the earlier lipid analysis. [Primary study](https://doi.org/10.1038/s41467-024-47843-y), [Public workbook](https://doi.org/10.6084/m9.figshare.24219934.v1)
- **Dubé 2011.** Table 1 gives mean weight before and after the interventions. Tables 2 and 3 give relative changes in total DAG and ceramide, and the abstract gives changes in glucose disposal. The model uses `log(1 + percent / 100)` for the relative changes. The trial had eight participants per arm. [Primary study](https://doi.org/10.1007/s00125-011-2065-0)

## Reproduction

`NutriForm.Validation.LipidCapacity.results` constructs the whole-study ledger in Lean. The study inputs are aggregate summaries in the module. Run `python scripts/audit_lipid_capacity.py --offline` to use the verified workbooks prepared by `python scripts/prepare_lipid_signals.py`, recalculate the biopsy study folds and check the participant-level MISTY and clamp-only results. Pass `--ledger docs/mechanism-results.csv` to compare the independent recalculation with the shared ledger. The terminal checks print aggregate results.
