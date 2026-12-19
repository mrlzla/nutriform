# Human glycemic index × fiber factorial

Two randomized four-breakfast crossovers identify a meal-level interaction between assigned glycemic index (GI) and fiber categories. Each cohort consumed all four combinations. Calibration uses every arm of Gaesser et al. (2019). The separate Silva et al. (2015) cohort is excluded from fitting. The comparison tests transfer of relative total glucose and insulin AUC contrasts across populations and meal protocols.

| Study and measure | Low GI, low fiber (00) | High GI, low fiber (10) | Low GI, high fiber (01) | High GI, high fiber (11) |
| --- | ---: | ---: | ---: | ---: |
| Gaesser GI | 43 | 70 | 44 | 71 |
| Gaesser fiber, g | 4.3 | 3.6 | 20.4 | 20.3 |
| Gaesser glucose AUC, mg/dL × h | 383 | 419 | 380 | 420 |
| Gaesser insulin AUC, μU/mL × h | 106 | 130 | 76 | 135 |
| Silva GI | 39.8 | 60.9 | 37.7 | 60.4 |
| Silva fiber, g | 2.0 | 2.5 | 6.2 | 6.0 |
| Silva glucose AUC, published scale | 8.94 | 9.62 | 8.95 | 9.24 |
| Silva insulin AUC, published scale | 61.54 | 65.72 | 54.16 | 57.24 |

Gaesser studied 11 healthy adults over four hours. The mixed breakfasts supplied about 600 kcal and 90 g of digestible carbohydrate. High fiber was mainly cereal fiber. Silva studied 14 adults with type 2 diabetes over three hours. The breakfasts supplied roughly 360 kcal at 57–58% of energy from carbohydrate. GI was estimated from the foods in the menus. The table uses the published arm summaries without converting their absolute AUC scales. [Gaesser et al., Tables 1, 3 and 5](https://doi.org/10.3390/nu11102387), [Silva et al., Table 1 and Figure 2](https://doi.org/10.3945/jn.114.195339)

## Identification and calibration

Coding high GI and high fiber as binary variables, the saturated model has a reference, two main effects at the other factor's low level, and the interaction. The fourth arm identifies the interaction through the contrast of contrasts `Y11 − Y10 − Y01 + Y00`. This yields +4 for Gaesser glucose and +35 for Gaesser insulin in the reported units. Silva gives −0.39 glucose and −1.10 insulin in its reported scales. These are arithmetic contrasts of the published arm means. Participant-level crossover covariance is needed to attach uncertainty to these contrast estimates using the same scale. Gaesser's log-AUC model found a GI effect for glucose and a statistically inconclusive GI × fiber term. [Gaesser et al., §§2.4 and 3.2](https://doi.org/10.3390/nu11102387)

Normalize each arm to a percentage change from its own cohort's low–low arm. The transfer target is the three non-reference contrasts, and the receiving cohort's control provides their reference only. The saturated fit predicts Gaesser's normalized cell contrasts unchanged for the corresponding Silva arms. The additive comparator fits the same Gaesser contrasts by equal-weight least squares with a zero reference and zero interaction. The zero-effect comparator predicts no relative change.

| AUC outcome | Silva observed (10 / 01 / 11), pp | Additive predicted, pp | Factorial predicted, pp | Interaction, Gaesser / Silva, pp | Silva MAE, zero / additive / factorial, pp |
| --- | --- | --- | --- | --- | --- |
| Glucose | +7.61 / +0.11 / +3.36 | +9.75 / −0.44 / +9.31 | +9.40 / −0.78 / +9.66 | +1.04 / −4.36 | 3.69 / 2.88 / 3.00 |
| Insulin | +6.79 / −11.99 / −6.99 | +33.65 / −17.30 / +16.35 | +22.64 / −28.30 / +27.36 | +33.02 / −1.79 | 8.59 / 18.50 / 22.17 |

The additive model has the lowest glucose MAE, and the zero-effect model has the lowest insulin MAE. This is one retrospective excluded-study comparison, with three correlated arm contrasts per endpoint and no participant-level errors. Percent normalization removes unit scale but retains the influence of fasting physiology and sampling duration on total AUC. The recipe ingredients, fiber-level separation, GI separation, and participant characteristics differ.

The randomized assignments identify effects of the specified recipe combinations. The factorial gives no estimate of interaction per gram of orange pomace, of orange flavanones with sugar, or of glucose × fructose at independently varied doses. Those effects would require matching the ingredients, levels, and endpoint to the beverage question. The orange-juice and sweetener validations address narrower observed contrasts in [Orange interaction](ORANGE_INTERACTION.md), [Fiber interaction](FIBER_INTERACTION.md), and [HFCS interaction](HFCS_INTERACTION.md).

The recorded trials and prediction code are in `NutriForm/Validation/Factorial.lean`. The accompanying proofs check identification in the saturated model and reproduce the sign reversal and external error order using exact rational arithmetic.
