# Diet assignment, liver fat and insulin resistance

Wang et al. compared two weeks of a low-carbohydrate diet with a low-calorie diet in adults with or at high risk for metabolic dysfunction-associated steatotic liver disease (MASLD). Supplementary Table 2 provides mean values before and after each diet. Liver fat, fasting glucose, body weight and fat mass reconcile with the separately published pooled means. The fasting insulin and HOMA-IR summaries disagree across the two tables, so the arm-level values for those outcomes are unsuitable as validation targets. [Trial report](https://doi.org/10.1371/journal.pone.0345338), [Supplementary Table 2](https://doi.org/10.1371/journal.pone.0345338.s003), [Pooled Table 2](https://doi.org/10.1371/journal.pone.0345338.t002)

| Endpoint | Low-calorie change | Low-carbohydrate change | Low-carbohydrate minus low-calorie change | Published time-by-arm p |
| --- | ---: | ---: | ---: | ---: |
| Hepatic triglycerides by MRI-PDFF, percentage points | −2.6 | −1.7 | +0.9 | 0.255 |
| Fasting glucose, mmol/L | −0.1 | −0.3 | −0.2 | 0.160 |
| Body weight, kg | −2.1 | −2.8 | −0.7 | 0.242 |
| Total fat mass, kg | −1.5 | −1.3 | +0.2 | 0.695 |

These are differences of rounded group means. The published interaction tests come from a two-way mixed ANOVA and are carried through as reported. The report describes 1:1 block randomization with five low-carbohydrate assignments followed by five low-calorie assignments in each block. This loading order limits what can be inferred separately from time or enrollment order. Both arms received active diets, and comparisons between them were supplementary. The arm-level liver fat response measures bulk hepatic triglyceride content. Fat mass and the supplementary visceral fat score come from bioimpedance. The study has no timed beta-cell secretion data, C-peptide, intramuscular lipid or tissue DAG and ceramide measurements. [Trial report and design](https://doi.org/10.1371/journal.pone.0345338), [CONSORT flow diagram](https://doi.org/10.1371/journal.pone.0345338.g001)

## Cross-table reconciliation

The supplement reports 23 low-calorie and 24 low-carbohydrate participants. Its insulin and HOMA-IR footnote restricts those endpoints to 19 and 22 participants, matching the pooled table's reported n=41. Lean reweights the arm means by each endpoint's sample sizes and checks each visit against the pooled paper value. Both sets of means are shown to one decimal, so a discrepancy of at most 0.1 can arise from rounding. Participant-level data would be needed to reproduce the analyses or resolve any differing sample definitions. [Arm means and contrasts](causal-lipids-wang.csv), [Pooled checks](causal-lipids-wang-audit.csv)

| Endpoint | Reweighted arm baseline → follow-up | Published pooled baseline → follow-up |
| --- | ---: | ---: |
| Fasting insulin, µU/mL | 17.805 → 14.900 | 17.7 → 12.9 |
| HOMA-IR | 4.429 → 2.963 | 4.5 → 3.3 |

The published HOMA-IR means come from the HOMA-IR row. Multiplying average fasting glucose by average fasting insulin would give a different quantity, even for the same people. The discrepancy shown here is between a reported pooled mean and the participant-count-weighted reported arm means for the same endpoint. The visceral fat score has no corresponding row in pooled Table 2. DataCite lists the linked Texas Data Repository deposit as CC0, but its landing page and API returned HTTP 403 during retrieval. The available arm means give neither participant linkage nor the within-person liver fat and resistance covariance. [Arm supplement](https://doi.org/10.1371/journal.pone.0345338.s003), [Pooled table](https://doi.org/10.1371/journal.pone.0345338.t002), [DataCite metadata](https://api.datacite.org/dois/10.18738/T8/FZ4T6F), [Dataset deposit](https://doi.org/10.18738/T8/FZ4T6F)

## Participant data search

| Study | Measurements and design | Public source checked |
| --- | --- | --- |
| Fasting-mimicking diet, NCT02158897 | Baseline and post-diet liver fat, visceral and subcutaneous adipose tissue, and pancreatic fat for 15 MRI volunteers | The Figshare workbook contains individual rows. Five of the volunteers originally assigned to control had both MRIs around the switched fasting-mimicking diet, after their control interval. All 15 MRI pairs correspond to exposure to the diet. In the worksheet for Figure 2, ten rows have an explicit numerical HOMA-IR pair, and two have both hepatic fat and HOMA-IR pairs. The publication's figure caption lists 11 for HOMA-IR. [Paper](https://doi.org/10.1038/s41467-024-45260-9), [Workbook](https://doi.org/10.6084/m9.figshare.24915063) |
| NAFLDiet, NCT04527965 | One-year parallel diet trial, including MRI liver fat, fasting insulin and HOMA-IR | The downloaded publisher workbook contains arm and subgroup summaries. The paper requires a project plan and prior Swedish Ethical Review Authority approval for pseudonymized rows. [Paper and source data](https://doi.org/10.1038/s41467-025-65613-2) |
| Colorado exercise and weight-loss trial, NCT03077360 | Randomized exercise, diet-induced weight loss, or delayed control with paired muscle subcellular DAG and sphingolipids plus glucose clamps | Participant data are available from the corresponding author upon request. [Paper](https://pmc.ncbi.nlm.nih.gov/articles/PMC13690500/) |
| LIPOGAIN-2, NCT02211612 | Randomized saturated versus polyunsaturated fat overfeeding with MRI liver fat and adipose depot size, circulating ceramides and an adipose tissue sphingolipid subset | Participant data are available upon request. A later analysis also specifies controlled access for linked participant data. [Trial report](https://doi.org/10.1210/jc.2019-00160), [Data availability in follow-up analysis](https://www.nature.com/articles/s41591-024-03124-1#Sec17) |
| CALERIE 2, NCT00427193 | Randomized caloric restriction with circulating ceramide species, oral glucose tolerance, insulin and C-peptide | Participant-level data require an NIA Aging Research Biobank study application. The paper analyzes plasma, so tissue lipid information remains missing. [Paper](https://doi.org/10.1038/s41467-026-74468-0), [NIA repository](https://www.nia.nih.gov/research/resource/calerie-intensive-intervention-database) |
| Copenhagen protein restriction, NCT06267235 | Studies 2 and 3 measured glucose clamps after five weeks of low protein and after a further five weeks of habitual higher protein | The public workbooks include clamp series. The five-week diet periods follow a fixed order in each cohort. Study 1 randomized the order of two acute meals. [Figure 1 and methods](https://doi.org/10.1038/s42255-025-01236-7) |

The search did not verify a downloadable trial with repeated linked liver fat, muscle fat, tissue DAG and ceramide, adipose, and insulin/C-peptide measurements. Even with linked assays, a diet assignment contrasts the total effects of the two diets. Estimating an effect mediated by a tissue lipid would require temporal coverage and assumptions about what drives changes in both the lipid and insulin resistance.

## Reproduction

Run `python scripts/prepare_causal_lipids.py` from the repository root. The script verifies the two publisher files, reads the published means, interaction p-values and endpoint counts, and writes an aggregate input table under `data/build/causal-lipids/`. Use `--offline` to reuse verified cached files. The Lean entry point is `NutriForm.Validation.CausalLipids.run`. It computes the arm changes and the pooled checks and writes both aggregate CSVs under `data/build/reports/`.
