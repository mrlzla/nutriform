# Fructose × glucose and acute glycemia

Two glucose–fructose interaction models fit to a small human feeding study reduced absolute prediction error in an independent 40 g HFCS challenge and increased it in an independent 68 g challenge. The benchmark measures first-hour glucose exposure, with results in mmol·min/L.

## Fit to the water, pure sugar and free-mixture arms

Yau et al. (2017) tested 595 mL drinks in random order in seven healthy men after an overnight fast. The glucose monohydrate amounts of 39.6 g and 19.8 g correspond to 36 g and 18 g of glucose on an anhydrous basis. The negative water result and Figure 1a support interpreting their glucose iAUC as a signed baseline-subtracted area on the minute scale, with a window of one hour. [Yau et al., methods, Section 3.2 and Figure 1a](https://www.mdpi.com/2072-6643/9/2/135)

| Arm | Glucose (g) | Fructose (g) | Reported iAUC mean ± SD |
|---|---:|---:|---:|
| Water | 0 | 0 | −7.48 ± 12.17 |
| Glucose | 36 | 0 | 96.73 ± 55.64 |
| Fructose | 0 | 36 | 7.81 ± 9.78 |
| Free mixture | 18 | 18 | 66.61 ± 38.33 |

With glucose dose `g` and fructose dose `f` in grams, the additive prediction is `b + a·g + d·f`. Water sets `b`, and the two pure arms set the slopes. The bilinear model retains these coefficients and adds `c·g·f`. In the 18 g + 18 g arm, the additive prediction is 52.27. The reported mean is 14.34 higher, giving `c = 14.34 / 324`. The study also reported 73.36 ± 24.39 for 36 g sucrose. Only the free mixture estimates `c`, matching the free-sugar form of the HFCS challenges. [Yau et al., Section 3.2](https://www.mdpi.com/2072-6643/9/2/135)

The four-arm additive comparator gives each arm mean equal weight in a least-squares fit. Including the free mixture moves each fitted pure-arm mean up by 4.78 and sets the fitted mixture mean to 57.05. The fitted water response stays at the observed mean by the geometry of the design. This comparator uses the same outcome data as the interaction models.

The dose-linear interaction adds `36·c·g·f / (g + f)` at positive total dose. It reproduces the same four fitted arm means as the bilinear model. For a fixed glucose-to-fructose ratio, doubling the dose doubles this interaction increment and quadruples the bilinear increment.

A second explanation assigns the same curvature to the two separate responses. Add `c·[g(36−g) + f(36−f)] / 2` to the pure-arm prediction. This contains no cross-product. Its difference from the bilinear model is exactly `c·(g+f)·(36−g−f) / 2`. Thus the two models agree for every mixture at 36 g and for water. The equal-curvature restriction is a sensitivity assumption added after the initial transfer comparison. Extrapolating the quadratic far outside the study doses could give implausible responses.

## Independent HFCS challenges

Patterson et al. (2018) studied ten lean adolescent controls, six female and four male, at Harbor-UCLA. They drank a 12 oz soda containing about 40 g of HFCS after an overnight fast. The article gives no assayed glucose and fructose masses for the drink. The main calculation uses 18 g glucose and 22 g fructose, an assumed 45:55 split. The digitized 0, 15, 30, 45, and 60 min means are 4.54, 6.87, 6.30, 5.94, and 5.02 mmol/L. Read the centers of the filled circles in panel B on the upper segment of the y-axis, using the 6, 8, and 10 mmol/L marks for calibration. Section 3.4 separately reports approximately 4.5 mmol/L at baseline and 6.8 mmol/L at peak. [Patterson et al., methods and Figure 1B](https://pmc.ncbi.nlm.nih.gov/articles/PMC6497393/), [Publisher’s Figure 1 image](https://ars.els-cdn.com/content/image/1-s2.0-S2352385918300355-gr1_lrg.jpg)

Le et al. (2012) ran a randomized crossover in healthy adults in Florida. Forty participants completed both beverage arms. The HFCS arm supplied 24 oz of Dr Pepper with 28.8 g glucose and 39.2 g fructose, based on the averages of pre- and post-study assays of the beverage. The digitized 0, 15, 30, and 60 min values are 80.0, 107.5, 113.2, and 89.3 mg/dL. Read the centers of the blue circles in panel D. These points are back-transformed least-squares means from log-scale analysis. Divide by 18.0156 to express glucose in mmol/L. [Le et al., methods, Figure 2D and Table 1](https://pmc.ncbi.nlm.nih.gov/articles/PMC3306467/), [Publisher’s Figure 2 image](https://ars.els-cdn.com/content/image/1-s2.0-S0026049511003155-gr2_lrg.jpg)

Subtract each curve's own time-zero value and apply the signed trapezoid rule over its first-hour sampling times. The figure-derived iAUC estimates are approximately 85.95 for Patterson and 72.10 for Le. The reported 120-minute total AUC in Patterson and the reported 360-minute total AUC in Le use different endpoints. Both HFCS curves are evaluated with the coefficients from Yau. The two decimal places in the table reproduce the arithmetic on digitized points.

| Model | Patterson prediction | Patterson absolute error | Le prediction | Le absolute error |
|---|---:|---:|---:|---:|
| Additive, anchored to water and pure arms | 53.97 | 31.98 | 92.54 | 20.43 |
| Additive, four-arm least squares | 59.28 | 26.67 | 101.57 | 29.46 |
| Bilinear interaction | 71.50 | 14.45 | 142.50 | 70.40 |
| Dose-linear interaction | 69.74 | 16.21 | 118.99 | 46.89 |
| Separate curved responses | 67.95 | 18.00 | 94.35 | 22.25 |

Across the two studies the mean absolute errors are 28.07 for four-arm additive, 42.43 for bilinear, 31.55 for dose-linear and 20.12 for separate curves. The latter improves both estimates relative to the four-arm additive model. Its Le error exceeds that of the pure-arm anchor. This comparison cannot separate dose, population and assay differences.

Both interactions have lower absolute errors than both additive fits for Patterson at fructose shares of 42%, 55%, and 60%. Their errors increase over this set of shares, from 1.89 to 19.93 for the bilinear interaction and 3.61 to 21.63 for the dose-linear interaction. In Le, the fructose dose exceeds the highest pure-fructose dose in the training data, and the product of the two sugar doses is about 3.48 times the training mixture's. This magnifies any error in transferring the bilinear coefficient.

## Interpretation

The four crossover arm means determine a coefficient under each imposed functional form. A separable model with a curved glucose dose response can also reproduce them exactly because Yau omits 18 g pure-sugar arms. The paired uncertainty of the mixed-arm residual is unavailable from the aggregate standard deviations. Beverage formulation, age, sex composition, assay, sampling grid and curve estimators differ between studies. These comparisons support an exploratory test of transfer for acute glycemia. A causal nutrient interaction, an effect on insulin sensitivity, and any long-term health effect remain unresolved.

`NutriForm.Validation.HFCSInteraction` computes the fit and the comparisons with exact rationals. `NutriForm.Validation.HFCSInteractionProofs` checks both interaction training replays, least-squares optimality for the four-arm additive fit, the separable alternative, the reconstructed areas, and the directions of the holdout error comparisons.
