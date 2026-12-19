# Fiber, gastric emptying, and carbohydrate delivery

The simulation tracks available carbohydrate in grams through stomach and intestinal pools at 30-minute resolution. Gastric delivery over a bin is the change in the cumulative fraction `F(t) = t²/(t² + H²)`, where `H` is the gastric half-time in minutes. The intestinal pool takes up a specified fraction of the available mass each bin. The model assumes gastric volume emptying is a proxy for carbohydrate delivery, and the fraction taken up represents apparent uptake. The four bin masses and the two residual pools sum to the starting dose. The longer simulation uses the absorbed fraction at 120 minutes and moves all residual substrate into the next block via its existing gut pools.

## Calibration

- **Food structure.** The baseline half-times are 65, 41, and 38 minutes for whole fruit, purée/blended fruit, and juice. These are MRI estimates in an isocaloric apple crossover, transferred to orange preparations. The published means have SEMs of 3.3, 2.8, and 2.9 minutes respectively. The 38-minute liquid value is also used for sugar solutions. [Krishnasamy et al., 2020](https://pubmed.ncbi.nlm.nih.gov/32805050/)
- **Gastric viscosity response.** Wolever measured post-enzyme cereal viscosity by rotational viscometry. In the matched 4 g oat β-glucan breakfast arms, viscosity was 135 cP after molecular-weight reduction and 5,060 cP for intact β-glucan. Breath-test gastric half-times were 107 (95% CI 97–118) and 285 (184–442) minutes. The model clips viscosity to this assay range and interpolates **squared** half-time between these anchors. The squared interpolation is a modeling choice. In the separate locust-bean-gum MRI work, gastric secretions diluted the meal and the viscosity effect depended on nutrient context. A common numerical response across fiber types, meals, assays, and gastric methods remains unverified. [Wolever et al., Tables 1 and 4](https://doi.org/10.1093/ajcn/nqz285), [Marciani et al., 2000](https://pubmed.ncbi.nlm.nih.gov/10613778/), [Marciani et al., 2001](https://pubmed.ncbi.nlm.nih.gov/11352816/)
- **Orange pomace readout.** Guzman Study 1 compares whole orange, juice, and juice with 5 g of enzyme-treated pomace at approximately 19.3 g of available carbohydrate. The existing model fits the conversion from first-bin delivered grams to glucose Cmax contrast using the whole-fruit contrast of −10 mg/dL. The pomace contrast of −9 mg/dL then specifies the first-bin deficit. For the 2-hour glucose iAUC readout, each allocation has its own coefficient fitted from its 120-minute delivered-gram contrast and the observed −95 mg·min/dL. Plasma or serum glucose depends on clearance and endogenous glucose production as well as delivery. These two linear readouts are empirical proxies. [Guzman et al., Tables 1 and 3](https://doi.org/10.1093/jn/nxab017)
- **Assignment of the pomace effect.** The calibration defines a family of models. For a first-bin deficit `D` and a baseline delivery fraction `F₀`, gastric transit delivers `F₀ − rD` by 30 minutes and intestinal uptake is `(F₀ − D)/(F₀ − rD)`, with `r` ranging from zero to one. The default `r = 0.5` is a scenario. The dose rule scales the first-bin deficit with added enzyme-treated pomace grams, capped at 75% of early gastric delivery as a numerical modeling choice. Ordinary pulp and total fiber grams carry no calibrated viscosity coefficient. The index inferred for pomace is dimensionless and depends on `r`. Huang describes enzyme treatment to reduce pomace viscosity but gives no quantitative link between viscosity and gastric or intestinal kinetics. Human guar gum experiments also found a larger post-gastric contribution for starch than for readily absorbed glucose in one meal protocol. [Huang et al., 2019](https://pmc.ncbi.nlm.nih.gov/articles/PMC6713753/), [Leclère et al., 1994](https://pubmed.ncbi.nlm.nih.gov/7818627/)

## Excluded observations

The benchmark scores are absolute errors on reported group contrasts or half-times. The two oat arms were left out of the fit and share a crossover cohort with the calibration arms. Guzman Study 2 is a separate cohort in the same paper. Huang is a separate study that informed the Guzman trial design. The comparisons use point estimates and the reported data do not establish precision for differences between model errors.

| Gastric half-time, min | Observed | Viscosity model | Fixed 107 min |
|---|---:|---:|---:|
| Wolever cream of rice, 36 cP | 105 | 107 | 107 |
| Wolever 2 g oat β-glucan, 1,080 cP | 130 | 157.59 | 107 |
| MAE | | 14.80 | 12.50 |

| Orange pomace arm minus plain juice | Observed | All three kinetic allocations | Additive fiber |
|---|---:|---:|---:|
| Guzman Study 2 Cmax, mg/dL | −8.00 | −9.00 | −9.00 |
| Huang Cmax, mg/dL | −12.61 | −11.28 | −9.00 |
| Cmax MAE | | 1.16 | 2.31 |
| Guzman Study 2 iAUC, mg·min/dL | −82.00 | −95.00 | −95.00 |
| Huang iAUC, mg·min/dL | −630.55 | −119.12 | −95.00 |
| iAUC MAE | | 262.21 | 274.27 |

Zero-effect MAE was 10.31 mg/dL for Cmax and 356.27 mg·min/dL for iAUC. Once each endpoint is anchored, these matched-formulation juice predictions scale with the carbohydrate dose and are identical across the three allocations. For a 25 g carbohydrate dose in the calibrated pomace formulation, the intestine-only, midpoint and stomach-only variants leave 2.28, 3.31, and 5.09 g in the stomach and 3.05, 1.45, and 0 g in the intestine. Timing data on compartment location or tracer-derived appearance would be needed to distinguish them. The Huang iAUC is underpredicted by about 511 mg·min/dL. [Guzman et al., 2021](https://doi.org/10.1093/jn/nxab017), [Huang et al., 2019](https://pmc.ncbi.nlm.nih.gov/articles/PMC6713753/)

In a separate HPP orange juice versus sugar-matched control comparison, the model predicts 0 mg/dL peak contrast and the observed contrast is −7.8 mg/dL. HPP juice contains compounds and matrix features outside the treated-pomace fit. The pulp ultrasound study reported that at 120 minutes more than 97% of the pulp-free arm and 93.9% of the pulp arm were below 1.5 mL/kg stomach volume. That observation describes a group threshold at a particular time. It cannot be scored against model grams or a gastric half-time. [García-Conesa et al., 2026](https://pubmed.ncbi.nlm.nih.gov/41685398/), [Schutte et al., 2022](https://pubmed.ncbi.nlm.nih.gov/36465215/)

## Lean entry points

`Insulin.FiberKinetics.absorb` returns the four absorbed masses and the two residual pools for a `Settings`, a `Matrix.Processing`, and an available carbohydrate dose. Use `settingsFor` to inspect the effective gastric half-time squared and intestinal fraction per bin. `viscosityOverride` directly changes the gastric scenario on the normalized oat scale. `Insulin.FiberKinetics.food` adapts a product to the existing simulator. `Validation.FiberKinetics.summary` calculates the benchmarks. Lean proofs cover ledger conservation and nonnegativity, four-bin output, valid simulator timing fractions, recovery of the calibration anchors, and distinct compartment profiles under identical fitted peak contrasts.
