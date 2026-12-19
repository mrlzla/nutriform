# Orange juice, hesperidin and sugar dose

A hesperidin-by-sugar term fits all three Kerimi cohort contrasts, with three coefficients for three observations. On the separate García-Conesa cohort, its mean absolute error was **2.52 mg/dL**, compared with **1.46 mg/dL** for additive main effects, **1.26 mg/dL** for juice fraction alone, and **5.05 mg/dL** for a zero contrast. This exploratory comparison uses aggregate peak-glucose outcomes. The interaction fit has zero residual degrees of freedom, and the two holdout contrasts share a cohort and comparator.

## Clinical comparisons and extraction

The outcome is juice minus its sugar-matched control in peak glucose concentration (Cmax, mg/dL). Negative values indicate a lower peak with the juice. Each Kerimi cohort contributes one contrast with equal weight. Each report uses a crossover comparison. The García-Conesa study is held out as a unit, with both of its contrasts evaluated after fitting. [Kerimi et al., 2019, Table 2, Fig. 10a and Results](https://doi.org/10.1017/S0007114519000084), [García-Conesa et al., 2026, Tables 1, 2 and 4](https://doi.org/10.1039/D5FO04536C).

| Cohort and window | Juice fraction | Shared sugar, g | Total hesperidin, mg | Cmax data, juice vs control | Contrast, mg/dL |
| --- | ---: | ---: | ---: | --- | ---: |
| Kerimi 1, 180 min, 10 participants | 1 | 22.408 | ≈122.12 | ≈6.90 vs 7.25 mmol/L, Fig. 10a | −6.31 |
| Kerimi 2, 180 min, 10 different participants | 1 | 22.408 | ≈61.06 | ≈7.10 vs 7.55 mmol/L, Fig. 10a | −8.11 |
| Kerimi 3, 180 min, 10 different participants | 0.5 | 11.220 | ≈61.06 | Reported contrast −0.5 mmol/L, Results and abstract | −9.01 |
| García-Conesa 50% juice, 120 min | 0.5 | 25 nominal | 67.01 | 119.3 vs 121.6 mg/dL, Table 4 | −2.30 |
| García-Conesa 100% juice, 120 min | 1 | 25 nominal | 122.40 | 113.8 vs 121.6 mg/dL, Table 4 | −7.80 |

Kerimi used 200 mL servings and tailored the controls to match glucose, fructose, sucrose and three acids. The full-strength and diluted controls contained 197/138/151 and 98/69/76 mmol/L of glucose/fructose/sucrose, respectively. Total sugar grams use the sum of those amounts multiplied by their own molar masses (180.156 g/mol for either monosaccharide and 342.2965 g/mol for sucrose). Total hesperidin uses the authors’ approximate 1/0.5/0.5 mmol/L concentrations and 610.6 g/mol. The 98/37/49 mg in Table 2 are the amounts added during fortification. The first two peak contrasts use approximate bar heights. The third uses the text-reported contrast. The conversion is 18.0156 mg/dL per mmol/L of glucose. The displayed decimal places make the arithmetic reproducible. The empirical inputs have coarser precision. [Kerimi, Table 2 footnotes, Methods, Results and Fig. 10a](https://doi.org/10.1017/S0007114519000084).

García-Conesa used 300 mL servings. The 100% juice was direct-squeezed and high-pressure processed. The 50% recipe restored the sugar mixture after reducing the juice fraction, and the 0% comparator consisted of the sugar blend. The benchmark uses the common 25 g target. Table 1 measured 24.6 g in the 50% arm and 25.0 g each in the 100% and 0% arms. The pure glucose arm uses a different sugar composition. Table 4 reports mixed-model estimated means, with 25 Cmax observations for the 50% arm and 49 each for the 100% and 0% arms, including repeat visits. [García-Conesa, Methods and Tables 1, 2 and 4](https://doi.org/10.1039/D5FO04536C).

## Models and identification

Let $M$ be the orange juice fraction, $H$ the hesperidin amount divided by 122.12 mg, and $D=S/22.4078063-1$ for the shared sugar dose $S$ in grams. In an arm-level model a cohort intercept and a sugar main effect can enter both arms. Subtraction cancels those terms when the assigned sugar dose is shared, leaving the two matrix main effects. The benchmark compares five models.

| Model | Predicted Cmax contrast |
| --- | --- |
| Zero | $0$ |
| Matrix | $\beta_M M$ |
| Marker | $\beta_H H$ |
| Additive | $\beta_M M+\beta_H H$ |
| Interaction | $\beta_M M+\beta_H H+\beta_{HD} HD$ |

All coefficients use equal-weight least squares on the three Kerimi contrasts. The additive Gram determinant is $5/16$ and its design rank is two. The additive slopes are approximately −7.57 and −1.08 mg/dL per normalized unit of $M$ and $H$. The interaction design has determinant about 0.125 and rank three. Its three slopes are −9.91, +3.60 and +23.45 mg/dL, respectively. The sign of $\beta_H$ in this fit is the marker slope at the full-strength Kerimi dose, conditional on the matrix proxy.

Only the diluted cohort has $D\ne 0$, and it has $M=H=0.5$. Consequently $MD=HD$ in training. The matrix-by-sugar product would yield the same fitted values with the same coefficient and could differ in transfer. A simultaneous four-coefficient fit would have rank three. The two products also have this dependency when uncentered sugar is used and the main effects are retained. The single fitted product represents the discrepancy between the diluted contrast and half the first contrast, scaled by the diluted product feature. That discrepancy can incorporate dilution of other juice constituents, cohort response differences, figure-reading error or changes in the drink-to-control comparison.

## Predictions and errors

The peak model assumes zero hesperidin in a formulated sugar control. That is a recipe assumption. The [assay audit](INTERACTIONS.md) preserves the unreported control value as missing.

All table values are in mg/dL. MAE averages absolute contrast errors with equal weight within each split.

| Contrast | Observed | Zero | Matrix | Marker | Additive | Interaction |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Kerimi 1 | −6.31 | 0.00 | −8.41 | −9.91 | −8.65 | −6.31 |
| Kerimi 2 | −8.11 | 0.00 | −8.41 | −4.95 | −8.11 | −8.11 |
| Kerimi 3 | −9.01 | 0.00 | −4.20 | −4.95 | −4.32 | −9.01 |
| **Training MAE** | | **7.81** | **2.40** | **3.60** | **2.34** | **0.00** |
| García-Conesa 50% | −2.30 | 0.00 | −4.20 | −5.44 | −4.38 | −1.49 |
| García-Conesa 100% | −7.80 | 0.00 | −8.41 | −9.93 | −8.65 | −3.58 |
| **Holdout MAE** | | **5.05** | **1.26** | **2.63** | **1.46** | **2.52** |

The ranking is sensitive to reading Fig. 10a. Shift each of the first two estimated contrasts independently by −0.10, 0 or +0.10 mmol/L and refit both models. The interaction wins three of the nine scenarios, all with the first contrast shifted to −0.45 mmol/L. In the other six, the additive fit wins. This grid illustrates sensitivity to the two inputs. It provides no sampling probabilities.

The interaction reduces error at 50% juice and increases it at 100% compared with the additive fit. The holdout tests extrapolation in dose, since 25 g exceeds the highest Kerimi dose of 22.41 g. Transfer also assumes that a juice fraction is comparable across the two products and that total hesperidin per serving is a useful proxy across volumes, formulations and fortification methods. Kerimi used capillary finger-stick glucose over 180 minutes and acknowledged partially fixed intervention orders. García-Conesa used venous sampling over 120 minutes in healthy young men. Its recipes also differ in pH, fiber and other constituents. The rounded arm means and figure readings cannot support inference about the sampling error of the MAE difference. The trials were selected retrospectively, and the repo already reports some of these contrasts. [Kerimi, Study methodology and Discussion](https://doi.org/10.1017/S0007114519000084), [García-Conesa, Methods, Table 1 and Limitations](https://doi.org/10.1039/D5FO04536C).

The pomace studies provide independent evidence about effects of adding pomace at fixed dose within a study. Guzman used a single 19.3 g dose in the relevant arms of both cohorts. Huang matched at 24.2 g available carbohydrate and used a different study and formulation. At one dose per study, a pooled change in the pomace contrast would confound dose with study and formulation. The mass ledger uses those contrasts for pomace calibration and checks. [Mass ledger](MATRIX.md), [Guzman et al., 2021, Tables 1 and 3](https://pubmed.ncbi.nlm.nih.gov/33704466/), [Huang et al., 2019, Table 1 and Results](https://pmc.ncbi.nlm.nih.gov/articles/PMC6713753/).

## Reproduce in Lean 4.35.0

From the repository parent, source `./lean-env.zsh`, enter `nutriform` and run `lake build NutriForm.Validation.OrangeInteractionProofs`. To evaluate the summary, put the following in a Lean file and run it with `lake env lean`.

```lean
import NutriForm.Validation.OrangeInteraction

#eval IO.println NutriForm.Validation.OrangeInteraction.summary
```

All fits and errors use exact rational arithmetic on the recorded inputs. The proof module checks the partition by cohort, the additive normal equations, rank determinants, the product alias, interaction interpolation and holdout MAE ordering.
