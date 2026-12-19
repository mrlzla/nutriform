# Updating personal blood-marker forecasts after a diet switch

End-of-first-period lab results lowered mean absolute error for all three markers in both study transfers when added to the earlier day-seven model. Carrying each person's last measurement forward still gave lower error for four of the six outcome and trial combinations. The largest gain relative to its paired standard error was for HOMA-IR in the held-out low-fat versus ketogenic trial. [Earlier feeding forecasts](FEEDING_PANEL.md)

## Data and forecast timing

- The NIH ultra-processed versus unprocessed feeding crossover (UPF) supplies 20 people. The original paper places fasting blood collection at entry and on the final days of each diet and places oral glucose tolerance tests (OGTTs) at period end. The pinned fasting table indexes these as visits 1, 2 and 3. The OGTT index file gives diet labels, and its period alignment therefore relies on each person's intake sequence plus the protocol timing. [Hall et al. 2019](https://pmc.ncbi.nlm.nih.gov/articles/PMC7946062/) · [UPF release](https://osf.io/khqug/)
- The NIH animal-based ketogenic versus plant-based low-fat crossover (LCLF) supplies 16 people in the complete public baseline roster. The matched fasting and OGTT files put first-period visits on study day 12, 14 or 15 and the second-period visits on day 29. Several first-period endpoint records are dated on the morning crossover day and retain the first diet's label. The date-to-study-day and diet joins are checked in code. [Hall et al. 2021](https://doi.org/10.1038/s41591-020-01209-1) · [LCLF release](https://osf.io/zdwqb/) · [Archive timing audit](../scripts/audit_personal_markers.py)

Forecasts are made at the end of day seven of the second period, corresponding to study day 21. The available information includes entry data, the first diet's endpoint assays, mean measured intake across days 1–7 of the second diet, and its morning day-seven weight change. The analysis assumes the first-period lab results would be available by the cutoff. The later outcome is second-period fasting HOMA-IR, high-sensitivity CRP in mg/L, or the OGTT Matsuda insulin sensitivity index. HOMA-IR uses fasting glucose in mg/dL times insulin in μU/mL divided by 405. Matsuda uses the index reported with each OGTT. The procedure reads the same harmonized panel as the earlier analysis. [Pinned panel preparation](../scripts/prepare_feeding_panel.py)

## Comparators and paired losses

Entry models use age, recorded sex, weight, fat mass, resting expenditure, and an entry assay. The entry assay is HOMA-IR for HOMA-IR and Matsuda forecasts, and hsCRP for hsCRP forecasts. A baseline Matsuda observation is unavailable in the releases. The old day-seven specification adds early intake and weight change. We refit that specification using the same eligible second periods as the new model. The lab update adds the first-period log HOMA-IR, log(1 + hsCRP), and log Matsuda. The report also tests the three-assay update before adding second-period food and weight. Ridge regression uses the original scale for predictions and a fixed penalty of 10. The carry-forward comparator returns the observed first-period value of the target.

Each row trains on one complete study and evaluates the other. The reverse row swaps those roles. Each person supplies one scored outcome. Each model sees the same complete cases for a target, requiring all three prior markers, the relevant entry assay and the observed endpoint. The paired error gain is the mean of each held-out person's absolute error under the comparator minus their absolute error under the day-seven lab update. The SE uses the held-out differences conditional on the fitted models.

| Held-out study | Outcome | n | Entry only MAE | Old day-seven MAE | Day-seven lab update MAE | Carry-forward MAE | Gain vs old ± SE | Gain vs carry ± SE |
|---|---|---:|---:|---:|---:|---:|---:|---:|
| LCLF | HOMA-IR | 14 | 0.821 | 0.834 | 0.688 | 0.514 | +0.146 ± 0.028 | −0.174 ± 0.204 |
| UPF | HOMA-IR | 18 | 0.735 | 0.728 | 0.711 | 0.744 | +0.017 ± 0.072 | +0.033 ± 0.215 |
| LCLF | hsCRP, mg/L | 11 | 1.725 | 1.684 | 1.660 | 1.173 | +0.024 ± 0.075 | −0.488 ± 0.337 |
| UPF | hsCRP, mg/L | 15 | 2.004 | 2.091 | 1.953 | 1.147 | +0.138 ± 0.115 | −0.806 ± 0.568 |
| LCLF | Matsuda | 15 | 2.116 | 1.998 | 1.928 | 1.119 | +0.071 ± 0.073 | −0.809 ± 0.343 |
| UPF | Matsuda | 18 | 1.194 | 1.153 | 1.139 | 1.201 | +0.014 ± 0.149 | +0.063 ± 0.232 |

Adding second-period food and weight to the entry-plus-first-period model reduced mean absolute error in LCLF and slightly increased it in UPF across all three targets. The paired SE exceeded the size of the gain in all but the LCLF Matsuda transfer, where the gain was 0.119 with SE 0.115. The two cohorts are small and both protocols lacked a washout, so the first-period measurements may capture diet order and carryover as well as a stable person-specific signal. The paired SE captures held-out variation within the two observed studies. Replication across centers, clinical use and causal interpretation remain untested. [Diet-order reanalysis](https://pmc.ncbi.nlm.nih.gov/articles/PMC11473439/)

## Reproduce

From the repository root with Lean, pandas and requests installed, generate the ignored input panel, verify the timing against the original archives, and print the aggregate CSV.

```sh
python3 -B scripts/prepare_feeding_panel.py
python3 -B scripts/audit_personal_markers.py
lake exe nutriform personal markers
```

The CSV includes complete-case train and test sizes, all comparisons, paired gain and SE, number of participants whose errors fell, and mean signed model error. [Lean implementation](../NutriForm/Validation/PersonalMarkers.lean)
