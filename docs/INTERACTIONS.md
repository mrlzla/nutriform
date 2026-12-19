# Do nutrient interactions improve predictions for orange juice and HFCS?

The [follow-up analysis](MECHANISMS.md) adds graded human dose responses, fiber kinetics, true factorial breakfasts and uncertainty estimates. It also checks the Hohenheim orange juice crossover as a second excluded Matsuda cohort.

**The evidence is mixed.** The glucose × fructose term improved an excluded two-week pilot but predicted only 0.098 of its 0.60-point difference between drinks. For first-hour glucose after HFCS, separate curved responses to each sugar reproduced the calibration data and transferred better on average than either interaction. The extra terms remain experimental. The default digestion and insulin simulations are unchanged.

Each row compares errors on the same held-out observations. Lower is better. The units differ across outcomes. There is no combined score.

| Intervention and outcome | Excluded observations | Additive error | With interaction | What changed |
|---|---|---:|---:|---|
| Glucose × fructose, two-week Matsuda index | Price, OJ and sucrose arm MAE | 0.4154 | 0.3122 | Both predictions improved. The sucrose change was still underestimated. |
| Same pilot, OJ minus sucrose | One contrast, absolute error | 0.5443 | 0.5020 | The observed contrast was imprecise, p = 0.53. |
| [Juice hesperidin × sugar](ORANGE_INTERACTION.md), peak glucose | García-Conesa, two contrasts, mg/dL | 1.46 | 2.52 | Improved at 50% juice, worsened at 100%. Juice fraction alone scored 1.26. |
| [Pomace fiber × carbohydrate](FIBER_INTERACTION.md), peak glucose | Guzman 2 and Huang, mg/dL | 2.31 | 1.16 | Only Huang tested a different dose. The direction did not carry over to Chen’s breakfast. |
| Same juice trials, glucose iAUC over two hours | Two contrasts, mg·min/dL | 274.27 | 262.21 | Both forecasts missed most of Huang’s reduction. |
| [Glucose × fructose, HFCS](HFCS_INTERACTION.md), first-hour glucose iAUC | Patterson, about 40 g, mmol·min/L | 26.67 | 14.45 | An assumed 45:55 split and a curve read from a figure. |
| Same HFCS test | Le, 68 g, mmol·min/L | 29.46 | 70.40 | A larger dose, assayed composition and a figure of adjusted means. |

