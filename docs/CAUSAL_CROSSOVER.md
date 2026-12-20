# Randomized diet order and insulin-resistance markers

The first two weeks give the carryover-free comparison of randomized menu assignments. Fasting HOMA-IR point estimates were near zero relative to their standard errors in both trials. The paired estimates showed higher fasting HOMA-IR on the ultraprocessed diet and lower fasting HOMA-IR on the ketogenic diet. In the ketogenic trial, higher two-hour glucose on a standard oral glucose challenge was already visible in period 1 and was much smaller in period 2. These are short-term responses to the assigned ad libitum menus, including differences in intake and adaptation. [Hall et al. 2019](https://doi.org/10.1016/j.cmet.2019.05.008), [Hall et al. 2021](https://doi.org/10.1038/s41591-020-01209-1).

## Assignment contrasts

UPF compares the ultraprocessed diet with the unprocessed diet. LCLF compares the animal-based ketogenic low-carbohydrate diet with the plant-based low-fat diet. All rows use index diet minus reference diet. Participants crossed directly from one menu to the other after two weeks.

- **Period 1** compares the end of period 1 between the two randomized sequences. Each endpoint uses everyone with that measurement. The baseline-change sensitivity compares the within-person change from entry where entry values exist.
- **Period 2 sequence** compares period 2 after reference→index with period 2 after index→reference. This measures the difference between complete diet sequences at that time, in the same index-minus-reference orientation as period 1. Both the current diet and the prior diet change between sequences.
- **Paired diets** average the difference between each person's observed index and reference diet values. The standard error is the sample standard deviation of these differences divided by the square root of the number of people. The paired comparisons use participants with both diet measurements for that endpoint.
- **Paired equal sequence** gives each direction of crossover equal weight. On the common paired sample it is the average of the two period contrasts. This removes a common additive period shift from the point estimate even when the sequence counts differ. The accompanying period 2 minus period 1 row uses the same paired sample and the covariance of the two measurements. It is the negative of the between-sequence difference in each person's sum across periods.

For example, under an additive model with direct effects `τ₁` and `τ₂` at each period and carryover effects `c_index` and `c_reference` for the preceding diets, the difference between the two period contrasts is `τ₂ − τ₁ + c_reference − c_index`. Estimating the carryover component from that comparison would require assuming that the direct effect is constant across periods. A common shift due to time on the ward cancels in each between-sequence comparison. The pooled pairing can mix the direct contrast, carryover and, for unequal sequence counts, a common period effect. The original LCLF investigators' secondary analysis also found pronounced diet-order effects on energy balance, which motivate looking at sequence separately for the assays here. [Sciarrillo et al. 2024](https://doi.org/10.1016/j.ajcnut.2024.08.013).

## End-of-period results

Each value is the estimate ± one standard error. The standard errors for between-sequence comparisons use the separate sample variances of the two groups. These exploratory endpoint comparisons use no multiplicity correction.

| Study and endpoint | Period 1 | Period 2 sequence | Paired diets | Pairs |
|---|---:|---:|---:|---:|
| UPF fasting HOMA-IR | +0.19 ± 0.84 | +1.00 ± 0.68 | +0.57 ± 0.19 | 18 |
| UPF OGTT HOMA-IR | −0.30 ± 0.73 | +0.87 ± 0.63 | +0.29 ± 0.22 | 20 |
| UPF fasting insulin, µIU/mL | +0.60 ± 3.63 | +4.51 ± 2.89 | +2.45 ± 0.89 | 18 |
| UPF fasting C-peptide, ng/mL | +0.13 ± 0.49 | +0.27 ± 0.39 | +0.20 ± 0.09 | 20 |
| UPF fasting NEFA, mmol/L | −0.26 ± 0.14 | −0.08 ± 0.08 | −0.17 ± 0.06 | 20 |
| UPF liver fat, percentage points | +0.44 ± 0.47 | +0.26 ± 0.52 | +0.20 ± 0.24 | 10 |
| UPF Matsuda index | +0.37 ± 0.83 | −1.49 ± 0.80 | −0.56 ± 0.33 | 20 |
| UPF two-hour OGTT glucose, mg/dL | +4.3 ± 14.9 | +11.7 ± 11.2 | +8.0 ± 6.4 | 20 |
| LCLF fasting HOMA-IR | −0.02 ± 0.56 | −0.54 ± 0.54 | −0.36 ± 0.14 | 14 |
| LCLF OGTT HOMA-IR | −0.18 ± 0.54 | −0.79 ± 0.58 | −0.53 ± 0.24 | 16 |
| LCLF fasting insulin, µIU/mL | +0.00 ± 2.27 | −2.48 ± 2.33 | −1.35 ± 0.59 | 15 |
| LCLF fasting C-peptide, ng/mL | −0.18 ± 0.30 | −0.57 ± 0.36 | −0.39 ± 0.08 | 16 |
| LCLF fasting NEFA, mmol/L | +0.48 ± 0.13 | +0.05 ± 0.09 | +0.26 ± 0.10 | 16 |
| LCLF liver fat, percentage points | +1.32 ± 2.18 | −2.27 ± 3.16 | −0.64 ± 0.92 | 12 |
| LCLF Matsuda index | −1.02 ± 1.51 | +0.40 ± 1.61 | −0.22 ± 0.42 | 16 |
| LCLF two-hour OGTT glucose, mg/dL | +74.3 ± 14.0 | +9.5 ± 13.9 | +39.9 ± 6.8 | 16 |

Starting fasting HOMA-IR was 0.79 lower in the UPF-first group and 1.16 higher in the ketogenic-first group. Period 1 mean change from entry differed by +0.83 ± 0.86 in UPF and −1.28 ± 0.33 in LCLF, compared with period 1 end value differences of +0.19 ± 0.84 and −0.02 ± 0.56. The two comparisons respond differently to chance baseline imbalances, with especially small groups in the public LCLF sample. The matched period 2 minus period 1 differences in LCLF were −0.43 ± 0.13 mmol/L for NEFA and −64.8 ± 24.2 mg/dL for two-hour OGTT glucose. The corresponding differences for fasting HOMA-IR had large standard errors in both studies. HOMA-IR and Matsuda are surrogate indices. Fasting insulin, C-peptide, NEFA, liver fat and the glucose challenge reflect different physiological measurements, with complementary limits for interpreting insulin sensitivity. [Hall et al. 2019, Table 3 and OGTT](https://doi.org/10.1016/j.cmet.2019.05.008), [Hall et al. 2021, Table 2 and Extended Data Fig. 1](https://doi.org/10.1038/s41591-020-01209-1).

Energy intake is included as a check on sequence orientation. The paired differences were +508 ± 106 kcal/day in UPF and +695 ± 90 kcal/day in the public LCLF sample. Period 1 LCLF was −320 ± 370 kcal/day and period 2 was +1,769 ± 488 kcal/day in the same diet orientation. One participant-period in the public LCLF archive contributes 13 days to the period mean. [Hall et al. 2019](https://doi.org/10.1016/j.cmet.2019.05.008), [Soto-Mota et al. 2024](https://pmc.ncbi.nlm.nih.gov/articles/PMC11347797/).

## Randomization and coverage

**UPF.** All 20 randomized participants completed both periods with 10 in each sequence. The registry and protocol establish randomized order and report the realized balance. The allocation algorithm is undocumented in the cited protocol. For complete outcomes we report an exact sensitivity calculation under uniform assignment of 10 out of 20 people to the index-first sequence. Lean enumerates all 184,756 assignments and counts two-sided ties using integer representations of the source values rounded to nine decimal places. For period 1 the sharp null is no assignment effect on any person's period 1 outcome. For period 2 the sharp null is no sequence effect on any person's outcome at that point. The equal-sequence paired statistic tests the sharp null of no sequence effect on any person's change across periods. P-values are exact under the stated assignment model. Examples include 0.743 for first-period OGTT HOMA-IR and 0.062 for first-period NEFA. Missing visits prevent full-cohort assignment tests for fasting insulin, fasting HOMA-IR and liver fat. [UPF trial results](https://clinicaltrials.gov/study/NCT03407053?tab=results), [UPF protocol](https://cdn.clinicaltrials.gov/large-docs/53/NCT03407053/Prot_SAP_000.pdf).

**LCLF.** The investigators used blocks of 10 allocated in order of inpatient admission. Of 21 randomized participants, 20 completed both periods. One participant withdrew after hypoglycemia during the ketogenic period. The public dataset has 16 participants because four completers declined data sharing. It has 10 ketogenic-first and six low-fat-first participants. Trial-wide intention-to-treat contrasts and exact block-respecting inference require data outside this release. The LCLF estimates treat the available sequences as independent groups for the between-group standard errors. Their interpretation depends on who is represented in the release and who has each assay. [Hall et al. 2021, Methods](https://doi.org/10.1038/s41591-020-01209-1), [LCLF trial results](https://clinicaltrials.gov/study/NCT03878108?tab=results), [Soto-Mota et al. 2024, public dataset](https://pmc.ncbi.nlm.nih.gov/articles/PMC11347797/).

| Release and endpoint | Entry | Period 1 | Period 2 | Both periods |
|---|---:|---:|---:|---:|
| UPF fasting insulin and fasting HOMA-IR | 20 | 18 | 19 | 18 |
| UPF MRS liver fat | 15 | 13 | 10 | 10 |
| LCLF fasting insulin | 16 | 16 | 15 | 15 |
| LCLF fasting HOMA-IR | 16 | 15 | 15 | 14 |
| LCLF MRS liver fat, timing checked | 12 | 12 | 12 | 12 |

All other listed outcomes have both diet visits for the corresponding public roster. The two OGTT HOMA-IR values use glucose and insulin at the start of the challenge. The fasting HOMA-IR analysis uses the separate fasting draw. UPF's released fasting value exactly agrees with glucose in mg/dL times insulin in µIU/mL divided by 405. For LCLF, one first-period lab panel reports fasting glucose and insulin on different recorded days, so the derived fasting HOMA-IR is missing for that visit. The single-analyte endpoints keep their respective observations. Recorded LCLF first-period measurement days vary from 12 to 15 for the fasting assays and OGTT. The second-period assays use day 29. Missing values are left missing.

MRS liver PDFF is converted to percent from the archived fraction. The UPF scan table carries diet and baseline labels. For LCLF, one LC-labeled scan on the nominal baseline day (day 13) and one LF-labeled scan on day 25 following ketogenic-first assignment disagree with the sequence-based scan windows. The main analysis keeps baseline at day 13, first-period scans on days 14–28, and second-period scans after day 28, requiring agreement with the release's label. The diet-label-only sensitivity retains two additional visits in one pair. Its paired difference was −0.72 ± 0.85 percentage points versus −0.64 ± 0.92 with the timing check.

## Reproduce the aggregate results

Preparation reuses the repository's checksum-pinned [UPF `ADLDataSAScode2.zip`](https://osf.io/fsqb7/) and [LCLF `LCLF4SubjectsExcluded.zip`](https://osf.io/2c3sz/). The 2020 UPF correction concerns a documented diet-order error in one participant's individual meal data. This analysis reconstructs period from days in the daily intake table and checks the result against the release's order and lab visit fields. The LCLF baseline order provides an independent cross-check. The prepared input stays under the ignored `data/build/causal-crossover` directory. [UPF correction](https://doi.org/10.1016/j.cmet.2020.08.014).

```sh
python scripts/prepare_causal_crossover.py
lake exe nutriform ir causal crossover > data/build/causal-crossover/results.csv
```

[The aggregate CSV](causal-crossover.csv) records the estimate, standard error, and count within each assigned sequence, as well as exact permutation counts where supported. The standardized columns divide the estimate and its standard error by the observed entry standard deviation across the study release where an entry measure exists, treating that scale as fixed. `paired_dz` divides the paired mean difference by its sample standard deviation. `NA` indicates unavailable scales or assignment tests. The Lean entry point is [CausalCrossover.run](../NutriForm/Validation/CausalCrossover.lean).
