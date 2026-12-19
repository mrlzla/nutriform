# Stanford oral glucose and insulin-suppression tests

Metwally et al. sampled venous plasma glucose for three hours after a 75 g oral glucose load. They measured insulin and C-peptide at 0, 15, 30, 60, 90, 120 and 180 minutes. On a separate visit, they infused octreotide, insulin and glucose for 240 minutes and averaged plasma glucose from minutes 210, 220, 230 and 240 to obtain steady-state plasma glucose (SSPG). Higher SSPG indicates lower insulin-mediated glucose disposal under this protocol. The paper's study classification used SSPG ≥120 mg/dL. [Metwally et al., Methods](https://www.nature.com/articles/s41551-024-01311-6#Sec13)

## Public analytic sample

| TSV cohort | Paper cohort | Participants | Venous samples | SSPG ≥120 mg/dL |
| --- | ---: | ---: | ---: | ---: |
| `metwally_initial` | 32 | 27 | 427 | 14 |
| `metwally_validation` | 24 | 17 | 271 | 7 |

The article's original archive has whole-study glucose measurements and initial-cohort metabolic indices. The authors' later filtered release provides a common roster of 44 participants with linked glucose and SSPG. The preparer uses this roster for both cohorts and reads the initial-cohort indices from the original archive. It checks matching SSPG across releases. The paper's home-CGM group includes five initial participants plus the 24 validation participants. Four of those five initial participants appear in the filtered release with a second clinical venous test linked to home monitoring. The preparer uses each person's initial venous visit or their validation venous visit, so that each person is counted once. [Original public archive](https://storage.googleapis.com/gbsc-gcp-project-ipop_public/metabolic_subphenotype_db/metabolic_subphenotypes_db.zip) · [Filtered release at the pinned revision](https://github.com/aametwally/Metabolic_Subphenotype_Predictor/tree/94d647944c001dfa34492fd593b6e4804c1f45c4/data) · [Cohort definitions](https://doi.org/10.1038/s41551-024-01311-6)

All 44 people have measured venous glucose at minutes 0 and 120. Four initial curves and one validation curve have missing samples on the 16-point grid. The TSV preserves the measured sample times, including the −10-minute draw, and the script performs no interpolation. The original archive also supplies calculated disposition index, incretin effect, hepatic insulin resistance surrogate, HOMA-B, HOMA-S, and 120-minute GLP-1 and GIP for the initial cohort, with one missing value each for GLP-1 and GIP across the original 32 participants. Both releases provide glucose time series. The published analysis code refers to a separate laboratory analyte table for insulin and C-peptide that is absent from both releases. [Original archive](https://storage.googleapis.com/gbsc-gcp-project-ipop_public/metabolic_subphenotype_db/metabolic_subphenotypes_db.zip) · [Authors' calculation code](https://github.com/aametwally/Metabolic_Subphenotype_Predictor/blob/94d647944c001dfa34492fd593b6e4804c1f45c4/code/analysis/1_calculate_HOMA_and_Matsuda.R)

## Reproduce the input

Run `python3 scripts/prepare_stanford_ir.py` from `nutriform/`. It fetches missing source files with `curl` and checks their SHA-256 digests before writing `data/build/stanford-ir/ogtt.tsv`. `subject` is a cohort-local integer. The output repeats person-level measures on each time row. Participant-level files are ignored by Git. [Preparer](../scripts/prepare_stanford_ir.py)

| TSV field | Definition |
| --- | --- |
| `time_min` | Minutes from the start of the 75 g glucose drink |
| `glucose_mg_dl` | Venous plasma glucose in mg/dL |
| `insulin_uU_ml`, `cpeptide_ng_ml` | Reserved assay fields, `NA` for all Stanford observations |
| `sspg_mg_dl` | Insulin-suppression test SSPG in mg/dL |
| `homa_ir` | Published HOMA1-IR, available for the initial cohort |
| `matsuda` | Published Matsuda calculation in the authors' scale, available for the initial cohort |
| `homa_glucose_mg_dl` | Initial-cohort minute-0 venous glucose used by the HOMA code |

The authors used the minute-0 OGTT glucose and insulin for HOMA1. Their code divides glucose in mg/dL by 18, rounds to two decimals, and computes fasting insulin times fasting glucose in mmol/L divided by 22.5. The separate demographics FPG field is different from the selected minute-0 sample in 26 of 27 initial participants. As a check, the published HOMA-B/HOMA-IR ratio, which cancels fasting insulin, agrees with the minute-0 glucose-based ratio to within 1% in all 27 participants. For Matsuda, the authors' code uses glucose in mmol/L in both glucose factors and a numerator of 10,000. This gives a scale approximately 18-fold higher than using mg/dL in those factors, with a small rounding difference for fasting glucose. Its post-load means use available measurements from 0 to 120 minutes, so comparison also depends on the sampling schedule. The TSV preserves the published value. [Authors' calculation code](https://github.com/aametwally/Metabolic_Subphenotype_Predictor/blob/94d647944c001dfa34492fd593b6e4804c1f45c4/code/analysis/1_calculate_HOMA_and_Matsuda.R)

## Relation to other studies

- The validation cohort was independently recruited within Metwally's NCT03919877 study. It supports a within-study held-out test of glucose predictors against SSPG. Validation-cohort HOMA and Matsuda are absent from the pinned files. [Metwally et al.](https://doi.org/10.1038/s41551-024-01311-6)
- Park et al.'s wearable study and Wu et al.'s carbohydrate study report the same trial registration and IRB as Metwally. Both use metabolic phenotyping from Precision Diets for Diabetes Prevention. Wu et al. describe a participant subset and reassigned IDs. The Stanford portal's metadata has 74 participants, including 39 with SSPG, fasting glucose and fasting insulin, and 38 of those with 120-minute OGTT glucose as well. The publications establish shared trial provenance and leave the exact person overlap unverified. The portal data were excluded from the input. [Trial record](https://clinicaltrials.gov/study/NCT03919877) · [Park et al.](https://doi.org/10.1038/s41746-025-01728-6) · [Wu et al.](https://doi.org/10.1038/s41591-025-03719-2) · [Stanford portal metadata](https://web.stanford.edu/group/genetics/cgmdb/data/data_meta.csv)
- Hall et al. (2018) recruited under Stanford IRB 37141 and published before Metwally's reported April 2019 recruitment start under IRB 43883. Stanford's iPOP longitudinal study used IRB 23602. These are separate study protocols. The sources leave individual overlap across the local recruitment pools unverified. Hall's IST also used 180 minutes, 25 mU/m²/min insulin and 240 mg/m²/min glucose, compared with 240 minutes, 32 mU/m²/min insulin and 267 mg/m²/min glucose in Metwally. [Hall et al., Methods](https://doi.org/10.1371/journal.pbio.2005143) · [Stanford iPOP study](https://pmc.ncbi.nlm.nih.gov/articles/PMC6713274/) · [Metwally et al.](https://doi.org/10.1038/s41551-024-01311-6)