HFCS uses the additive model fitted to all four training means and the bilinear product. Mean absolute errors across the two studies were **28.07 additive, 42.43 bilinear, 31.55 dose-linear interaction and 20.12 separate curves**. The simpler additive model anchored on water and pure sugars alone scored 26.21. These descriptive comparisons give each study equal weight. The separate-curves check was added after examining the initial results. The HFCS outcomes are approximations reconstructed from the figures. [Yau et al.](https://www.mdpi.com/2072-6643/9/2/135), [Patterson et al.](https://pmc.ncbi.nlm.nih.gov/articles/PMC6497393/), [Le et al.](https://pmc.ncbi.nlm.nih.gov/articles/PMC3306467/).

**Scope.** These are retrospective tests using published group summaries. The excluded cohorts contributed no outcomes to the corresponding numerical fits. The studies and some results were known during development. Multiple contrasts from a crossover share participants. Primary studies differ in dose, population, formulation, processing and sampling. A prediction improvement cannot isolate a biochemical mechanism. Acute glucose exposure and peak concentration measure different features of a response. Neither directly measures chronic insulin resistance. None of these comparisons randomizes orange juice against HFCS in the same trial.

## Two-week insulin sensitivity

The outcome is the change in Matsuda insulin sensitivity index from a glucose tolerance test. Higher values indicate greater estimated sensitivity. Fit to seven distinct arms of NCT01103921 with equal weight. The papers overlap in the aspartame and 25% HFCS arms, so those appear only once. The study used matched allocation. The targets are differences of rounded group means from Table 2 in each report, separate from their adjusted analyses. [HFCS dose study](https://pmc.ncbi.nlm.nih.gov/articles/PMC9030734/), [five-beverage study](https://pmc.ncbi.nlm.nih.gov/articles/PMC10780640/).

| Beverage | % of energy requirement | Baseline | Week 2 | Change |
|---|---:|---:|---:|---:|
| Aspartame | 0 | 3.6 | 3.9 | +0.3 |
| HFCS | 10 | 3.7 | 3.5 | −0.2 |
| HFCS | 17.5 | 3.5 | 3.2 | −0.3 |
| HFCS | 25 | 3.3 | 3.0 | −0.3 |
| Sucrose | 25 | 3.6 | 3.1 | −0.5 |
| Fructose | 25 | 3.3 | 3.1 | −0.2 |
| Glucose | 25 | 3.2 | 3.1 | −0.1 |

The separate [Price pilot, §§2.3 and 3, Fig. 5E](https://pmc.ncbi.nlm.nih.gov/articles/PMC7996959/) assigned 20 women to orange juice or sucrose beverages at 25% of energy requirement from available carbohydrate. One in each group missed the glucose tolerance test. The changes were −0.40 and −1.00. The between-group result was nonsignificant (p = 0.53). This was a separate study in the same research setting. The comparison beverage contained sucrose.

Define `G` and `F` as glucose and fructose exposure, each in units of 25% of energy requirement. Split sucrose evenly, and assume 45% glucose and 55% fructose for HFCS. The pilot juice contained 2.2 g glucose, 2.4 g fructose, 4.2 g sucrose and 1.2 g oligosaccharides per 10 g carbohydrate. That gives `(G,F) = (0.43,0.45)` if the remaining 12% is kept separate. The alternative counts it as glucose and uses `(0.55,0.45)`. These inputs describe assigned beverages. They do not model replacement of other foods or measure the absorbed dose.

Fit an intercept and both main effects in every row, re-estimating all coefficients by ordinary least squares. The pilot gap is OJ minus sucrose. SSE is training sum of squared errors. MAE averages absolute errors for the two excluded arms. The last columns use the alternative oligosaccharide convention.

| Added terms | Training SSE | OJ predicted | Sucrose predicted | Gap | MAE | Alt gap | Alt MAE |
|---|---:|---:|---:|---:|---:|---:|---:|
| None | 0.1522 | −0.2568 | −0.3125 | +0.0557 | 0.4154 | +0.0057 | 0.3904 |
| GF | 0.0865 | −0.3388 | −0.4368 | +0.0980 | 0.3122 | +0.0076 | 0.2962 |
| (G + F)² | 0.0831 | −0.3136 | −0.2718 | −0.0418 | 0.4073 | +0.0051 | 0.4307 |
| G² and F² | 0.0241 | −0.3483 | −0.3918 | +0.0435 | 0.3300 | +0.0069 | 0.3116 |

The restricted product coefficient is −1.0213 index units per unit of GF. A change obtained by subtracting two means rounded to 0.1 can be off by up to 0.1. The model refits the seven unit outcome vectors and sums the absolute weights times 0.1. This gives bounds of ±0.8602 on that coefficient and ±0.0487 on the primary predicted gap. Repeating the comparison at all 128 corners of that rounding box, with the pilot held fixed, the product fit wins on both metrics at every corner. These checks cover rounding alone. Individual responses, standard errors of change, adherence and model selection remain sources of uncertainty. The corners do not define a probability distribution.

## What the data identify

Every training dose lies on the HFCS line `11G = 9F` or the full-dose line `G + F = 1`. The quadratic

```text
Q = (11G − 9F)(G + F − 1) = 11G² + 2GF − 9F² − 11G + 9F
```

is therefore zero throughout training. Adding `tQ` to any fitted surface leaves all seven predictions unchanged and shifts the product coefficient by `2t`. For the primary juice convention, `Q = −0.0816` for OJ and zero for sucrose. Taking `t = 2` changes the fitted gap from +0.0980 to −0.0652. The [Lean proof](../NutriForm/Validation/InteractionProofs.lean) constructs such a shift for any requested gap. The alternative convention puts both beverages on the full-dose line and eliminates this particular ambiguity in the gap. It still leaves the product coefficient ambiguous.

The full six-column quadratic design has rank five. The five-column fit with separate squares succeeds. Adding a pure glucose arm at 12.5% of energy requirement would give rank six. This is a calculation about dose placement. No invented outcomes enter the fit. Further replication and multiple dose levels within the same randomized cohort would be needed to estimate variability and check the response shape.

## Which food constituents can we fit?

`ir validate interactions recipes` reads 41 quantities from the three nominally sugar-matched [García-Conesa trial recipes](https://doi.org/10.1039/D5FO04536C). The pure glucose comparator changes sugar composition and is excluded from this matrix comparison. Of 820 unordered pairs of reported quantities, 55 are quantified in all three recipes. The count includes totals and components. It describes measurement coverage, without proposing 820 biological hypotheses.

| Pair | Quantified recipes out of three | Limitation |
|---|---:|---|
| Fiber × hesperidin | 2 | Missing sugar-control measurements |
| Vitamin C × total polyphenols | 1 | Vitamin C below 40 mg in the 50% drink, missing control measurements |
| Potassium × hesperidin | 2 | Potassium below the limit in the control |
| Calcium × magnesium | 3 | Too few independent recipes |

An intercept, two main effects and their product require at least four linearly independent rows. The two shared-control contrasts leave an arbitrary product coefficient when both main-effect columns are independent. The proof constructs compensating main effects. The [recipe audit](../NutriForm/Validation/RecipeAudit.lean) never substitutes zero for a missing or censored assay. The separate [hesperidin benchmark](ORANGE_INTERACTION.md) explicitly assumes the formulated sugar control contains no hesperidin. These results do not set [food timing coefficients](COMPOSITION.md) for a vitamin, polyphenol or fiber.

A useful next experiment would vary hesperidin and sugar independently at the same juice fraction, fiber content, volume, acidity and processing. A second design could vary fiber and hesperidin independently at matched sugars. Include all four combinations, assay controls, replicate within participants, and reserve another formulation or cohort for transfer. To test HFCS against OJ directly, compare both in a common protocol with matched sugar amounts, glucose and fructose shares, energy replacement and endpoint timing. Report paired uncertainty and individual-level trajectories where possible.

## Reproduce

```sh
lake build
lake test
lake exe nutriform ir validate interactions
lake exe nutriform ir validate interactions matsuda
lake exe nutriform ir validate interactions orange
lake exe nutriform ir validate interactions fiber
lake exe nutriform ir validate interactions hfcs
lake exe nutriform ir validate interactions recipes
mkdir -p data/build
.lake/build/bin/nutriform ir validate interactions csv > data/build/interaction-predictions.csv
```

All predictions and fits use exact Lean rationals on the recorded inputs. The [CLI](../NutriForm/CLI/Interactions.lean) exports 62 held-out model predictions rounded to four decimals, including alternative encodings, dependent contrasts and meal sensitivity checks. The number of rows is not a sample size. Group by suite, endpoint and model. Keep the two Matsuda encodings separate. The [solver](../NutriForm/Validation/Interactions.lean) rejects rank-deficient or malformed inputs. Proofs check normal equations, key error comparisons and non-identification. They do not establish that the biological assumptions are true.
