# Meal sequence and post-meal glucose

`nutriform personal sequence` emits the aggregate validation CSV. To compare two orders with a fixed meal composition, run for example

```sh
lake exe nutriform personal sequence 180 c-v+p v-p-c
lake exe nutriform personal sequence 120 c-v+p p-v+c
lake exe nutriform personal sequence 180 v-p+c p-v+c
```

`v` denotes the vegetable course, `p` the protein course, and `c` the carbohydrate-rich course. `+` joins foods eaten in the same course and `-` separates successive courses. The command accepts 120 or 180 minutes and requires both orders to have been studied in the same matched blood-sampling comparison at that duration. Order of letters within a course is interchangeable. Rates and gaps between courses vary across the studies.

The outcome is the percentage change in trial-average incremental area under the post-meal glucose curve (iAUC) from the first order to the second. A negative value means a smaller excursion. For example, an estimate of −44% means a predicted iAUC about 56% of the reference order's iAUC. `observed_min_pct` and `observed_max_pct` give the range of published aggregate contrasts for the exact pair and window. With one supporting study, both endpoints give that study's contrast. The pooled model is the primary estimate. The separate-coefficient estimate shows sensitivity to how the model represents vegetables and protein.

## Controlled evidence

The model uses published aggregate crossover results. We did not find public participant-linked meal-order records for these contrasts. The Lee, Imai and Choi papers state that participant data can be requested subject to their access conditions. The Touhamy study registry records no plan to share participant data. Each study uses the same meal contents across its included arms. Means use the units and rounding in each paper. The percentage ratio cancels units within each study. A ratio of study arm means can differ from the mean of individual percentage changes. [Lee et al. access statement](https://journals.sagepub.com/doi/10.1177/0260106020975573), [Imai et al. data availability](https://www.mdpi.com/2072-6643/15/5/1174), [Choi et al. data availability](https://pmc.ncbi.nlm.nih.gov/articles/PMC13646338/), [Touhamy et al. registry](https://clinicaltrials.gov/study/NCT04738799)

| Study | Window | Protocol and extracted outcomes |
| --- | --- | --- |
| Imai et al. 2023 | 120 min | 18 healthy young women. Compare two 20-minute arms with rice, fried fish, and tomato/broccoli. `c-p-v` 140 and `v-p-c` 68. The 10-minute arm changes eating speed. [Table 2 and Figure 3](https://pmc.ncbi.nlm.nih.gov/articles/PMC10005673/) |
| Lee et al. 2021 | 120 min | 31 Malaysian adults of Indian ethnicity. Rice, chicken, and capsicum, with capillary glucose sampling. Table 3 gives the 14 normal-BMI and 17 overweight/obese participants separately. Their respective means were `c-v+p` 272.4 and 193.2, `v+p-c` 122.0 and 113.6, and `v+p+c` 206.2 and 160.1. Combine each arm by sample count and assign the trial one study weight. [Publisher and results](https://doi.org/10.1177/0260106020975573), [Author-uploaded paper with meal schedule and tables](https://www.researchgate.net/publication/347829511_Food_order_and_glucose_excursion_in_Indian_adults_with_normal_and_overweightobese_Body_Mass_Index_A_randomised_crossover_pilot_trial) |
| Sun et al. 2020, PATTERN | 120 and 180 min | 16 healthy Chinese adults in Singapore. Rice, chicken, and vegetables. In order `c-v+p`, `v-p+c`, `p-v+c`, `v-p-c`, `v+p+c`, the iAUC means were 238.37, 150.74, 127.08, 127.38, 168.46 at 120 minutes and 260.76, 190.58, 178.11, 178.42, 198.83 at 180 minutes. [Author manuscript, Table 1](https://www.clinicalnutritionjournal.com/article/S0261561419301542/pdf#page=24) |
| Shukla et al. 2017 | 180 min | 16 adults with type 2 diabetes. `c-v+p` 6703.5, `v+p-c` 3124.7, `v+p+c` 5587.1. The mixed arm was served as a sandwich, with the beverage taken in portions. [Table 2](https://drc.bmj.com/content/5/1/e000440#T2) |
| Shukla et al. 2019 | 180 min | 15 adults with prediabetes. `c-v+p` 187.8, `v+p-c` 114.9, and `v-p+c` 143.8. One participant missed the vegetable-first arm. Use the published mixed-model results. [Results](https://pmc.ncbi.nlm.nih.gov/articles/PMC7398578/) |
| Touhamy et al. 2025 | 180 min | 19 of 20 adults with metformin-treated type 2 diabetes contributed controlled breakfast data. The breakfast had no rest interval between courses. Carbohydrate-first 8112.0 and carbohydrate-last 4053.8. Use these precedence contrasts in calibration. The report leaves the internal vegetable/protein sequence unspecified. [Controlled breakfast results](https://pmc.ncbi.nlm.nih.gov/articles/PMC11770160/) |

Two additional studies enter the benchmark only. Shukla et al. 2015 used a fixed visit order with `c-v+p` 7545.0 and `v+p-c` 2001.5 at 120 minutes in 11 adults with type 2 diabetes. Choi et al. 2026 randomized 33 participants across four meal conditions and reported glucose from interstitial CGM. At 120 and 180 minutes, their matched-timing `c-p-v`, `v-p-c`, and `v+p+c` means were 149.28, 82.53, 102.65 and 185.16, 146.63, 148.59, respectively. Their unrestricted meal arm changes the timing protocol. [Shukla et al. Table 1](https://pmc.ncbi.nlm.nih.gov/articles/PMC4876745/#T1), [Choi et al. Table 2](https://pmc.ncbi.nlm.nih.gov/articles/PMC13646338/#dom71227-tbl-0002)

## Model and validation

For each vegetable or protein course, assign score 1 before the carbohydrate course, ½ when eaten together and 0 after. An order's relative response factor is `1 + bV × v + bP × p`. The predicted percentage change is 100 times the candidate factor divided by the reference factor, minus 100. The pooled fit constrains `bV = bP`. The separate fit estimates both coefficients. When a training fold cannot identify both coefficients, it uses the pooled fit and marks the fallback in the CSV. These scores are modeling choices. The two fits can give the same estimate to different orders. In particular, both assign the same factor whenever vegetables and protein both precede carbohydrate, whether they come together or in two successive courses.

For an observed candidate/reference ratio `r`, solve the linear least squares equation `bV × (candidateV − r × referenceV) + bP × (candidateP − r × referenceP) = r − 1`. Candidate contrasts within one publication share one total weight. Refit separately for each duration and leave each publication entirely out of its fold. Also refit with the whole laboratory held out, including the three 180-minute Cornell papers as one exclusion group. In both rotations, summary MAE weights each tested study equally. The additional `study_excluded_other_pairs` rows compare the other matched pairs within a fully held-out publication and do not enter the summary. The CSV expresses MAE in percentage points on relative iAUC change.

| Held-out split | Window | Studies | Candidate/reference contrasts | No-order MAE | Pooled MAE | Separate MAE with fallback |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Study | 120 | 3 | 7 | 42.04 | 3.35 | 3.35 |
| Study | 180 | 4 | 9 | 36.16 | 8.21 | 8.29 |
| Laboratory | 120 | 3 | 7 | 42.04 | 3.35 | 3.35 |
| Laboratory | 180 | 4 | 9 | 36.16 | 7.88 | 8.25 |

The separate coefficients did not improve these held-out scores. At 180 minutes, PATTERN is the sole direct comparison of `v-p+c` and `p-v+c`. It observed −6.54% for protein first relative to vegetables first, while the pooled model gives 0% and the separate fit gives −16.85%. In the fixed-period study, the pooled 120-minute estimate was −50.48% versus −73.47% observed. The CGM study's vegetable–protein–carbohydrate order had observed changes of −44.71% and −20.81% at 120 and 180 minutes, versus pooled estimates of −50.48% and −43.64%. These mismatches show that source population, measurement and protocol matter. Meal-level iAUC evaluates a different outcome from peak glucose, time in range or HbA1c. The source studies support trial-average effects under the matched protocols. Individual treatment response, uncertainty intervals and a separate effect of course spacing would require participant-level data and additional validation.
