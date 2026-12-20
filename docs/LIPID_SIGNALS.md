# Muscle lipid signals and insulin resistance

In held-out participants, the model using both diacylglycerol (DAG) and ceramide changes had higher mean absolute error than the no-change baseline in both cohorts. In the metabolic surgery cohort, a sensitivity analysis excluding one near-zero baseline clamp value found that adding the two lipids to fasting nonesterified fatty acids (NEFA) raised held-out MAE from 0.385 to 0.404 log-resistance units. These estimates come from 27 participants across differently measured interventions.

## Measurements and model

DAG can recruit novel protein kinase C isoforms and impair insulin signaling. Muscle experiments in humans implicate PKCθ during acute lipid infusion. Ceramide effects depend on species and intracellular location. Human muscle biopsy and experimental data link mitochondrial or ER C18:0 ceramide to lower insulin sensitivity and altered mitochondrial electron transport. Sarcolemmal and whole-muscle lipid abundances have different interpretations. [Human lipid infusion](https://pmc.ncbi.nlm.nih.gov/articles/PMC4084449/), [Human muscle lipid fractions](https://insight.jci.org/articles/view/96805), [Ceramide and mitochondrial electron transport](https://elifesciences.org/articles/87340)

The executable fits `log(R_followup / R_baseline) = intercept + β_DAG × Δlog(DAG) + β_Cer × Δlog(ceramide)`, optionally adding a log change in NEFA or muscle triacylglycerol (TAG). The lipid terms have nonnegative slopes and combine multiplicatively on the original resistance scale. The predictors are paired measurements at baseline and follow-up. The analysis estimates the accompanying change in resistance conditional on those measurements. The fit uses a fixed ridge penalty of 0.1 on the mean weighted squared-error scale, with an unpenalized intercept. A participant contributes the same total weight whether they have one or four comparisons. Each participant fold excludes all comparisons from that person. The study folds estimate all coefficients on one study and apply them to the other without target calibration.

| Source | Paired records used | DAG and ceramide measurements | Resistance outcome |
| --- | ---: | --- | --- |
| [Gancheva et al. 2019](https://doi.org/10.1038/s41467-019-12081-0) | 25 comparisons from 7 people | Muscle membrane DAG 18:1/18:1 and lipid-droplet ceramide 18:0 | Inverse clamp M |
| [Mezincescu et al. 2024 (MISTY)](https://doi.org/10.1038/s41467-024-47843-y) | 20 comparisons from 20 people | Whole-muscle total DAG and total ceramides | Fasting HOMA2-IR |

Gancheva Figure 1 identifies surgical participants and gives their visit blocks. Complete baseline-to-follow-up comparisons cover 2, 12, 24 and 52 weeks after surgery, with 7, 5, 7 and 6 lipid-complete pairs respectively. The 49-person workbook includes visits without complete lipid measurements. MISTY Table 4 biopsies and Table 5 fasting labs are joined by published participant ID and checked against the group code. Eligible pairs include 10 male endurance athletes after 4 weeks of deconditioning and 10 men with type 2 diabetes after 8 weeks of supervised training. The complete-pair comparison requires positive baseline and follow-up observations for the two lipids, the endpoint, NEFA and, where available, muscle TAG. [Gancheva source workbook](https://media.springernature.com/original/springer-static/esm/art%3A10.1038%2Fs41467-019-12081-0/MediaObjects/41467_2019_12081_MOESM4_ESM.xlsx), [MISTY source workbook](https://doi.org/10.6084/m9.figshare.24219934.v1)

The primary Gancheva analysis retains all positive observations. One baseline clamp M of 0.001 dominates fold-change errors. The next smallest strictly positive M in the surgery workbook is 0.53. The separate sensitivity requires M above 0.01 at both visits, leaving 21 comparisons from 6 participants. This threshold checks leverage on the ratio scale. The workbook leaves the measurement status of that value unspecified.

## Held-out results

| Held-out sample | No change | Training mean | NEFA | DAG + ceramide | NEFA + DAG + ceramide |
| --- | ---: | ---: | ---: | ---: | ---: |
| Gancheva participants, all | 1.445 | 2.155 | 2.265 | 2.326 | 2.413 |
| Gancheva participants, M above 0.01 | 0.389 | 0.431 | 0.385 | 0.443 | 0.404 |
| MISTY participants | 0.183 | 0.187 | 0.194 | 0.191 | 0.198 |
| MISTY study, trained on Gancheva M above 0.01 | 0.183 | 0.245 | 0.302 | 0.265 | 0.313 |
| Gancheva study, M above 0.01, trained on MISTY | 0.389 | 0.385 | 0.389 | 0.380 | 0.383 |

Values are participant-weighted mean absolute errors in natural log-resistance units. DAG slopes fall to zero in the combined lipid fits for both cohorts. In MISTY, adding the lipids to muscle TAG changed participant-held-out MAE from 0.1963 to 0.1966. When the complete-pair sample with M above 0.01 is used, mean Gancheva clamp resistance rises at week 2 and falls by weeks 24 and 52. The mean paired DAG change is positive at all four follow-ups in that sample. Assay and endpoint differences make the whole-study folds transport stress tests. HOMA2-IR describes fasting glucose-insulin homeostasis, while clamp M tracks insulin-stimulated whole-body disposal at the clamp dose. [Lean calibration and fold results](lipid-signals.csv), [Visit trajectories](lipid-signals-trajectories.csv)

Dubé et al. provide an independent aggregate challenge with eight participants in each arm. At 16 weeks, clamp glucose disposal (Rd) increased 20.6% with diet-induced weight loss and 19.2% with aerobic exercise. The challenge uses published percentage changes for whole-muscle DAG 18:1/18:1 and C18:0 ceramide when transporting the Gancheva fit, and changes for total DAG and ceramide when transporting the MISTY fit. The arm-level percentage changes are transformed as `log(1 + percent / 100)`. The source's Tables 2 and 3 supply the lipid changes and its abstract supplies Rd. With the near-zero M sensitivity, the Gancheva two-lipid model had absolute log error 0.042 for diet and 0.177 for exercise, compared with 0.051 and 0.062 for the training mean. These are aggregate predictions across a compartment assay shift. A participant-level external clamp study with matching lipid fractions remains unavailable here. [Dubé et al. 2011](https://pmc.ncbi.nlm.nih.gov/articles/PMC3804898/), [Excluded-study arm results](lipid-signals-dube.csv)

The measured pathway markers offer additional descriptive checks. Within the complete-pair samples, weighted correlations of DAG change with PKCθ membrane-to-cytosol change, ceramide change with phosphorylated-to-total JNK change, and ceramide change with phosphorylated-to-total AKT change were −0.025, +0.023 and −0.066 respectively. Marker coverage was 7, 6 and 14 participants respectively. These small samples leave both pathway mediation and clinical prediction unestablished. [Pathway marker checks](lipid-signals-markers.csv)

## Reproduction

Run `python scripts/prepare_lipid_signals.py` with openpyxl installed. The extractor verifies the publisher workbooks and writes the paired records under the ignored `data/build/lipid-signals/` directory. Add `--offline` to reuse verified source files. The Lean entry point is `NutriForm.Validation.LipidSignals.run`. It reads those records, checks dataset coverage and writes aggregate CSVs under `data/build/reports/`. The extraction writes local ordinal IDs and the published CSVs contain cohort, fold and arm summaries only.
