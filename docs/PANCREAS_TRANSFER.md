# Longitudinal C-peptide and insulin clearance

Glucose-conditioned C-peptide changes transferred unevenly across four fasting studies. The largest gains over persistence were in the low-fat/ketogenic feeding trial and the six-day ketogenic diet study. Estimating a changing C-peptide-to-insulin ratio also helped most in the six-day study. In intravenous clamps, each person's earlier dose response predicted high-stage insulin more accurately when combined with the new visit's measured low-stage insulin. A population dose response calibrated in another study performed worse than carrying the earlier high-stage measurement forward.

[Serum assay scores](pancreas-assays.csv) · [Calibration gains](pancreas-gains.csv) · [Clamp scores](pancreas-clamps.csv) · [Oxford clearance comparison](pancreas-oxford-clearance.csv) · [Oxford weight-loss follow-up](pancreas-oxford-weight-loss.csv) · [Lean analysis](../NutriForm/Validation/PancreasTransfer.lean) · [Preparation](../scripts/prepare_pancreas.py)

## Serum assay observations

| Study | First follow-up | Complete fasting pairs | Source |
| --- | --- | ---: | --- |
| Bath, Hengist et al. | Week 4 of a moderate-sugar, low-sugar or ketogenic diet | 50 | [Trial](https://doi.org/10.1016/j.xcrm.2024.101667) · [Participant workbook](https://doi.org/10.15125/BATH-01366) |
| NIH processing, Hall et al. | End of first inpatient ultra-processed or unprocessed diet period | 18 | [Trial](https://doi.org/10.1016/j.cmet.2019.05.008) · [OSF archive](https://osf.io/khqug/) |
| NIH low-fat/ketogenic, Hall et al. | End of first inpatient diet period | 15 | [Trial](https://doi.org/10.1038/s41591-020-01209-1) · [OSF archive](https://osf.io/zdwqb/) |
| Luukkonen et al. | After six days of a ketogenic diet in adults with fatty liver | 10 | [Trial and Figure 4 workbook](https://doi.org/10.1073/pnas.1922344117) |

Bath links participant code across baseline, week 4 and week 12. The processing trial uses fasting flags 6, 34 and 36 and visits 1–3 in `bloodpartone`. The low-fat/ketogenic trial matches `labblood` assays by participant, diet and date, assigns visits using diet chronology in `foodsnackday`, and restricts to the corrected release's 16-person baseline roster. The two feeding studies had no washout between crossover periods. The second-period comparisons are sensitive to treatment order and time since study entry. The Luukkonen workbook aligns the three Figure 4 panels by position. Its HOMA-IR values corroborate glucose and insulin column order to within 0.01 units. The C-peptide panel uses the same labeled before/after positions with no separate subject key. In every study, a comparison requires all three positive measurements at both visits. The analysis uses complete assay pairs and retains the measurement units within each source.

## Glucose-conditioned changes

For a pair of visits let `g = log(G₁/G₀)`, `c = log(C₁/C₀)` and `i = log(I₁/I₀)` for glucose, C-peptide and insulin. The change in the log C-peptide-to-insulin ratio is `r = c − i`, so a secretion-linked C-peptide change and a change in relative insulin availability contribute separately to the insulin prediction. Assay conversion factors cancel within each participant's paired log changes.

Each calibration fits `ĉ = a g` with `a ≥ 0` and independently fits `r̂ = b g`. Both fitted responses are zero at zero glucose change. The ratio-constant insulin model gives `î = ĉ` and the model with a changing ratio gives `î = ĉ − r̂`. The corresponding C-peptide-conditioned checks replace `ĉ` with the observed `c`. They isolate the added information from a fitted ratio when follow-up C-peptide is already measured. The models use measured follow-up glucose throughout. They estimate changes conditional on that measurement and any admitted C-peptide measurement. The scores are unsuitable as estimates of pre-diet forecast error.

C-peptide reflects secretion subject to its own clearance and distribution. The C-peptide-to-insulin ratio also reflects differences in insulin and C-peptide kinetics. It has no clearance units. Fasting glucose and oral glucose summaries cannot identify the separate effect of insulin resistance on pancreatic compensation. No insulin-containing sensitivity index enters these fits, avoiding a shared term with the insulin endpoint. [Comparison of insulin-clearance measurement methods](https://doi.org/10.2337/dc20-0750) · [Population C-peptide kinetic model](https://doi.org/10.2337/diab.41.3.368)

The [calibration proof](../NutriForm/Validation/PancreasProofs.lean) checks both numerical slopes within 10⁻⁸ of the exact study-weighted through-origin fits on decoded log changes. It verifies minimization of the slope-dependent quadratic, including the nonnegative constraint on the C-peptide gain. Zero glucose variation stops calibration. The bound excludes the upstream log computation, assay quality and interpretation of the slopes.

### Fasting transfer at the first follow-up

Every fold fits on the first follow-up from the other three studies only, with the same total fit weight per training study. The table gives mean absolute error in natural-log change units. The CSV also gives bias, RMSE, errors from the training-study mean-change comparators, and paired standard errors for gains versus persistence.

| Excluded study | People | C-peptide persistence | C-peptide with glucose | Ratio persistence | Ratio with glucose | Insulin persistence | Insulin with predicted C-peptide, fixed ratio | Insulin with both predicted changes |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Bath | 50 | 0.331 | 0.342 | 0.370 | 0.362 | 0.313 | 0.283 | 0.344 |
| NIH processing | 18 | 0.130 | 0.173 | 0.200 | 0.203 | 0.249 | 0.249 | 0.276 |
| NIH low-fat/ketogenic | 15 | 0.319 | 0.179 | 0.217 | 0.203 | 0.496 | 0.367 | 0.357 |
| Luukkonen | 10 | 0.481 | 0.236 | 0.344 | 0.246 | 0.805 | 0.563 | 0.466 |

When follow-up C-peptide was measured, fitting the ratio reduced insulin error from 0.344 to 0.246 in Luukkonen and from 0.217 to 0.203 in the low-fat/ketogenic trial. It moved the NIH processing error from 0.200 to 0.203. The fitted plasma ratio thus carried limited and study-dependent information beyond measured C-peptide. The data do not establish the contributions of hepatic extraction, extrahepatic insulin clearance or C-peptide kinetics. Later visits in all eligible excluded studies are reported separately.

### Timing in the Bath mixed meal

Trapezoid areas use the common glucose, insulin and C-peptide measurements at 0 and 30 minutes for the early window and at 0, 30, 60 and 120 minutes for the full window. Each window uses the same people within a visit contrast. The log ratio of two visits' total areas is unchanged by dividing both by the window length. Total areas include basal concentrations and remain positive. Post-meal concentration timing affects both areas and their ratio.

The fitted gains use baseline-to-week-4 changes and exclude the person being tested. The week-12 measurement is withheld from every fit in this section. Models use measured week-12 glucose and the stated start visit's other assays. The same study supplies the training and test protocols.

| Window | Start→week 12 | People | C-peptide persistence | C-peptide with glucose | Insulin persistence | Insulin with predicted C-peptide, fixed ratio | Insulin with both predicted changes |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 0–30 min | Baseline | 41 | 0.346 | 0.308 | 0.524 | 0.448 | 0.382 |
| 0–30 min | Week 4 | 40 | 0.353 | 0.294 | 0.408 | 0.354 | 0.345 |
| 0–120 min | Baseline | 41 | 0.263 | 0.240 | 0.304 | 0.280 | 0.279 |
| 0–120 min | Week 4 | 40 | 0.251 | 0.239 | 0.276 | 0.248 | 0.245 |

The early-window ratio gain ranged from −2.24 to −1.65 across fits and the full-window gain ranged from −0.32 to −0.14. These separate fits quantify how the selected window changes the fitted association. [Within-challenge C-peptide kinetics](CHALLENGE_DYNAMICS.md)

## Insulin response to a controlled intravenous dose increase

Oxford provided 24 daytime/nighttime pairs of low- and high-stage insulin at infusion rates of 10 and 50 mU/m²/min. The preparation uses Figure 5A and the cross-checks against the insulin-normalized disposal values in Figure 2. Maastricht provided eight usable clamp triples at 10 and 40 mU/m²/min before acclimation, after acclimation, and after a 10-day post-acclimation period. One participant lacks the high stage at all three visits. Supplemental Table 3 gives measurements in mU/L, converted here to pmol/L using a factor of six. Oxford's daytime session is the reference regardless of session order. [Oxford protocol and source workbook](https://pmc.ncbi.nlm.nih.gov/articles/PMC7619395/) · [Maastricht protocol and source workbook](https://doi.org/10.1038/s41467-021-21813-0)

We compute the observed slope `k = (Ihigh − Ilow)/(dosehigh − doselow)` and predict the high-stage insulin at a separate session as `Ilow,new + k (dosehigh − doselow)`. It would behave as an inverse clearance under steady state with constant endogenous entry between stages and dose-independent clearance. Those assumptions are not guaranteed. The released stage means retain any contribution from endogenous secretion and concentration-dependent kinetics. The test evaluates the infused-insulin dose response, and the units and scores differ from the serum concentration-ratio analysis.

| Calibration → target | People | Other-study high mean | Carry the reference high measurement | Other-study dose slope | Same-person reference dose slope |
| --- | ---: | ---: | ---: | ---: | ---: |
| Oxford → Maastricht post-acclimation | 8 | 351.89 | 52.77 | 92.32 | 32.09 |
| Oxford → Maastricht 10 days later | 8 | 371.77 | 38.85 | 109.86 | 24.26 |
| Maastricht → Oxford night | 24 | 277.07 | 105.39 | 123.94 | 59.48 |

All errors are mean absolute errors in pmol/L. The external slope uses only the other study's reference visits. The same-person slope uses only the person's own reference clamp. Both slope models use measured low-dose insulin from the target session and withhold the high-dose measurement. The stage-contrast model leaves endogenous secretion and whole-body clearance unresolved.

## Comparison with Oxford's modeled clearance

The Oxford analysis deconvolves C-peptide to estimate pre-hepatic insulin secretion and computes whole-body clearance as total insulin input divided by measured steady-state insulin. We compare night-minus-day log changes in their Figure 5E estimates with changes in C-peptide-to-insulin from Figure S4 and Figure 5A and in the inverse two-stage dose slope. The preparer checks subject-number sequences, the published night-minus-day clearance differences and the basal identity between modeled secretion, measured insulin and modeled clearance. This is a comparison of methods with shared assays and participants. [Oxford study, models and workbook](https://pmc.ncbi.nlm.nih.gov/articles/PMC7619395/)

| Cohort | Clamp stage | People | No clearance change MAE | C-peptide-to-insulin MAE | Inverse dose slope MAE |
| --- | --- | ---: | ---: | ---: | ---: |
| MASLD | Basal | 12 | 0.270 | 0.001 | 0.298 |
| MASLD | Low | 12 | 0.140 | 0.183 | 0.139 |
| MASLD | High | 12 | 0.116 | 1.138 | 0.132 |
| Controls | Basal | 12 | 0.356 | 0.047 | 0.411 |
| Controls | Low | 12 | 0.237 | 0.629 | 0.169 |
| Controls | High | 12 | 0.144 | 0.794 | 0.065 |

At basal conditions, both methods use the same measured insulin denominator and closely related C-peptide-derived numerators. During insulin infusion, the authors' clearance calculation also counts the exogenous input. The bare concentration ratio omitted this input and performed worse than persistence at both infusion stages in both cohorts. In MASLD at low insulin, the mean ratio change even pointed in the opposite direction from the modeled clearance change (−0.077 versus +0.106). Log changes avoid assigning absolute clearance units to either proxy.

### Twelve-week weight-loss follow-up

Figure 7 reports 11 people with MASLD measured before and after the lifestyle intervention during paired daytime and nighttime clamp visits. Figure 7J supplies measured insulin and Figure 7K supplies estimated secretion. We derived a relative basal clearance change from the authors' basal definition `Δlog(ISR/I)`. It includes changes in endogenous secretion or clearance inferred under the authors' steady-state and C-peptide kinetic assumptions. The comparison uses those estimates directly and fits no trajectory. The follow-up summary leaves clearance blank at the infusion stages, where the calculation would also require the administered insulin input on the same scale.

| Session | People | Mean log change in modeled secretion | Mean log change in insulin | Mean log change in basal apparent clearance |
| --- | ---: | ---: | ---: | ---: |
| Day | 11 | −0.058 | −0.501 | +0.443 |
| Night | 11 | −0.282 | −0.523 | +0.241 |

The modeled secretion decline accounts for a greater share of the mean log insulin decline at night. A positive inferred change in basal clearance appears in both sessions. Ten baseline insulin profiles in Figure 7J match a unique profile in Figure 5A at all six clamp stages. The ten matching records also preserve ISR pairing across stages within 0.4% relative scaling. The eleventh does not match exactly across the figures. Keeping the ten exact matches gives basal clearance changes of +0.517 by day and +0.271 at night. The primary table keeps all 11 records in Figure 7's own numbered series. This is an uncontrolled pre/post comparison in people with MASLD. [Oxford weight-loss results and source workbook](https://pmc.ncbi.nlm.nih.gov/articles/PMC7619395/#fig7)

## Reproduction

The preparer uses Python with `pandas`, `requests` and `openpyxl`. It verifies public input files by checksum. Participant rows and original workbooks stay in ignored `data/build/` paths. The five report CSVs contain study aggregates.

```sh
python3 -B scripts/prepare_pancreas.py
lake build nutriform
.lake/build/bin/nutriform ir physiology pancreas
```
