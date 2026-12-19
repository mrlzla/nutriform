# Food and gastric emptying

`nutriform personal digestion` prints the fitted parameters, calibration and held-out comparisons, an error summary, and paired-participant aggregates. `nutriform personal digestion unblended-vs-soup` prints one comparison. Use the `id` column to select any other trial comparison. A positive delta means the treatment took longer than its reference to reach half-emptying.

The endpoint is MRI gastric content volume half-time, in minutes. This volume can include secretions and can change when water separates from a meal. The analysis uses the study authors' reported half-times from serial images. The scan schedules and curve methods differed across trials, so the benchmark predicts within-study differences. Each comparison concerns the stated portions, preparations and study group.

## Calibration

- **Energy and thickening.** In Camps et al. (2016), 15 healthy men received four 500 mL dairy shakes in a randomized 2 × 2 crossover. The thin and thick shakes had half-times of 26.5 and 41.0 minutes at 100 kcal, and 69.5 and 81.9 minutes at 500 kcal. The fitted energy effect averages the two within-viscosity contrasts, yielding **0.104875 min/kcal**. The fitted thickening effect averages the two matched-energy contrasts, yielding **13.45 minutes** per experimental thin-to-thick change. The 2018 breath-test comparison reused the same study under NTR4573 and supplies no independent validation. [2016 trial](https://doi.org/10.3945/ajcn.115.129064), [2018 methods comparison](https://doi.org/10.1111/nmo.13317)
- **Intact form.** In Krishnasamy et al. (2020), 18 healthy adults took 178 kcal portions of whole apples, puree and juice with water to match the final volume. The respective half-times were 65, 41 and 38 minutes. Averaging the whole-versus-puree and whole-versus-juice contrasts gives **25.5 minutes** for the intact apple form. The additive model puts puree and juice in the same form category and predicts zero for their 3-minute observed contrast. [Apple crossover](https://doi.org/10.1093/jn/nxaa191), [full study protocol and results](https://nottingham-repository.worktribe.com/preview/4611790/Krishnasamy_%202020%20finalaccepted%20pdf%20JN-2019-1474_R3.pdf)

The fitted model sums the calorie, experimental thickening and intact-form effects. For a transfer comparison, the retained-particle term is applied to flakes versus oat flour and solid food served with water versus the same blended soup. The dairy processing comparisons share the model's thin/liquid coding and receive only the energy term. The calorie slope was fitted with volume fixed and therefore cannot estimate independent effects of changing drink volume. The benchmark includes no volume, viscosity-by-energy, clotting, or phase-separation parameters.

## Whole-study holdouts

All rows below were excluded from fitting. Reported values are minutes. The thickened-water check uses arm medians and different numbers of available scans, so the aggregate benchmark covers the four mean contrasts only.

| Excluded comparison | Observed t50 delta | Energy-only delta | Food-model delta |
| --- | ---: | ---: | ---: |
| Flake vs flour porridge, matched recipe and water, n = 8 | +10.0 | 0.0 | +25.5 |
| Chicken and vegetables with water vs the same meal as blended soup, n = 18 | −15.0 | 0.0 | +25.5 |
| UHT vs pasteurized bovine milk, 500 mL, n = 20 | +13.0 | +0.50 | +0.50 |
| Formula vs breast milk consumed by lactating adults, 200 mL, n = 14 complete pairs | +5.1 | −0.61 | −0.61 |
| Highest vs lowest initial viscosity of nonnutritive locust-bean-gum liquid, separate medians with n = 6 and 8 | +2.0 | 0.0 | +13.45 |

Across the four held-out mean contrasts, the food model had **18.55 minutes** study-weighted mean absolute error. The energy-only model had **10.80 minutes** and predicting zero change had **10.78 minutes**. The food model got the direction of two of the four observed mean contrasts. These scores are descriptive. Some study differences were imprecise, including the soup t50 comparison (P = 0.06) and the bovine milk t50 comparison (P = 0.051).

- The flake porridge visibly separated into a liquid layer that emptied first. The soup study attributed the faster decline in unblended meal volume to water emptying ahead of the solids. These results explain why a fixed intact-form delay cannot transfer across preparations. [Mackie et al. porridge crossover](https://doi.org/10.1152/ajpgi.00005.2017), [Marciani et al. soup crossover, Table 2](https://doi.org/10.3945/jn.112.159830)
- The UHT and pasteurized milks contained 1340 and 1320 kJ, respectively. Their differing profiles despite similar energy are a test of the model's inability to capture heat treatment. The UHT trial also reported higher peripheral essential amino acid appearance with the longer gastric volume retention. Gastric volume half-time alone does not establish the rate of digestion, intestinal nutrient delivery, or absorption. [Milan et al. TuMMI trial](https://doi.org/10.1016/j.ajcnut.2024.03.002)
- The nonnutritive liquid comparison changes the starting viscosity in a different matrix from the calibration shakes. Its largest observed contrast was 2 minutes between the two extreme-viscosity arm medians. Dilution in the stomach and different available arm counts limit the comparison. [Marciani et al. viscosity crossover, Table 2](https://doi.org/10.1093/jn/130.1.122)

## Paired participant observations

Camps et al. (2021) enrolled 16 lactating adults and obtained both t50 estimates for 14. The paper reports a formula-minus-breast-milk difference of **+5.1 minutes** with a 95% confidence interval of **−19.0 to +29.2**. The MRI scans extended to 60 minutes and the authors estimated t50 from fitted curves, which sometimes extended beyond the scan window. This experiment measured adults consuming milk. [Milk crossover, Table 1 and Figure 3](https://pmc.ncbi.nlm.nih.gov/articles/PMC8643590/)

The original data are available by request. The public figure draws a line between each person's two outcomes. The extraction follows the solid and dashed lines between the fixed treatment columns and transforms pixel rows into minutes with the 0 and 200 minute ticks. The recovered group means are 81.18 and 76.06 minutes versus the published 81.0 and 75.9. The recovered paired mean is **+5.13 minutes**, paired SD is **44.85 minutes**, and formula was slower for **10 of 14**. The no-change and energy-only predictions have 34.42 and 34.68 minutes of mean absolute error across the 14 participants. The reported post-hoc subgroup with initial gastric volume differences below 20 mL has a recovered mean difference of +20.06 minutes and SD of 24.63. The main holdout uses all 14 complete pairs. These individual measurements describe heterogeneity in one cohort and do not determine an individual's digestion time from food alone. [Published paired plot](https://pmc.ncbi.nlm.nih.gov/articles/PMC8643590/#F3)

Run `python3 scripts/prepare_gastric_food.py` with NumPy and Pillow to reproduce the extraction. The script downloads the journal figure via the PMC CDN, checks the exact source image, reconstructs the lines, checks four group means against the paper, and writes the local pairs and aggregate CSV to ignored `data/build/gastric_food/`. The public Lean code and command contain aggregates only.
