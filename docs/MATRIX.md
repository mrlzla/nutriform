# Orange processing and carbohydrate delivery

The [composition guide](COMPOSITION.md) covers measured ingredient amounts, vitamin forms, retention factors, fiber and polyphenol sensitivity tests, and matched-sugar comparisons.

`Matrix.absorb profile availableCarbGrams` returns modeled absorbed grams in the
0–30, 30–60, 60–90, and 90–120 minute intervals. `remaining.stomach` and
`remaining.intestine` account for the remainder at 120 minutes. For
nonnegative input, the bin sum plus `residual` equals the input exactly.
Negative inputs are clamped to zero. The same ledger can carry separately
specified substrate shares downstream.

The gastric delivery curve is `F(t) = t² / (t² + h²)`, where `h` is the
half-emptying time in minutes. In each bin the model transfers the increase
in `F` times the starting mass from the stomach to the intestine, capped
at the mass present. It then absorbs a constant fraction of the available
intestinal mass, which includes carryover from earlier bins. Human MRI
measured half-times of 65, 41, and 38 minutes after whole apples, apple purée,
and apple juice in healthy adults. The model transfers these times to whole
orange, blended orange, and liquid profiles respectively. Purée and juice
half-times did not differ significantly in the apple study. Applying the point
estimates to orange preparations and using the stated curve shape are modeling
choices. [Krishnasamy et al. 2020, Figure 4A and Results](https://pubmed.ncbi.nlm.nih.gov/32805050/)

## Processing represented

| Profile | Recorded evidence |
| --- | --- |
| `wholeOrange` | 227 g edible navel orange, 5 g fiber in Guzman et al. |
| `blendedOrange` | Whole edible orange blended without straining, an unmeasured preparation. |
| `pulpOrangeJuice`, `pulpFreeOrangeJuice` | 240 mL with and without pulp in the Schutte et al. ultrasound study. |
| `strainedOrangeJuice` | Freshly squeezed, passed through tight mesh, 450 mL in Nascimento et al. |
| `pilotOrangeJuice` | Grocery-store Tropicana Homestyle with light pulp in Price et al. The trial does not report the pasteurization or concentrate history. |
| `industrialOrangeJuice` | Pasteurized fresh-commercial juice identified in Bai et al. |
| `reconstitutedOrangeJuice` | 296 mL PepsiCo foodservice SKU, formulated from filtered water and concentrate. The specification does not state the pasteurization history. |
| `highPressureOrangeJuice` | Direct-squeezed Navel/Valencia juice treated with high pressure in García-Conesa et al. The 300 mL serving contained 0.7 g fiber, 122.4 mg hesperidin, and 25.97 mg narirutin. |
| `pomaceOrangeJuice` | Orange juice with 5 g of enzyme-treated pomace fiber in Guzman et al. |
| `hfcsDrink`, `glucoseDrink`, `sucroseDrink` | Sugar-solution controls with shared assumed liquid transit. Sugar identity and first-pass metabolism are downstream of this ledger. |

The labels and quantities come from [Guzman et al. 2021, Methods and Table 1](https://doi.org/10.1093/jn/nxab017),
[Schutte et al. 2022, Methods](https://pmc.ncbi.nlm.nih.gov/articles/PMC9713721/),
[Nascimento et al. 2019, Methods and Table 1](https://doi.org/10.1111/anae.14671),
[Price et al. 2021, §2.3](https://doi.org/10.3390/nu13030760),
[Bai et al. 2013, extraction and pasteurization study](https://pubmed.ncbi.nlm.nih.gov/23408388/),
[PepsiCo Foodservice, 10 fl oz ingredient specification](https://resources.finalsite.net/images/v1694032109/humboldtunifiedcom/hwhz6xbljcs64ecxbnvm/ALaCarteMaster2324.pdf#page=84),
and [García-Conesa et al. 2026, Methods and Tables 1–2](https://pubs.rsc.org/en/content/articlehtml/2026/fo/d5fo04536c).

In the Schutte study, at 120 minutes more than 97% of adults who drank
pulp-free juice and 93.9% of adults who drank juice with pulp had an
ultrasound-estimated gastric volume below 1.5 mL/kg. These are proportions
of people below a volume threshold. Their units give no estimate of the
fraction of carbohydrate left in the stomach. The model therefore uses
one default juice curve with or without pulp, with an explicit gastric
half-time override in `absorbWith`. [Schutte et al. 2022, Results](https://pmc.ncbi.nlm.nih.gov/articles/PMC9713721/)

Metadata fields preserve unknowns as `none`, reported absence as
`some false`, and reported zero as `some 0`. Pasteurization, concentration,
reconstitution, and high-pressure processing have no independently fitted
kinetic coefficient. `absorbWith` accepts optional fiber and hesperidin
sensitivity coefficients in uptake-fraction units per gram or per 100 mg,
respectively. These terms apply to recorded serving quantities only and
are zero in the default settings. Varying them represents a hypothetical
linear perturbation to uptake, bounded to [0,1]. Kerimi et al. found
concentration-dependent transport in cell assays and a peak glucose contrast
of −0.5 mmol/L in a human diluted-juice plus hesperidin intervention against
a matched sugar/acid drink. The design leaves the contribution of the rest
of the juice matrix unresolved. A separate crossover reported 1774 versus 751
µmol total flavanones in fresh-orange and pasteurized-juice servings, with
no significant difference in 24-hour urinary hesperetin. Extraction,
flavanone dose, and flavanone excretion are distinct from carbohydrate
absorption. [Kerimi et al. 2019, Table 2 and Figure 10](https://doi.org/10.1017/S0007114519000084),
[Aschoff et al. 2016, fresh orange and pasteurized juice crossover](https://pmc.ncbi.nlm.nih.gov/articles/PMC7301357/)

## Calibration and checks

The model uses a matched-dose glucose (`Cmax`) contrast as a proxy for the change in
early uptake. The readout is the difference in modeled 0–30-minute absorbed
grams times a common slope in (mg/dL)/g. In Guzman Study 1 the meal size used
for this contrast is the reported 19.3 g of available carbohydrate, estimated
from sugar. The OJ, whole fruit and pomace peak means were 124, 114, and
115 mg/dL in 17 crossover participants. The whole–juice contrast gives a
slope of about 2.49 (mg/dL)/g from the apple-derived curves. The pomace–juice
contrast then gives a fitted uptake fraction of about 0.51 per bin. This
parameter is specific to juice with 5 g of enzyme-treated orange pomace fiber.
It summarizes a peak response and routes the delay through the intestinal
pool by assumption. In other default profiles, the intestine transfers all
newly delivered carbohydrate within the current bin. The measurements do
not independently identify either compartment's flow. [Guzman et al. 2021, Methods and Tables 1, 3](https://doi.org/10.1093/jn/nxab017)

The processing-blind dose model gives matched servings the same liquid curve,
so every fitted and held-out matched-dose contrast is zero. The table uses
mg/dL throughout. Lean computes the errors from the source means.

| Held-out endpoint | Observed contrasts | Matrix model contrasts | Matrix MAE | Processing-blind MAE |
| --- | ---: | ---: | ---: | ---: |
| Guzman Study 2, whole–OJ and 5 g pomace–OJ | −11.00, −8.00 | −10.00, −9.00 | 1.00 | 9.50 |
| Huang 2019, 5 g pomace–OJ | −12.61 | −11.28 | 1.33 | 12.61 |
| García-Conesa 2026, 100% OJ–0% OJ | −7.80 | 0.00 | 7.80 | 7.80 |

Guzman Study 2 used 45 different crossover participants at another study
site. Its plasma peaks were 136 mg/dL for juice, 125 for whole fruit and
128 for pomace. Huang's earlier crossover used 24.2 g available carbohydrate
and reported peaks of 6.5 versus 7.2 mmol/L. The model multiplies by
18.0156 mg/dL per mmol/L before comparison. Huang informed the Guzman trial
design, so its result is a corroboration with a different dose and cohort.
In the 2026 study the 100% and 0% juice drinks both supplied 25.0 g measured
sugars, with additional complex carbohydrate measured in the 100% juice.
Peak estimates were 113.8 and 121.6 mg/dL. The matrix model misses that
sugar-matched contrast. The pure glucose arm peaked at 134.6 mg/dL,
outside the fruit-matrix contrast because the sugar composition differed.
[Huang et al. 2019, Table 1 and Results](https://doi.org/10.1038/s41387-019-0091-z),
[Guzman et al. 2021, Tables 1 and 3](https://doi.org/10.1093/jn/nxab017),
[García-Conesa et al. 2026, Tables 1 and 4](https://pubs.rsc.org/en/content/articlehtml/2026/fo/d5fo04536c)

The readout is limited to peak contrasts in these cohorts. The calibration
does not estimate absolute glucose, glucose peak time, iAUC, insulin, or
an effect in a mixed meal or in type 2 diabetes. For example, Guzman Study 2
found a lower 2-hour glucose iAUC for whole fruit and no significant iAUC
difference between pomace and juice. In a separate crossover of 15 people
with well-controlled type 2 diabetes, a standard high-carbohydrate breakfast
with whole orange, orange juice, or a sugar-matched flavored drink produced
no significant differences in peak glucose or insulin.
[Guzman et al. 2021, Figures 2–3 and Table 3](https://doi.org/10.1093/jn/nxab017),
[Verboven et al. 2025, Results](https://pubmed.ncbi.nlm.nih.gov/40628708/)

## Testing a product

Use `lake exe nutriform ir process whole 25` or replace `whole` with `blended`, `oj`, `pulp`, `pulp-free`, `strained`, `pomace`, `pasteurized`, `reconstituted` or `hpp`. For the processing tests and the post hoc hesperidin comparison run `lake exe nutriform ir matrix`. The [transfer report](TRANSFER.md) distinguishes estimated effects and neutral defaults.

## Example at 25 g available carbohydrate

| Profile | 0–30 min | 30–60 min | 60–90 min | 90–120 min | Stomach residual | Intestinal residual |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Whole orange | 4.39 | 7.11 | 4.93 | 2.90 | 5.67 | 0.00 |
| Blended orange | 8.72 | 8.32 | 3.66 | 1.68 | 2.61 | 0.00 |
| Strained orange juice | 9.60 | 8.24 | 3.37 | 1.50 | 2.28 | 0.00 |
| Orange juice with 5 g enzyme-treated pomace fiber | 4.91 | 6.62 | 4.96 | 3.19 | 2.28 | 3.05 |
| HFCS, glucose, and sucrose controls | 9.60 | 8.24 | 3.37 | 1.50 | 2.28 | 0.00 |

Rounded values are modeled grams. `MatrixProofs` proves exact conservation,
nonnegative bins and residual compartments, and the four-bin contract
for arbitrary processing and sensitivity inputs. It also checks the
fitted contrasts and the held-out errors by kernel reduction.
