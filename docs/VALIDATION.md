# Can NutriForm predict a study excluded from calibration?

Additional endpoints are documented in [Coronary imaging, ApoB, food matrix and oil oxidation](VASCULAR.md).

The [whole-diet scorecard](DIET.md) adds controlled feeding trials, prospective association checks, uncertainty bounds and repeated study exclusions for LDL-C and nitrogen balance.

The [longitudinal benchmark](LONGITUDINAL.md) evaluates whether adding peak rise to a glucose AUC model improves prediction of later fasting insulin resistance. It also examines prospective diabetes and cardiovascular outcomes.

See [glucose exposure and appetite](REGULATION.md) for participant-level peak and area comparisons, independent meal-size forecasts and meal-phase tests.

The [meal comparisons](MEALS.md) cover food order, added protein and fat, timing and compensation for beverage calories. A separate test uses one glucose challenge to predict another in excluded participants.

See the [new dose and fiber tests](MECHANISMS.md) for combined simulator results, factorial meals, and uncertainty estimates on the orange juice and HFCS predictions.

The [nutrient interaction benchmarks](INTERACTIONS.md) compare products, separate curved responses and additive models on excluded orange juice and HFCS studies. They also show which coefficients remain ambiguous even when the calibration predictions are exact.

See also the [combined sugar and food-processing tests](TRANSFER.md) for fructose, HFCS, orange juice, repeated exercise, sleep debt and recovery. The earlier commands below retain their original scope.

**The fit is too unstable for personal predictions.** It improved average absolute liver-fat error on two excluded trials by about 0.05 percentage points. It missed most of the largest change. When each of the three studies took a turn as the excluded trial, it performed worse than both the original settings and a prediction of zero change. The original model remains the default.

![Held-out liver fat changes and training error across the delivery grid](validation.svg)

