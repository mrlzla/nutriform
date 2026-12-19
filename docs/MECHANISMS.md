# Which mechanisms improved predictions?

The [meal follow-up](MEALS.md) tests whether the Hohenheim gap changes when the simulation includes drink timing and energy compensation. It also checks meal order and food combinations in independent orange juice trials.

**The clearest gain came from the acute HFCS model.** Its first-hour glucose prediction error fell from 28.07 to 12.64 mmol·min/L across two excluded challenges. The improvement was concentrated in the higher-dose adult study. The combined six-hour simulator also improved its HFCS liver-fat estimates, while its average liver-fat error across all five arms increased slightly. The default simulator stays unchanged.

These are retrospective checks of human study means. Each external outcome was excluded from its own calibration. Several comparisons were examined during earlier development. The models were developed with knowledge of those results, so none of these numbers is a prospective performance guarantee. A finding about glucose during the first hour cannot settle a claim about chronic insulin resistance. None of the included studies compares OJ and HFCS directly under the same protocol.

| Outcome and excluded data | Comparator MAE | New MAE | Interpretation |
|---|---:|---:|---|
| First-hour signed glucose iAUC, [Patterson](https://pmc.ncbi.nlm.nih.gov/articles/PMC6497393/) and [Le](https://pmc.ncbi.nlm.nih.gov/articles/PMC3306467/) | 28.07 | 12.64 mmol·min/L | Four-arm linear fit vs calibrated glucose and fructose curves with a mixture correction. The previous separate quadratics scored 20.12. |
| Liver fat, [Davis HFCS doses](https://pmc.ncbi.nlm.nih.gov/articles/PMC9030734/) | 0.1870 | 0.1417 percentage points | Three doses from one trial. The fitted retention parameter changed substantially. |
| Liver fat, Davis and Johnston | 0.5047 | 0.5076 percentage points | The pure fructose error increased. |
| Matsuda change, [Price OJ and sucrose pilot](https://pmc.ncbi.nlm.nih.gov/articles/PMC7996959/) | 0.2995 | 0.2993 index units | Essentially unchanged in the six-hour simulator. |
| OJ plus pomace, [Guzman 2](https://doi.org/10.1093/jn/nxab017) and [Huang](https://doi.org/10.1038/s41387-019-0091-z) | 2.31 | 1.16 mg/dL | The new timing model ties the earlier dose-proportional rule. The comparator here is additive fiber. |
| Matched GI × fiber breakfast categories, [Silva](https://doi.org/10.3945/jn.114.195339) | 2.88 | 3.00 percentage points | Glucose AUC relative to the reference meal. Adding the factorial interaction worsened transfer. Insulin AUC error rose from 18.50 to 22.17 points. |

## Nonlinear uptake and gastric timing in the simulator

[Nonlinear dose response](DOSE_RESPONSE.md) uses graded human glucose challenges, fructose absorption and the effect of co-ingested glucose. [Fiber kinetics](FIBER_KINETICS.md) separates four gastric delivery bins from intestinal uptake. [KineticTransfer](../NutriForm/Validation/KineticTransfer.lean) connects both to the existing six-hour physiology. Each day splits the dose before calculating absorption. A gram of unavailable fructose reduces the modeled energy supply by 4 kcal. Replacement displaces the full ingested dose. Delayed carbohydrate stays in the gut ledger and remains available to later blocks. Energy recovery by colonic fermentation is outside this calculation. As in the previous simulation, the entire non-fructose share is treated as glucose equivalent.

The model refits the same retention grid in each variant against the [Sobrecases](https://pubmed.ncbi.nlm.nih.gov/20483648/) 16% relative increase in intrahepatic lipid. The [original protocols](TRANSFER.md) supply the remaining doses, serving counts, energy assumptions and baseline scaling. For liver fat the excluded protocols are [Johnston](https://www.gastrojournal.org/article/S0016508513010408/pdf) and Davis. The separate Matsuda readout refits an affine function of the simulated clamp signal using four Davis arms and excludes Price. These are endpoint-specific splits.

| Variant | Fitted retention | Training relative change | Johnston fructose error | Johnston glucose error | Davis HFCS MAE |
|---|---:|---:|---:|---:|---:|
| Previous | 0.07 | 16.17% | 0.0280 | 1.9344 | 0.1870 |
| Nonlinear uptake | 0.12 | 16.04% | 0.1786 | 1.9344 | 0.1417 |
| Fiber timing | 0.07 | 16.17% | 0.0280 | 1.9344 | 0.1870 |
| Both | 0.12 | 16.04% | 0.1786 | 1.9344 | 0.1417 |

The fitted retention parameter absorbs part of the change in estimated substrate availability. Johnston's 217.6 g/day fructose divided four ways is above the last 50 g pure-dose absorption anchor. None of these protocols used the calibrated enzyme-treated pomace formulation. There is no measured ordinary-pulp viscosity adjustment, so the fiber variant ties its comparator here.

In the pomace trials the gastric-only, intestinal-only and 50:50 allocations all fit the same first-bin contrast and produce the same held-out peak estimates. The 2-hour glucose-area MAE was 262.21 against 274.27 mg·min/dL for additive fiber. All three allocations severely underestimated Huang’s reduction. The unfortified high-pressure juice comparison also failed, with a predicted 0 against −7.80 mg/dL. In two excluded arms of the same oat trial the viscosity rule had 14.80 min error against 12.50 min for a fixed half-time. Detailed [predictions and assumptions](FIBER_KINETICS.md) make these limitations explicit.

## Additional excluded orange juice cohort

The direct Matsuda regressions here are a separate alternative to the physiological simulator. They use the seven nonduplicated [Davis training arms](INTERACTIONS.md). Compare an intercept plus linear glucose and fructose, a cross-product, separate saturation `[1,G/(K+G),F/(K+F)]`, and shared saturation `[1,G/(K+G+F),F/(K+G+F)]`. As before, 1 unit represents 25% of energy requirement. The shape grid uses K at 2.5%, 5%, 10%, 20%, 40%, 80% and 160% of energy requirement. Choose the lowest mean squared leave-one-arm-out error within Davis, then refit all seven arms. The shared fit selected the lower grid edge. Those training scores are tuning diagnostics.

Two Hohenheim publications describe one 26-person crossover, NCT02974478. Together they supply three two-week changes. The meal-timing paper reports +0.07 with meals and −0.89 between meals. The beverage paper rounds the same between-meal arm to −0.9 and reports −0.8 for cola. We use the more precise juice value once. Cola was last in both sequences. The assigned sugar dose was 20% of energy requirement per the beverage paper, which gives sucrose/glucose/fructose shares of 33/33/34 for OJ and 20/41/39 for cola. The cola is a separate formulation and carries no HFCS label. The timing contrast was statistically nonsignificant. [Meal timing, Table 1](https://pmc.ncbi.nlm.nih.gov/articles/PMC5916905/), [Büsing et al., §§2.1–2.2 and Table 1](https://doi.org/10.1016/j.clnu.2018.02.028).

| Model | Price MAE | Hohenheim MAE | Price predicted OJ minus sucrose | Training arm CV MSE |
|---|---:|---:|---:|---:|
| Linear, equal weights | 0.4154 | 0.5144 | +0.0557 | 0.1505 |
| Linear with product | 0.3122 | 0.4949 | +0.0980 | 1.2228 |
| Separate saturation | 0.3092 | 0.4733 | +0.0390 | 0.0080 |
| Shared saturation | 0.4235 | 0.4981 | +0.0059 | 0.0582 |
| Linear, inverse variance | 0.4168 | 0.5137 | +0.0518 | 0.1444 |
| Product, inverse variance | 0.3198 | 0.4953 | +0.0921 | 1.2420 |
| Separate saturation, inverse variance | 0.3158 | 0.4751 | +0.0380 | 0.0088 |
| Shared saturation, inverse variance | 0.4272 | 0.4995 | +0.0055 | 0.0540 |

Separate saturation selected K = 10% of energy requirement. It improved the arm means while missing the Price contrast of +0.60, which itself had p = 0.53. Both Hohenheim juice periods receive the same input. A [Lean proof](../NutriForm/Validation/UncertaintyProofs.lean) shows that any common prediction has a sum of absolute errors of at least 0.96 on those two reported means. That is a limitation of the input representation. The observed gap alone cannot identify a causal timing effect.

The alternate Hohenheim calculation interprets 20% as energy from juice and uses the timing report's 8.9 g sugar per 43 kcal with 3.2 g sucrose, 2.7 g glucose and 3.0 g fructose. The alternate Price calculation counts the remaining 12% of carbohydrate as glucose. The CLI reports both. With correlation 0.5 the weighted separate-saturation gap for Price falls from +0.0380 to +0.0051 under that alternative.

## How uncertainty enters calibration

- **Davis.** The [dose study](https://pmc.ncbi.nlm.nih.gov/articles/PMC9030734/) and [five-beverage report](https://pmc.ncbi.nlm.nih.gov/articles/PMC10780640/) both provide baseline and week-two SEMs in Table 2. For each change, estimate variance as `SE₀² + SE₁² − 2ρ SE₀ SE₁`. Fit with equal weights or inverse variances. Propagate each observation's influence using the linear fit to unit outcome vectors. Assume independent groups. For differences, subtract design vectors before propagating their shared error.
- **Yau.** The seven men received all four calibration drinks. Use the four reported [glucose iAUC SDs](https://www.mdpi.com/2072-6643/9/2/135) and an assumed common correlation. For influence coefficients multiplied by SDs, `v`, the fitted-mean variance is `[(1−ρ) Σvᵢ² + ρ(Σvᵢ)²]/7`. Weighted additive regression uses marginal inverse variances. The extra saturation check solves the pure-dose and half-dose mixture equations at K = 57 g. Its reported SE conditions on that fitted K.
- **Sensitivity.** The export evaluates ρ = 0, 0.5 and 0.9. These are assumptions. At 0.5 the nonlinear HFCS means are 65.83 ± 15.85 for Patterson and 77.27 ± 33.07 for Le in mmol·min/L. The reported ± values are one conditional standard error. The latter ranges from 19.72 to 44.44 across correlations. The CSV includes descriptive normal bands of ±1.96 SE. The small samples and unmeasured covariances limit their interpretation.
- **Independent shape sensitivity.** Starting with the [Meyer-Gerspach raw curves](https://doi.org/10.6084/m9.figshare.2743669.v2), remove each of the 12 lean participants across all challenges. Rebuild the glucose shape and refit the mixture correction to Yau. The HFCS forecasts span 65.41–66.34 for Patterson and 72.69–82.08 for Le. The corresponding jackknife SEs are 0.78 and 8.50, computed as the square root of `(n−1)/n Σ(estimateᵢ−mean)²`. These describe variation in the external shape sample and are reported separately from Yau-based uncertainty.

The model bands do not represent individual prediction intervals, and omit calibration model selection, target-study sampling error, digitization, uncertainty in the absorption curve and differences between study populations. The weights did not consistently improve held-out errors. Full details are in [Calibration](../NutriForm/Validation/Calibration.lean), [Uncertainty](../NutriForm/Validation/Uncertainty.lean) and [Jackknife](../NutriForm/Validation/Jackknife.lean).

## Factorial identification

The two [randomized breakfast factorials](FACTORIAL.md) independently cross GI and fiber categories within a cohort. Their glucose interactions were +1.04 and −4.36 percentage points relative to the low-GI low-fiber meal. Insulin interactions were +33.02 and −1.79. Both changed sign and both worsened transfer. Meal composition, GI and fiber dose, observation window and population differ. These trials cannot supply a juice-specific coefficient for hesperidin, vitamins, or fiber viscosity. The [recipe audit](INTERACTIONS.md) still applies.

## Run

```sh
lake build
lake test
bin=.lake/build/bin/nutriform
$bin ir validate mechanisms
$bin ir validate mechanisms transfer
$bin ir validate mechanisms uncertainty
$bin ir validate mechanisms dose
$bin ir validate mechanisms fiber
$bin ir validate mechanisms factorial
mkdir -p data/build
$bin ir validate mechanisms csv > data/build/uncertainty.csv
$bin ir kinetics pomace 60 replace 7 0.5
$bin ir kinetics hfcs55 125 add 7
python3 -B -m unittest discover -s scripts
```

`ir kinetics` uses available carbohydrate grams per day over three servings. The optional gastric share goes from 0 to 1, with 0.5 as the scenario midpoint. A second optional parameter sets a viscosity in cP clipped to the oat assay range of 135–5060. It is an explicit cross-food sensitivity assumption. The CSV has 150 predictions, including repeated correlation scenarios, from two Matsuda cohorts and two HFCS challenges. The full command prints the other endpoint-specific comparisons. All fits and scoring run in Lean.
