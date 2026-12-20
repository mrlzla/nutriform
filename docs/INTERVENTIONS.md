# Can earlier measurements predict a change in insulin resistance?

See [causal mediation and study exclusions](MEDIATION.md) for early measurements, later outcomes and sensitivity to mediator–outcome confounding.

See [randomized intervention models](CAUSAL.md) for effects of assigned diets, crossover order, trial exclusions and limitations of mediation analysis.

[Download the interactive comparison](https://raw.githubusercontent.com/mrlzla/nutriform/main/docs/intervention.html) · [Study results](intervention-ir.csv) · [Ward comparison](intervention-ward.csv) · [Synthetic history](../examples/synthetic-intervention.tsv)

**In three diet trials, the model using prior blood tests, early diet and weight change predicted follow-up HOMA1-IR better than repeating the latest value.** The extra adipose and pancreatic measurements together worsened that model's average error. Direct measurements of insulin action were much scarcer than fasting markers. The new methods are opt-in research comparisons.

## What the five analyses test

| Question | Results and limitations |
| --- | --- |
| [Ectopic liver and muscle fat](ECTOPIC_TRANSFER.md) | Adding entry liver fat worsened log HOMA1-IR error in all four excluded studies (40 pairs). Muscle fat added little across the two groups of one exercise study. Direct tracer and clamp comparisons had only seven or eight matched people each. |
| [Lipid signaling](LIPID_SIGNALS.md) | DAG and ceramide changes did not consistently improve the fit to resistance changes. The two studies measured different lipid fractions and different outcomes. A surgery study had only seven complete biopsy histories. A third check used published trial-arm means. |
| [Adipose storage and fatty acid suppression](ADIPOSE_LONG.md) | The insulin-driven prior-visit fit slightly improved the fatty acid forecast in Maastricht and worsened it in Bath. Earlier fat gain provided little evidence of a stable expansion threshold. These measurements do not identify maximum storage capacity or absolute lipolysis. |
| [Pancreatic compensation and clearance](PANCREAS_TRANSFER.md) | Given measured follow-up glucose, C-peptide error improved in two of four fasting studies. The individual dose slope estimated high-stage insulin more accurately than a slope from another study. The simple C-peptide-to-insulin ratio disagreed with modeled clearance during insulin infusion. |
| [Longitudinal intervention modeling](SURGERY_IR.md) | In 100 matched follow-up visits after surgery, earlier clamp measurements improved on copying week 2 at all three horizons when the person was held out. The incremental value of fasting fatty acids and insulin varied. This was an internal participant test within one surgery study. The separate diet study exclusions are below. |

The five analyses use overlapping records. They cannot be combined into an independent participant count. No public cohort used here measured all five pathways on the same people at the required times. We join measurements only where participant keys and time ordering support it. Tests requiring a follow-up measurement are labeled separately from forward forecasts. Concurrent associations cannot establish which process caused a change.

## Forward prediction in the diet studies

Each participant contributes one sequence of three visits. We use entry and the first follow-up, then add dietary information from the first week of the last interval. The final fasting and challenge outcomes stay hidden until scoring. We trained on two studies and scored the third, rotating the excluded study. Scores below use fixed ridge penalty 10. Mean absolute error (MAE) is on each measurement's original scale. Lower is better. The summary gives each study equal weight.

| Excluded study | People | Carry last HOMA | Blood history | History, diet and weight | Add adipose | Add pancreatic | Add both |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| NIH processing (UPF) | 18 | 0.744 | 0.684 | 0.669 | 0.824 | 0.668 | 0.803 |
| NIH low-fat vs ketogenic (LCLF) | 14 | 0.531 | 0.568 | 0.357 | 0.309 | 0.345 | 0.313 |
| Bath | 39 | 0.423 | 0.423 | 0.390 | 0.419 | 0.389 | 0.420 |
| **Equal study weight** | | **0.566** | **0.558** | **0.472** | **0.517** | **0.467** | **0.512** |

The 16.6% average reduction from 0.566 to 0.472 concerns a fasting surrogate. The largest gain came from the LCLF study. On the same comparisons, adding both sets of markers to the diet model changed MAE by +0.133, −0.044 and +0.030 with paired standard errors of 0.105, 0.034 and 0.021. The small apparent benefit of the pancreatic terms alone varied with the penalty. With slopes penalized at 3 instead of 10 their average error increased from the corresponding diet baseline of 0.474 to 0.484. We retained all penalties and methods in the [342-row comparison](intervention-ir.csv).

| Other target | Carry last | History | History, diet and weight | Add adipose | Add pancreatic | Add both |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Two-hour glucose (mg/dL) | 26.40 | 23.18 | 24.65 | 26.41 | 24.46 | 26.17 |
| Fasting free fatty acids (mmol/L) | 0.255 | 0.191 | 0.195 | 0.192 | 0.193 | 0.190 |

The apparent improvement in fatty acids over history alone was under 0.001 mmol/L. The NIH glucose drink and Bath mixed meal have different composition. The three-study scores test transfer under that protocol change. The `ward` rows exclude Bath from both fit and test. In the 22-person `liver` subset, the prior hepatic fat scan lowered joint HOMA error when testing UPF (0.955 to 0.822) and raised it for LCLF (0.674 to 0.698). Both results trailed copying the latest value.

### Comparison against the earlier ward model

We also refit the [existing personal lab model](PERSONAL_MARKERS.md) and its extensions from the same training records. Its additional CRP requirement left 31 usable histories. Each test uses the opposite inpatient study for calibration and the same participants in every column. The combined extension adds dietary carbohydrate share and both biomarker groups. It retains the earlier model's response scale, prior Matsuda and CRP, energy and weight observations and ridge penalty. [Matched results](intervention-ward.csv) · [Join and forecast code](../NutriForm/Validation/InterventionWard.lean)

| Index | Test | People | Carry | Earlier model | Combined extension |
| --- | --- | ---: | ---: | ---: | ---: |
| HOMA1-IR | LCLF | 13 | 0.549 | 0.696 | 0.830 |
| HOMA1-IR | UPF | 18 | 0.744 | 0.713 | 0.695 |
| Matsuda | LCLF | 13 | 1.278 | 2.200 | 2.266 |
| Matsuda | UPF | 18 | 1.201 | 1.144 | 1.399 |

HOMA1-IR and Matsuda are different surrogates. Higher HOMA1-IR means more estimated resistance. Higher Matsuda means greater estimated sensitivity. These results do not establish that the models predict later clamp sensitivity, diabetes incidence or an individual's response to changing a single food.

## Measurements and modeling decisions

- **NIH inpatient crossover trials.** Use the [Hall 2019 study](https://pubmed.ncbi.nlm.nih.gov/31105044/) and [UPF archive](https://osf.io/khqug/), and the [Hall 2021 study](https://pubmed.ncbi.nlm.nih.gov/33479499/) and [LCLF archive](https://osf.io/zdwqb/). Start with 20 and 16 complete roster entries. Link participants by study-specific ID and diet assignment by day. Collect baseline, first diet assays and second diet assays separately. The prediction cutoff is day 21. Use the first period's DXA fat change and day-14 weight change, and the share of carbohydrate energy in the second diet's first seven recorded days. The two phases last 14 days each. We omit a split-date LCLF blood panel, incomplete observations and, for the liver subset, an ambiguously labeled day-13 scan. The two releases share a center. Their anonymous IDs cannot rule out individual overlap. Diet order and carryover can matter.
- **Bath diet trial.** Use baseline, week 4 and week 12 from the [Hengist study](https://doi.org/10.1016/j.xcrm.2024.101667) and [participant workbook](https://researchdata.bath.ac.uk/1366/). The prediction cutoff is the end of week 5. Use the week-5 food diary and changes in fat and weight through week 4. We approximate carbohydrate energy as four times grams of starch and the four reported sugar categories, divided by the combined energy from carbohydrate, protein and fat. We use 4, 4 and 9 kcal/g respectively. The 39 complete histories span three diet arms. The intervention continued at week 4, unlike the NIH diet switches.
- **Data alignment.** NIH flags 6, 34, 35 and 36 or their corresponding named fields supply glucose, C-peptide, free fatty acids and insulin. Bath conversions use 18 mg/dL per mmol/L glucose, approximately six pmol/L insulin per µU/mL, and 1,000 pg/mL C-peptide per ng/mL. The 120-minute blood glucose comes from each study's challenge. No follow-up assay is a predictor. The analysis requires complete cases across the scored targets. Results may change under other missing-data assumptions. [Preparer](../scripts/prepare_intervention_ir.py)

The [Lean model](../NutriForm/Validation/InterventionIR.lean) fits log follow-up divided by the previous outcome. HOMA1-IR is fasting glucose in mg/dL times insulin in µU/mL divided by 405. A carry prediction sets log change to zero. The history model includes log prior HOMA, log change in HOMA from entry, and the prior 120-minute glucose. For the fatty acid endpoint it also includes log prior fatty acids. Diet adds carbohydrate fraction and earlier weight change. Adipose adds prior fatty acid level if absent, log fatty acid change, starting fat mass, fat mass change and the prior insulin × fatty acid product. Pancreatic terms are earlier log changes in C-peptide and the C-peptide-to-insulin ratio. These are predictive proxies with shared inputs, so a fitted coefficient cannot be interpreted as a causal tissue effect. In a separate comparison restricted to prior liver scans we also add log proton density fat fraction.

For each fold, the input weights total equally across training studies and are scaled to mean one. The intercept is unpenalized. Fixed slope penalties 3, 10 and 30 assess sensitivity without selecting on test error. The fitted log change is exponentiated and multiplied by the last observation. Paired SEs use the sample standard deviation of participant loss differences divided by the square root of the number of people. They condition on a fitted model and exclude between-study uncertainty. All these datasets have been inspected retrospectively. A new prospective validation is still needed.

## Run locally

The [synthetic example](../examples/synthetic-intervention.tsv) uses invented values for one history. The [packaged coefficients](../data/curated/studies/intervention-ir.tsv) require no participant downloads.

```sh
lake build nutriform
.lake/build/bin/nutriform ir physiology followup examples/synthetic-intervention.tsv
```

Use one TSV header and one row. The columns beginning `base_` and `prior_` are fasting values at entry and first follow-up. The suffixes `g`, `i`, `f` and `c` denote glucose (mg/dL), insulin (µU/mL), free fatty acids (mmol/L) and C-peptide (ng/mL). `prior_g120` is the first follow-up challenge glucose at 120 minutes in mg/dL. Supply initial fat mass, changes in fat mass and weight since entry in kg, and early carbohydrate share as a fraction from 0 to 1. Enter `NA` for liver because the three-study fits omit scans. Use comparable conditions across visits. The three forecast columns show how the estimate changes when a training study is omitted. Their spread measures sensitivity to the training set. It cannot provide an individual prediction interval. The figures have no validated use in diagnosis, medication decisions or dietary prescriptions.

## Reproduce the analyses

Use the repository's Lean toolchain, Python with NumPy, pandas, requests and openpyxl, and curl. Raw workbooks and participant files remain under the ignored `data/build/` directory. The report generator reads only published aggregates.

```sh
python3 -B scripts/prepare_feeding_panel.py
python3 -B scripts/prepare_intervention_ir.py
python3 -B scripts/prepare_ectopic.py
python3 -B scripts/prepare_lipid_signals.py
python3 -B scripts/prepare_pancreas.py
python3 -B scripts/prepare_surgery_ir.py
lake build
lake test
nf=.lake/build/bin/nutriform
# Print aggregate tables and coefficients.
for task in intervention ward adipose expansion intervention-fit; do
  "$nf" ir physiology "$task"
done
# Regenerate the named study tables in docs/.
for task in export-ectopic export-lipids pancreas export-surgery; do
  "$nf" ir physiology "$task"
done
python3 -B -m unittest discover -s scripts -p 'test_intervention_ir.py'
python3 -B scripts/intervention_report.py
```