These are retrospective checks on published group summaries. The studies were known during model development. Excluding outcomes from numerical fitting protects against one source of leakage. This analysis was not prospectively registered or blinded. The main validation endpoint is **liver fat**, a different quantity from insulin sensitivity. The [beverage test](#does-glucose-alone-explain-the-beverage-results) uses the Matsuda insulin sensitivity index directly, with a separate statistical model.

## Reproduce the analysis

```sh
lake build
lake test
bin=.lake/build/bin/nutriform
$bin ir validate predict
$bin ir validate
$bin ir validate folds
$bin ir validate 1/2
$bin ir validate juice
$bin ir breaks
$bin ir routine 1 70 30 8.5
$bin ir drinks 50 replace 0
$bin ir drinks 50 add 0.05
```

`ir validate grid` and `ir validate csv` emit exact rational CSV. The former contains all candidate losses. The latter includes arm-level results for training, primary testing and cross-validation. `python3 scripts/validation_plot.py` renders the chart and writes `data/build/validation-grid.csv` and `data/build/validation-arms.csv`. Python performs no fitting.

## Calibration and identification

[Training.lean](../NutriForm/Validation/Training.lean) runs the [dynamic engine](DYNAMICS.md) on the three Luukkonen arms, minimizing the sum of squared errors in absolute liver-fat change. It also contains held-out protocol inputs and baselines. [Holdout.lean](../NutriForm/Validation/Holdout.lean) adds the two studies' outcomes downstream. The primary predictions were generated before coding the scoring table and are pinned in [Tests.lean](../Tests.lean). [Proofs.lean](../NutriForm/Validation/Proofs.lean) checks that the trial identifiers are disjoint, the selected candidate minimizes the supplied grid loss, and every secondary fold excludes all arms from its test study. These guarantees are conditional on the study encoding.

The search covers 98 parameter sets. At a six-hour step with dietary saturated and unsaturated fat energy S and U, and lipid release R, the hepatic input before rounding and the zero floor is

$$
15+a(S-125)+b(U-125)+0.15R.
$$

Both delivery coefficients vary independently over 0, 0.02, …, 0.12. VLDL clearance per step is either 0.50 or 0.25. Centering on 125 kcal from each fat preserves the reference diet's steady state. The original coefficients 0.08 and 0.04 reproduce the earlier formula for nonnegative inputs. All other settings are held fixed.

| Parameter | Result | Interpretation |
|---|---:|---|
| Marginal saturated-fat delivery a | 0.10 | Best on this grid under the primary assumptions |
| Marginal unsaturated-fat delivery b | 0.00 | Boundary solution. It does not imply zero biological uptake. |
| VLDL clearance | 0.25 and 0.50 tie | No distinction from these liver outcomes. The tie rule retains 0.50. |

Both clearance values yield identical predictions for all three fitted arms. They produce different final circulating VLDL lipid in the saturated-rich simulation, 158.90 vs 79.49 modeled kcal, respectively. Independent kinetic measurements of secretion and clearance could distinguish them, given a model connecting the pool to the assay. A single concentration is not a clearance measurement. The grid optimum is not a confidence interval. There are only three training observations and the sugar arm has no direct leverage on the two added-fat terms. Its large residual is an important failure.

### Study inputs and measurement assumptions

- **Calibration.** Luukkonen et al. assigned 38 participants to 21 days of 1,000 additional kcal/day. The idealized fat supplements are 76% or 21% saturated by fatty-acid fraction. The carbohydrate supplement is simple sugars. Liver triglyceride before/after means were 4.9/7.6, 4.8/5.5 and 4.3/5.7%. The engine subtracts rounded means. These are absolute percentage points, unlike the relative changes used for the earlier constant-flow fits. [Study design and results](https://pmc.ncbi.nlm.nih.gov/articles/PMC7082640/)
- **Primary test 1.** LIPOGAIN used palm- or sunflower-oil muffins for 49 days, averaging 750 kcal/day. Fat, carbohydrate and protein supplied 51%, 44% and 5%. The measured saturated fractions were 53.5% and 10.7%. The baseline liver-fat medians were 0.96% and 0.75%, respectively. [Rosqvist et al. 2014, Tables 1–2 and dietary intervention](https://diabetesjournals.org/diabetes/article-pdf/63/7/2356/579349/2356.pdf)
- **Primary test 2.** LIPOGAIN-2 used 56 days of weight-gain-targeted muffins containing about 40 g of oil/day. We use 360 fat kcal/day and the reported 44:51 carbohydrate-to-fat energy ratio. The study references the earlier oils. We reuse those fractions. Baseline medians were 1.46% and 2.02%. The interval excludes the subsequent caloric restriction phase. [Rosqvist et al. 2019, intervention, Table 1 and results for Figure 2A](https://doi.org/10.1210/jc.2019-00160)

Every arm starts from a common synthetic reference state and a 2,000 kcal/day nonprotein background, in four equal steps. Extra food is added to that background. Real participants could compensate by eating less of other foods or expending more energy. The primary analysis sets compensation to zero. Protein, actual intake timing, individual baseline physiology and changes in lean tissue are missing. The dynamic model pools digestible carbohydrate as glucose equivalents here.

The measurement rule multiplies the model's fractional liver-lipid change by the published baseline liver-fat percentage. It assumes proportionality and fixed liver size. The studies used different imaging methods. In the two test studies this rule applies a **median baseline to a modeled relative shift to predict a mean absolute change**. This approximation can bias magnitudes. No participant-level distributions or paired standard errors are inferred.

### Primary results

| Study and arm | Observed | Fitted | Error | Original |
|---|---:|---:|---:|---:|
| Training · saturated-rich | +2.70 | +2.89 | +0.19 | +2.67 |
| Training · unsaturated-rich | +0.70 | +0.71 | +0.01 | +1.77 |
| Training · simple sugars | +1.40 | +0.12 | −1.28 | +0.12 |
| LIPOGAIN · palm | +0.56 | +0.16 | −0.40 | +0.18 |
| LIPOGAIN · sunflower | +0.04 | +0.02 | −0.02 | +0.10 |
| LIPOGAIN-2 · palm | +1.54 | +0.23 | −1.31 | +0.26 |
| LIPOGAIN-2 · sunflower | −0.09 | +0.05 | +0.14 | +0.25 |

All changes are percentage points. Positive error means overprediction. Each arm gets equal weight. Observations from one study are related. Neither arm counts nor grid points are independent replications.

| Evaluation | Fitted MAE | Original MAE | Zero-change MAE | Fitted MSE | Original MSE |
|---|---:|---:|---:|---:|---:|
| Training, 3 arms | 0.49 | 0.79 | 1.60 | 0.56 | 0.92 |
| Held out, 4 arms | 0.47 | 0.52 | 0.56 | 0.48 | 0.47 |
| Leave one study out, 7 predictions | 1.17 | 0.63 | 1.00 | 2.41 | 0.67 |

MAE is mean absolute error in points. MSE is mean squared error in points squared. The primary fit preserved the palm-over-sunflower ordering in both studies, but its average signed error was −0.40 points and its error on the largest palm response dominated MSE. The fitted effect differences between oils were about 0.14 and 0.18 points against reported differences of 0.52 and 1.63.

**Cross-validation.** Each fold refits the same grid on two studies and predicts the third, always excluding the whole study. Training on the two muffin trials selected a = 0.12 and b = 0.06 and predicted 5.75, 2.70 and 0.12 points for the Luukkonen arms. The error in that fold explains the poor overall performance. These folds reuse the same three studies and do not provide additional independent evidence.

**Sensitivity to expenditure.** Refitting with 50% and 100% of additional nonprotein intake offset by increased expenditure gives (a,b) of (0.10,0.02) and (0.12,0.02). The corresponding primary held-out MAEs are 0.48 and 0.48 points. This changes expenditure while keeping food inputs fixed. It does not simulate the effects of displacing other foods. To inspect the experimental fit without changing the defaults, append `fitted` to a dynamic trace, e.g. `ir dynamic trace 7 400 500/9 500/9 2000 fitted`.

## Movement and sleep

[Context.lean](../NutriForm/Insulin/Context.lean) implements a six-hour activity block and a sleep opportunity modifier. [ContextProofs.lean](../NutriForm/Insulin/ContextProofs.lean) checks that session energy is counted exactly once and that sleep changes do not create or remove energy.

`ir routine DAYS KG MINUTES SLEEP_HOURS [FUEL_SHARE]` runs five alternatives with the same reference food, replacing quiet sitting with one session in the third block. A 70 kg, 30-minute example gives these approximate costs.

| Mode | METs | Extra kcal/day |
|---|---:|---:|
| Quiet sitting | 1.0 | 0 |
| Slow walking, 2.0–2.4 mph | 2.8 | 63 |
| Walking, 2.8–3.4 mph | 3.8 | 98 |
| Resistance training, multiple exercises | 3.5 | 87.5 |
| Stationary cycling, 90–100 W | 6.0 | 175 |

Net cost uses $(MET-1)\times kg\times hours$. The values are population approximations. [2024 Compendium, inactivity](https://pacompendium.com/inactivity/), [walking](https://pacompendium.com/walking/), [conditioning](https://pacompendium.com/conditioning-exercise/), [cycling](https://pacompendium.com/bicycling/)

The optional fraction, default 0.5, directs part of extra demand toward carbohydrate oxidation. One fifth of that target adds to the glucose uptake target. The remaining requirement may use glycogen. These fractions are exploratory and do not distinguish contraction physiology at equal energy cost. No long-term training adaptations are modeled. A lower simulated insulin signal cannot be interpreted as measured sensitivity.

### Activity breaks tested separately

`ir breaks` fits active-to-sitting ratios of post-meal incremental area under the curve (iAUC) from a 19-person crossover with two minutes of light walking every 20 minutes. It predicts three-minute walking breaks every 30 minutes in a separate study of 24 adults with type 2 diabetes. The two schedules share a nominal 10% duty fraction. Only the relative reduction is forecast independently. The displayed absolute prediction uses the test study's sitting level for normalization. [Dunstan et al.](https://pubmed.ncbi.nlm.nih.gov/22374636/), [Dempsey et al.](https://pubmed.ncbi.nlm.nih.gov/27208318/)

| Outcome | Predicted walking reduction | Observed walking reduction | Observed resistance-break reduction |
|---|---:|---:|---:|
| Glucose iAUC | 24.64% | 38.84% | 39.26% |
| Insulin iAUC | 23.53% | 36.11% | 37.26% |

The walking rule underestimates both reductions. The meals, observation windows and populations differ. The resistance result is descriptive. These short-term areas are not measures of long-term insulin resistance and were not fitted into the six-hour simulation.

### Sleep transfer failure

A nine-person clamp study after one night of 4 vs 8.5 hours in bed reported endogenous glucose production of 4.4 vs 3.6 and disposal of 32.5 vs 40.7 µmol/kg lean mass/min during the clamp. As a sensitivity exercise the engine interpolates hepatic and peripheral response multipliers from 1 at 8.5 hours to 3.6/4.4 and 32.5/40.7 at four hours. The input is time in bed. Durations outside that range are rejected. Repetition applies the same modifier each day without modeling adaptation. [Donga et al.](https://pubmed.ncbi.nlm.nih.gov/20371664/)

If inverse hepatic response is used as a proxy for the restricted-to-normal clamp production ratio, this rule predicts **1.20** for 4 vs 8 hours. After five nights, Rao et al. reported 0.19 vs 0.30 mg/kg/min, a ratio of **0.63**, the opposite direction. Peripheral sensitivity decreased 29% in that study. The ratio comparison eliminates the different units but cannot eliminate differences in clamp protocols or sleep duration. The transfer assumption fails this check. Leave the sleep modifier neutral at 8.5 hours when testing other mechanisms. [Rao et al., Table 2 and Figure 2](https://pmc.ncbi.nlm.nih.gov/articles/PMC4399283/)

## Does glucose alone explain the beverage results?

**No single sugar exposure reliably accounts for the studied outcomes.** HFCS-55, fruit juice and sucrose deliver combinations of sugars. The index, comparator, dose and energy context matter.

### Direct test of a glucose-only explanation

A randomized seven-week trial of 94 healthy men compared 80 g/day of glucose, fructose or sucrose with avoiding sweetened beverages. The reported medians for a tracer-based hepatic fatty-acid synthesis marker were 11.0, 19.7, 20.8 and 9.1%/day, respectively. A model using only glucose supplied by the test drink assigns the same value to control and pure fructose. Lean proves that matching both displayed medians needs at least 5.3 percentage points/day of symmetric error per arm. A glucose-only linear estimate for sucrose gives 10.05 and an additive sugar estimate gives 15.35, both below 20.8. This is a within-study test of a hepatic synthesis marker. It does not establish a causal insulin-resistance effect. [Geidl-Flueck et al.](https://pubmed.ncbi.nlm.nih.gov/33684506/)

### Fit on HFCS and test on orange juice and sucrose

`ir validate juice` uses [Beverage.lean](../NutriForm/Validation/Beverage.lean) and [its proofs](../NutriForm/Validation/BeverageProofs.lean). Higher Matsuda index means greater estimated insulin sensitivity. The training data are changes calculated from rounded group means of 3.6→3.9, 3.7→3.5, 3.5→3.2 and 3.3→3.0 at 0, 10, 17.5 and 25% of energy requirement supplied as HFCS. The zero group consumed aspartame. Participants were matched rather than randomized. Other publications share participants. We do not count them as separate validation cohorts. [HFCS dose study, Methods and Table 2](https://pmc.ncbi.nlm.nih.gov/articles/PMC9030734/)

The equal-arm least-squares line is $\Delta=69/365-(131/5475)x$, where x is dose in percent of energy requirement. The glucose and fructose fractions of HFCS-55 are fixed at 45% and 55%. Dividing ingredient dose by its HFCS fraction recovers the same x for either ingredient. Lean proves the fitted line minimizes squared error and that **all four explanations are identical on every HFCS dose**. Additional HFCS doses alone cannot identify the responsible ingredient.

The separate pilot assigned 20 women to orange juice or sucrose beverages supplying 25% of energy requirement as available carbohydrate for two weeks. Two participants missed the glucose tolerance test. The pilot juice contained 4.2 g sucrose, 2.4 g fructose, 2.2 g glucose and 1.2 g oligosaccharides per 10 g carbohydrate. Splitting sucrose equally gives 43% glucose, 45% fructose and 12% other. The comparator was sucrose. **There was no HFCS arm.** [Orange juice pilot, sections 2.3 and 3](https://pmc.ncbi.nlm.nih.gov/articles/PMC7996959/)

| Explanatory variable | Orange juice | Sucrose | Juice minus sucrose | Two-arm MAE |
|---|---:|---:|---:|---:|
| Reported Matsuda changes | −0.40 | −1.00 | +0.60 | — |
| Glucose | −0.38 | −0.48 | +0.09 | 0.27 |
| Fructose | −0.30 | −0.35 | +0.05 | 0.37 |
| Total carbohydrate | −0.41 | −0.41 | 0.00 | 0.30 |
| Glucose including all oligosaccharides | −0.54 | −0.48 | −0.07 | 0.33 |

Contrasts are computed before rounding. Both pilot arms had lower Matsuda scores. The between-group result was nonsignificant (p = 0.53). All models miss the magnitude of the observed contrast. Counting oligosaccharides as glucose reverses the predicted ordering. Two noisy group means, different participants and possible assay-window differences cannot select a clinical winner. The pilot is a separate reported study from the same research setting, not independent laboratory replication.

### What the wider evidence says

- A two-week comparison reported lower Matsuda sensitivity with fructose, HFCS and sucrose beverages versus aspartame. Other indices responded differently, including decreases in the Stumvoll index with glucose and HFCS. The study cannot isolate the effect of the sweetener from the extra calories by comparing with aspartame alone. [Five-beverage analysis, Figure 5 and Table 3](https://pmc.ncbi.nlm.nih.gov/articles/PMC10780640/)
- A 12-week randomized trial in adults with obesity reported a 33% reduction in HOMA-IR relative to control when 500 mL/day of orange juice was included in a calorie-restricted diet. That comparison concerns the entire dietary intervention. [Reduced-calorie trial](https://pubmed.ncbi.nlm.nih.gov/28526377/)
- A 2021 review pooled four HOMA-IR trials and found a small reduction with limited certainty. A 2022 review restricted to adults with overweight or obesity found no significant HOMA-IR benefit. The reviews can overlap. [2021 review](https://pubmed.ncbi.nlm.nih.gov/34060162/), [2022 review](https://pubmed.ncbi.nlm.nih.gov/36383179/)
- A juice-versus-cola study found differences in daylong glucose but no change in basal or oral-test insulin sensitivity. A cola result does not specify the effect of HFCS-55. [Orange juice and cola crossover](https://pubmed.ncbi.nlm.nih.gov/29571566/)

### Matched beverage scenarios

`ir drinks 50 replace 0` keeps daily carbohydrate fixed. `ir drinks 50 add 0` adds 50 g/day, or 200 kcal/day. Both treat all carbohydrate as glucose equivalents. The code proves that equal-carbohydrate beverages then have identical transitions. This is a model restriction, not a discovery about biology.

Change the final argument to `0.05` to test a hypothetical direct liver-lipid route for 5% of the fructose energy. Each step debits the same energy from carbohydrate input before crediting liver lipid. [Drinks.lean](../NutriForm/Insulin/Drinks.lean) models no independent orange-juice matrix effect, timing, vitamin, fiber, flavonoid or gastric-emptying pathway. The coefficient is not estimated by the Matsuda analysis. Differences in simulated liver lipid or insulin signal are not estimates of clinical insulin resistance.

## What would improve the test

Measure actual diet displacement and expenditure, use matched baseline and outcome summaries, and include independent VLDL turnover and insulin-clamp data. For the beverage question, an especially informative comparison would assign 100% orange juice, a sugar-profile-matched drink, HFCS and a low-energy control under matched total energy, with a common prespecified insulin-sensitivity endpoint. These current aggregate results cannot estimate individual treatment effects or support personal recommendations.
