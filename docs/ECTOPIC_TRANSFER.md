# Do liver or muscle fat measurements improve insulin resistance forecasts?

Adding entry liver fat to entry HOMA-IR increased prediction error in all four whole-study holdouts. Measuring how much liver fat changed also failed to improve predictions consistently. Within one exercise study, intramyocellular lipid mass and saturation added little to entry HOMA2 when transferring between the two cohorts. The direct tracer and clamp comparisons had at most eight matched participants per endpoint.

[Held-out results](ectopic-transfer.csv) · [Paired measurement summaries](ectopic-paired.csv) · [Direct outcome ranking](ectopic-direct-rank.csv) · [Preparation](../scripts/prepare_ectopic.py) · [Lean analysis](../NutriForm/Validation/EctopicTransfer.lean)

## Liver fat and fasting HOMA-IR

| Study held out | Paired records | No change | Entry HOMA-IR | Add entry liver fat | Add observed liver fat change |
|---|---:|---:|---:|---:|---:|
| Hall 2019 | 12 | **0.293** | 0.436 | 0.449 | 0.655 |
| Hall 2021 | 12 | 0.566 | **0.409** | 0.514 | 0.641 |
| Remie 2021 | 8 | **0.591** | 0.761 | 0.855 | 0.801 |
| Luukkonen 2020 | 8 | 0.993 | **0.756** | 0.914 | 0.874 |

Errors are mean absolute errors on log follow-up-to-entry HOMA-IR ratios. Each fitted model uses only rows from the other studies, with equal total weight per training study and ridge penalty 1 on slopes. The entry model fits the change in HOMA-IR from log entry HOMA-IR, with or without log entry lipid. The last column also uses the measured log follow-up-to-entry lipid ratio. It measures co-change after both visits. The CSV includes a source mean and an additional co-change model that uses the observed lipid ratio alone, along with bias, rank correlation, and the paired standard error of each MAE difference. The standard errors describe within-study variation among held-out participants.

The observed HOMA-IR change differed across interventions. It fell much more after the ketogenic diet in the Luukkonen study than during most of the other protocols. Mean IHL increased after cold acclimation. The models fit the same covariates across protocols, with neither a participant nor intervention indicator. In the sensitivity analysis excluding the positionally linked Luukkonen panels, adding entry liver fat improved MAE in one of the three holdouts. The log HOMA change shares its denominator with the entry predictor. Regression to the mean and entry measurement error can contribute to the apparent value of entry HOMA-IR.

## Tracer and clamp measurements

| Study and measure | Paired records | Mean before → after | Spearman correlation with liver fat change |
|---|---:|---:|---:|
| Remie, EGP suppression at low insulin | 8 | 41.59% → 41.89% | 0.455 |
| Remie, whole-body clamp Si | 7 | 0.02686 → 0.02600 | −0.108 |
| Luukkonen, fasting endogenous glucose production (EGP) | 8 | 922 → 715 μmol/min | 0.119 |

The response signs in these comparisons give positive values for lower suppression, lower Si, or higher basal flux. The Remie workbook has only the low-dose suppression series for this analysis. Si is insulin-corrected whole-body glucose disposal measured during a clamp. A lower basal EGP in the Luukkonen series describes lower fasting tracer flux. Insulin-mediated suppression requires a separate insulin challenge. Each of these direct outcomes comes from one study and has an endpoint-specific co-change summary.

We also checked whether HOMA-IR change scores fitted in other studies could rank the tracer and clamp outcomes in an excluded study. Spearman correlation for low-dose suppression rose from 0.262 with the entry HOMA-IR model to 0.571 after adding entry liver fat. The same scores gave −0.286 and −0.321 for Si. For basal EGP change, the correlation rose from 0.143 to 0.452 on the positionally linked Luukkonen records. These scores are calibrated to HOMA-IR change. The rank checks have no calibration in direct outcome units.

## Intramyocellular lipid and fasting HOMA2

| MISTY group held out | Paired records | No change | Entry HOMA2 | Add entry total IMCL | Add entry saturated IMCL fraction |
|---|---:|---:|---:|---:|---:|
| Athletes deconditioned | 23 | 0.151 | 0.139 | 0.143 | 0.138 |
| Type 2 diabetes group trained | 20 | 0.228 | 0.160 | 0.157 | 0.159 |

