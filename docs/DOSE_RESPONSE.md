# Nonlinear sugar dose response

The simulator estimates intestinal fructose absorption and tracks the energy unavailable to the modeled body. A separate readout estimates signed 0–60 minute incremental blood-glucose area (iAUC) for aqueous glucose and fructose challenges.

## Human calibration

| Fructose grams | Added glucose grams | Mean absorbed fructose grams |
| ---: | ---: | ---: |
| 15 | 0 | 13.50 |
| 25 | 0 | 20.00 |
| 37.5 | 0 | 27.45 |
| 50 | 0 | 34.20 |
| 50 | 12.5 | 38.60 |
| 50 | 25 | 43.50 |
| 50 | 50 | 50.00 |

The estimates are means of the ten participant rows in Table 2 of Rumessen and Gudmand-Høyer. The study selected participants who produced hydrogen after lactulose. Absorption estimates use their breath hydrogen calibrations and assign full absorption when the breath hydrogen response is below the study threshold. The 20 g arm had five measured participants and was omitted from the interpolated cohort mean. [Rumessen and Gudmand-Høyer, Table 2](https://gut.bmj.com/content/gutjnl/27/10/1161.full.pdf#page=2)

The simulator interpolates the pure fructose dose observations starting at zero and holds the last mean above 50 g. Added glucose recovers a fraction of the pure-fructose shortfall. In the 50 g arms, the recovered fractions were 0, 44/158, 93/158 and 1 at glucose-to-fructose ratios of 0, 1/4, 1/2 and 1. The model interpolates at intermediate ratios and applies the same fractions at other fructose doses. This dose-transfer assumption is particularly uncertain for large mixed doses.

| Glucose dose (g) | Lean mean signed iAUC (mmol·min/L) | Obese mean signed iAUC (mmol·min/L) |
| ---: | ---: | ---: |
| 0 | −3.1875 | −1.25 |
| 10 | 40.50 | 33.125 |
| 25 | 82.3125 | 93.1875 |
| 75 | 93.3125 | 150.375 |

For Meyer-Gerspach et al., average the 12 reported concentrations per cohort and arm at 0, 15, 30, 45 and 60 min, subtract each curve's 0-minute mean, then integrate the signed increments using the trapezoidal rule. The glucose response interpolates the lean iAUC after subtracting the lean water iAUC. It holds the response at the last measured level beyond 75 g. The trial administered glucose intragastrically in 300 mL water. [Meyer-Gerspach et al.](https://doi.org/10.1371/journal.pone.0150803), [Raw data](https://doi.org/10.6084/m9.figshare.2743669)

Yau sets the readout intercept at its water mean. Its pure-arm increments rescale the glucose curve and the absorbed fructose dose so they reproduce each 36 g pure-arm mean. With the dose curves, the sum predicts 81.10 mmol·min/L for the 18 g + 18 g mixture. The observed 66.61 sets a negative residual, which is propagated by the product of the rescaled glucose response and absorbed fructose. The coefficient is specific to these curve shapes and this reference cohort. [Yau et al., Section 3.2](https://www.mdpi.com/2072-6643/9/2/135)

## Held-out evaluation

Patterson's lean adolescent soda challenge uses 18 g glucose and 22 g fructose from the approximate 40 g HFCS dose. Le's healthy adult soda challenge uses 28.8 g and 39.2 g from beverage assays. Both observed areas use group means digitized from published figures. Dose, age, beverage, and measurement protocol differ across studies. [Patterson et al., Figure 1B](https://pmc.ncbi.nlm.nih.gov/articles/PMC6497393/), [Le et al., Figure 2D and Table 1](https://pmc.ncbi.nlm.nih.gov/articles/PMC3306467/)

| Model | Patterson prediction | Le prediction | Mean absolute error |
| --- | ---: | ---: | ---: |
| Observed | 85.95 | 72.10 | |
| Pure-arm additive | 53.97 | 92.54 | 26.21 |
| Four-arm additive least squares | 59.28 | 101.57 | 28.07 |
| Bilinear interaction | 71.50 | 142.50 | 42.43 |
| Dose-linear interaction | 69.74 | 118.99 | 31.55 |
| Separate curved responses | 67.95 | 94.35 | 20.12 |
| Calibrated dose curves alone | 83.06 | 116.06 | 23.42 |
| Calibrated glucose, complete fructose absorption, mixed residual | 65.69 | 77.97 | 13.06 |
| Calibrated dose curves with mixed residual | 65.83 | 77.27 | 12.64 |

With the residual refit from Yau at each blend weight, switching from a linear glucose response to a half-calibrated and then fully calibrated curve changes Patterson predictions from 70.77 to 68.30 to 65.83 and Le predictions from 135.15 to 102.40 to 77.27. Varying Patterson's assumed fructose share through 50%, 55%, and 60% gives 71.40, 65.83, and 60.46 with the fully calibrated model. The mixed residual improves Le transfer but increases Patterson's error. Complete fructose absorption gives a similar mean error, so these two holdouts have little leverage on the fructose uptake equation.

On the excluded obese glucose arms of Meyer-Gerspach, the lean curve's mean absolute error is 25.10 mmol·min/L. A line through the lean water and 75 g means gives 48.24. At 75 g the lean curve still underpredicts the obese mean by 57.06 mmol·min/L. This is a within-study transfer between cohorts.

## Simulator

The [daily simulator](MECHANISMS.md) exposes the combined model as `ir kinetics`. A separate [jackknife analysis](../NutriForm/Validation/Jackknife.lean) removes one participant at a time from the glucose curve fit.

`Insulin.DoseResponse.step` subtracts unavailable fructose from the new serving, then runs the existing matrix and isotope step with the remaining mass and composition. Other available carbohydrate is treated as glucose equivalent. Cumulative `unabsorbed` is tracked in kcal as an external energy sink. The model does not resolve colonic fermentation or energy salvage. With tracer routing disabled, absorption is bypassed. `simulate` takes grams per dose and the number of six-hour blocks, adding one serving to each maintenance block.

Lean verifies the absorption bounds, the source anchors and conservation of modeled body energy plus unavailable energy for every successful step. The acute blood-glucose readout is separate from energy fluxes and has no validation for chronic liver fat or clinical use.

## Reproduce the glucose input

The bundled [numeric glucose panel](../NutriForm/Validation/GlucoseSamples.lean) contains four first-hour challenges for 12 participants in each cohort. Source: Anne Christin Meyer-Gerspach (2016), [Figshare 2743669 v2](https://doi.org/10.6084/m9.figshare.2743669.v2), file 4421557. The preprocessing script validates the participant order and scales concentrations by ten. Lean integrates the curves, checks the eight means against the calibration and test records, and refits the glucose shape for every paired participant omission.

On macOS, regenerate the panel from the project root using PDFKit and Python. No network access is needed for routine tests.

```sh
tmp=$(mktemp -d)
curl -fLsS https://ndownloader.figshare.com/files/4421557 -o "$tmp/doses.pdf"
swift -e 'import Foundation; import PDFKit
let pdf = PDFDocument(url: URL(fileURLWithPath: CommandLine.arguments[1]))!
for i in 0..<pdf.pageCount {print(pdf.page(at:i)?.string ?? "")}' "$tmp/doses.pdf" > "$tmp/doses.txt"
python3 scripts/prepare_glucose_doses.py "$tmp/doses.txt" > "$tmp/GlucoseSamples.lean"
cmp "$tmp/GlucoseSamples.lean" NutriForm/Validation/GlucoseSamples.lean
```