The other cohort supplies all coefficients for each direction. These are cohort holdouts within the same nonrandomized trial. Total lipid is the spectroscopic fractional lipid mass in vastus lateralis. Saturation is the fraction of the intramyocellular signal attributed to saturated lipid bonds. The table uses log HOMA2 change and the same ridge specification as the hepatic analysis. Adding observed total lipid change moved MAE from 0.143 to 0.142 for the athletes and from 0.157 to 0.166 for the diabetes group. Adding observed saturation change moved errors by less than 0.001 in either direction. A second public longitudinal cohort with a comparable muscle lipid measure and clamp outcome would be needed to test transfer between studies.

## Source records

- **Hall 2019.** The NIH inpatient crossover compared ultra-processed and unprocessed diets. `liverfat` SAS contains proton density fat fraction (PDFF), converted from fractions to percentages. First diet assignment comes from day in study and day on diet. We paired entry with the first-period diet observation and used the same diet keys for fasting labs. This avoids reusing the entry scan across the two feeding periods. Flags 6 and 36 in `bloodpartone` identify fasting glucose and insulin. Their product divided by 405 reproduces the reported HOMA-IR where available. [Article](https://pubmed.ncbi.nlm.nih.gov/31105044/) · [Public SAS archive](https://osf.io/khqug/).
- **Hall 2021.** The analogous comparison was animal-based ketogenic versus plant-based low-fat. The `liver` SAS table provides breath-hold MRS PDFF, and `labblood` provides the named fasting glucose and insulin assays. We omitted one LC-tagged scan on day 13, the same recorded day as the baseline scans. Other scan dates vary within the period, so the fat and fasting measurements are linked by participant and diet period. [Article](https://pubmed.ncbi.nlm.nih.gov/33479499/) · [Public SAS archive](https://osf.io/zdwqb/).
- **Remie 2021.** Figure 5 source data links before and after the ten-day cold-acclimation intervention by subject number. Supplemental Table 3 supplies fasting clamp-day glucose in mmol/L and insulin in mU/L, whose product divided by 22.5 gives HOMA1-IR. Figure 5 also supplies liver lipid from proton MRS, low-dose tracer EGP suppression and high-phase whole-body Si. The MRS measurement was only made before and directly after the intervention. [Article](https://www.nature.com/articles/s41467-021-21813-0) · [Source workbook](https://pmc-oa-opendata.s3.amazonaws.com/PMC7943816.1/41467_2021_21813_MOESM3_ESM.xlsx).
- **Luukkonen 2020.** The six-day ketogenic diet study publishes its raw figure values. IHTG comes from Figure 3, HOMA-IR from Figure 4 and basal EGP from Figure 5. The supplement has ten slots before and after in each panel, with scans missing in the same two slots at both visits. The glucose-insulin product agrees with the HOMA-IR values, and body weight is identically ordered in Figure 2 and Table 1. Cross-panel linkage uses the matching column slots. We repeat the main HOMA analysis using only studies with explicit participant IDs. [Article](https://pmc.ncbi.nlm.nih.gov/articles/PMC7132133/) · [Dataset S1](https://pmc-oa-opendata.s3.amazonaws.com/PMC7132133.1/pnas.1922344117.sd01.xlsx).
- **Mezincescu 2024.** The MISTY trial compared four weeks of deconditioning in endurance athletes and eight weeks of endurance training in participants with type 2 diabetes. The workbook provides repeated proton MRS muscle measurements and HOMA2-IR, joined by study ID across Tables 2 and 5. The muscle tests use the published fasting HOMA2-IR endpoint. [Article](https://www.nature.com/articles/s41467-024-47843-y) · [Public workbook](https://doi.org/10.6084/m9.figshare.24219934.v1).

Complete scan and assay pairs were required. The reports contain aggregate rows. The preparation script verifies the downloaded workbooks and reuses the repository's checksum-verified OSF archive reader. The Hall archives contain study-specific IDs and come from the same center, so independence of participant enrollment across those protocols cannot be established from the release. MyoGlu's clinical supplement gives aggregate measures and model output. The Bath challenge release provides meal responses and clinical markers for a different endpoint.

## Reproduction

Run `python scripts/prepare_ectopic.py` with `openpyxl`, `pandas`, and `requests` available. Then build `NutriForm.Validation.EctopicTransfer` with Lake and execute its `run : IO UInt32` entry point from the repository root. The paired input stays under ignored `data/build/ectopic/`. The public CSVs are generated by Lean.
