# Food composition, vitamins and processing

See [personal meal comparisons](MEAL_OPTIONS.md) for recipe inputs, timing, physical activity, sleep, processing and the paired ranking test.

The [participant-level validation report](FEEDING_PANEL.md) tests personal measurements and prediction intervals across separate feeding and exercise trials.

The [empirical interaction analysis](INTERACTIONS.md) checks measured recipe coverage and compares fiber, hesperidin and sugar models on excluded studies. Use `ir validate interactions recipes` for the measurement audit. The timing coefficients accepted by `food isolate` remain hypothetical.

NutriForm has **15,249 source-specific food and study records**. The four national collections contribute 1,102,761 populated entries, including reported zeros, estimated amounts and traces. Food names that look alike can describe different analytical samples, edible portions, recipes, fortification or processing histories. The catalog keeps their identities separate.

All serving arithmetic, processing rules, intestinal timing and simulation run in Lean. The offline viewer uses the values exported by Lean. The [data and source guide](../data/foods/README.md) lists the evidence, definitions and reproduction commands.

## Try it

```sh
lake build
bin=.lake/build/bin/nutriform
$bin food audit
$bin food find 'orange juice'
$bin food show uk14-327 140 vitamins
$bin food compare uk14-369 100 uk14-330 100 vitamins
$bin food compare jp07040 100 jp07042 100 fiber
$bin food match us169097 us169098 25
$bin food meal vitamins us169097 100 uk14-327 100
$bin food show lab100 300 all
python3 scripts/food_explorer.py
```

Open `data/build/food-explorer.html` in a modern browser. It works offline, including search by name or record ID. The viewer offers the source portion and a matched 25 g total-sugars portion when both records support it. The CLI accepts arbitrary positive sizes. The `lab` records use mL. Other records use grams. Oat fractions use dry weight and citrus tissue records describe isolated fractions.

| Question | Command after `food` |
|---|---|
| Which foods are available? | `find 'spinach' us`, `find 'orange' uk`, `find 'オレンジ' jp`, `find 'orange' au` |
| Which components were reported? | `show us169917 100 all` |
| How does fortification change the profile? | `compare us169100 100 us169101 100 vitamins` |
| Equal sugar, different food? | `match us169097 us169098 25 polyphenol` |
| What is the combined intake? | `meal mineral us169917 150 auF004739 100` |
| What happens during cooking? | `rules citrus` then `process us169097 100 cook=270@85` |
| Which ingredients could explain a peak contrast? | `challenge` |
| How do different assumptions affect timing? | `isolate lab100 300 fiber=0.05 hesperidin=0.001 c=0.0001 'fiber*hesperidin=0.0001'` |

Select `base`, `fiber`, `polyphenol`, `acid`, `mineral`, `fat`, `amino`, `vitamin`, `vitamins` or `all`. The plural `vitamins` shows a consistent panel with missing entries. The singular `vitamin` lists reported forms, including additional precursors and fractions. Keys beside each label can be used in hypotheses.

## What is in the equations?

| Layer | What changes numerically | Limits |
|---|---|---|
| Composition | Serving size scales every reported amount. Meal sums preserve units and identify partial subtotals. | Comparisons use the same component key and native unit. Similar names alone cannot justify summation. |
| Processing | Water changes batch mass and concentration. Selective fiber removal changes the fiber amount. Cooking scales retained nutrient quantities by published factors. | Cooking requires a user-supplied final mass. Components without retention data become unknown. |
| Bioavailability and metabolism | Vitamin A activity, food folate equivalents, an ascorbate dose model, a hesperetin peak proxy, apparent fiber disappearance and inulin fermentation are separate outputs. | Distinct assays, time horizons and units. These calculations are not automatically converted to insulin sensitivity. |
| Digestion and insulin scenarios | Measured glucose, fructose and sucrose set dose and fructose share. Physical form sets timing. Explicit single-component and pairwise terms change uptake. The `course` command carries that exposure through the existing repeated-feeding model. | A coefficient is a hypothesis supplied by the caller. No default multivitamin, mineral or general polyphenol effect on insulin resistance has been estimated. |

The old `ir process`, `ir course` and `ir validate sugars` commands retain their calibrated product definitions, including the specific enzyme-treated pomace intervention. The new `food` commands use the selected analytical record. This separation preserves the published validation comparisons.

### Vitamins and chemical forms

The panel represents A, C, D, E, K and all eight B vitamins. Examples include thiamin (B1), niacin (B3), pantothenate (B5), biotin (B7), folate (B9) and B12. The tables also include choline, carotenoids, tocopherols, tocotrienols, vitamin D metabolites and selected K forms. Coverage is incomplete. For example, the US table lacks biotin. UK, Japanese and Australian sources include biotin entries. The model never copies a missing value from another product.

Retinol equivalents (RE), retinol activity equivalents (RAE), international units and individual carotenoids have separate keys. Folate and dietary folate equivalents (DFE) are distinct. Do not sum alternative representations, total vitamin E and its constituents, total fiber and its fractions, or a polyphenol total and compounds already included in it.

`food bio us169097 100` computes RAE from food retinol plus beta-carotene/12 and alpha-carotene and beta-cryptoxanthin/24 where all required values are present. It computes DFE as natural folate plus folic acid divided by 0.6 when taken with food. These are intake equivalents. They do not measure concentrations in tissue. [NIH vitamin A definitions](https://ods.od.nih.gov/factsheets/VitaminA-HealthProfessional/), [NIH folate definitions](https://ods.od.nih.gov/factsheets/folate-healthprofessional/)

The illustrative vitamin C model uses a saturating fraction $36500/(36500+27d)$ for d mg. It fits the reported mean oral availability of 73% at 500 mg. At 1,250 mg it gives 51.96% versus 49% reported. At 200 mg it gives 87.11% versus the study's noisy 112% mean AUC ratio. A bounded model cannot reproduce that latter estimate. These are same-study checks of small samples. Applying the curve to ordinary foods is extrapolation. [Levine et al., Table 2](https://pubmed.ncbi.nlm.nih.gov/8623000/)

`food storage 100 7` models 100 mg of **reduced ascorbic acid** declining by 2% of the remaining amount per day for seven days in opened juice. It accepts zero through 35 days. The result is neither a shelf-life recommendation nor a calculation of total active vitamin C. One study measured a decline in the reduced form, while another reported stability of the sum of reduced and oxidized forms under its protocol. [Opened juice study](https://pubmed.ncbi.nlm.nih.gov/11985409/), [reconstituted juice study](https://pubmed.ncbi.nlm.nih.gov/30731582/)

### Fiber, fermentation and polyphenols

- Japan's tables distinguish soluble and insoluble fiber and, for selected foods, low- and high-molecular-weight soluble fractions and resistant starch. Australia adds inulin and other oligosaccharides. `food show oatBran 100 fiber` reports a specific dry-weight sample. Four citrus tissue profiles include pectin, cellulose, hemicellulose and lignin.
- `food bio tissuePeel 100` uses apparent disappearance fractions of 88%, 42% and 18% for hemicellulose, cellulose and lignin under a high-fiber diet. The study could not resolve pectin disappearance. The calculation excludes it. Apparent disappearance does not establish a fermentation yield. [Controlled fiber study](https://pubmed.ncbi.nlm.nih.gov/6269418/)
- `food bio auF000146 100` reads 3 g of inulin from the Australian Jerusalem artichoke record. At the 15 g inulin study dose, estimated 12-hour colonic production was 137, 11 and 20 mmol acetate, propionate and butyrate. The study assumed systemic appearance of 40%, 10% and 5%. The model scales these quantities linearly only for inulin. Other fibers do not automatically inherit this rule. [Boets et al.](https://pubmed.ncbi.nlm.nih.gov/26516911/)
- The catalog includes citrus flavanones, catechins, anthocyanidins, isoflavones, proanthocyanidins and phenolic acids. Hesperetin and naringenin aglycone equivalents are kept separate from hesperidin and narirutin glycosides. `food bio lab100 300` uses a proportional peak model fitted to 222 mg hesperidin and 0.46 µmol/L circulating hesperetin metabolites. At a second 444 mg dose it predicts 0.92 versus 1.28 µmol/L observed. This is a within-study dose check in five people. [Orange juice bioavailability study](https://pubmed.ncbi.nlm.nih.gov/12571654/)

The short-chain fatty acid and vitamin calculations are side analyses. Their outputs are not added as extra calories to the sugar ledger. Connecting them to longer-term health requires independently measured dose responses.

## Whole orange and juice at equal sugar

Using [USDA SR Legacy and linked flavonoid data](../data/foods/README.md) in `food match us169097 us169098 25` gives the following composition estimates.

| Quantity | Raw orange | Raw juice |
|---|---:|---:|
| Portion | 267.38 g | 297.62 g |
| Total sugars | 25 g | 25 g |
| Fiber | 6.42 g | 0.60 g |
| Vitamin C | 142.25 mg | 148.81 mg |
| Vitamin E, alpha-tocopherol | 0.48 mg | 0.12 mg |
| Hesperetin | 72.86 mg | 35.57 mg |
| Potassium | 483.96 mg | 595.24 mg |

Equal sugars still leave differences in energy, structure and compound quantities. These are separate food records, not measurements of the same orange before and after pressing. The two US records lack complete individual sugar analyses. For a simulation use a more complete profile, for example `us169917`, `jp07042`, `uk14-369` or `lab100`.

## Processing

A process chain operates in order on the whole batch. Examples:

```sh
$bin food process us169097 100 blend remove-fiber=1 water=50
$bin food process us169097 100 cook=270@85
$bin food compare jp07042 100 jp07043 100 vitamins
$bin food compare uk14-369 100 uk14-330 100 vitamins
```

- `blend` records homogenization with unchanged composition. The kinetic experiment uses `whole`, `blend`, `juice` or `solution` explicitly.
- `water=50` adds 50 g water and `water=-20` removes 20 g. Evaporation is idealized and cannot exceed available water. Thermal losses are not implied.
- `remove-fiber=1` removes one gram of aggregate fiber. Other reported substances are held constant, and fiber subtype, total carbohydrate and energy values that can no longer be trusted become unknown. It is an isolated perturbation, not a reconstruction of juicing.
- `cook=270@85` applies USDA citrus cooking retention factors and sets batch yield to 85 g. Starting at 53.2 mg vitamin C, 95% retention leaves 50.54 mg in the full batch. Concentration increases to about 59.46 mg/100 g because mass fell faster than vitamin C. Folate falls from 30 to 21 µg. The food-group check prevents applying a dairy rule to fruit. Within a group the user must select an appropriate operation. Generic citrus cooking is not a measured pasteurization factor.

For product-level comparisons, UK fresh and UHT juice entries report 48 vs 31 mg vitamin C per 100 g. Japan's straight and reconstituted Valencia juice entries report 22 vs 42 mg. Products, methods and origins vary. These comparisons do not support a universal heat or concentration penalty.

## Matched interventions

```sh
$bin food isolate lab100 300 fiber=0.05 hesperidin=0.001 c=0.0001 'fiber*hesperidin=0.0001'
$bin food probe lab100 300 juice
$bin food probe lab100 300 juice fiber=0.05 hesperidin=0.001 c=0.0001
$bin food course lab100 300 juice 5 replace fiber=0.05 hesperidin=0.001 c=0.0001
$bin food challenge
```

`probe` uses a single portion. `course` divides the daily portion into three equal servings and runs the fitted [combined model](TRANSFER.md). The metabolic bridge includes only the named glucose, fructose and sucrose. Sucrose contributes half to each monosaccharide. The measured components can differ slightly from the published total due to rounding. For example, the full trial bottle has a 25.0 g total and 25.1 g summed components. `match` uses the former. `probe` and `course` use the latter. Neither extrapolates missing components from a sugar total.

For measured native-unit amounts $q_i$, users can supply a scenario

$$
u=\operatorname{clip}_{[0,1]}\left(1-\sum_i a_i q_i-\sum_{i,j} b_{ij} q_iq_j\right).
$$

A coefficient of 0.001 for hesperidin means 0.001 per mg. The interaction coefficient for fiber and hesperidin is per g·mg. Negative terms increase uptake within the cap. No coefficient defaults to a benefit. Missing doses, traces and upper limits block a requested numeric term. The model cannot identify these effects merely from a list of compounds. The existing gastric half-times remain empirical transfer assumptions. Four 30-minute bins preserve carbohydrate plus residual. See [matrix evidence](MATRIX.md).

### Single-marker identification check

The [2026 juice study, Tables 1, 2 and 4](https://pubs.rsc.org/en/content/articlehtml/2026/fo/d5fo04536c) supplies measured composition and glucose peaks. In the 100% juice contrast, peak glucose was 7.8 mg/dL lower than in the comparator. `food challenge` attributes this entire difference to one marker at a time using the existing early-delivery slope. The comparison assumes zero effective marker in the control and a common liquid gastric curve. It does not treat an unreported assay as a measured zero in the database.

| Single-marker explanation | Predicted reduction at 50% juice, mg/dL |
|---|---:|
| Fiber | 6.58 |
| Hesperidin | 4.20 |
| Narirutin | 4.09 |
| Rutin | 3.84 |
| Total polyphenols | 4.05 |
| Potassium | 4.32 |
| Vitamin C | Less than approximately 1.54 |
| **Reported point contrast** | **2.30** |

The 50% arm reports vitamin C below 40 mg, so the C calculation produces a bound. The 100% arm's displayed vitamin C mean of 200 mg has an SD of 200 mg. The numerical experiment ignores uncertainty in that estimate. These are post hoc, shared-control checks in one study. The 50% point contrast does not establish a significant difference. No causal winner can be selected. In particular, do not interpret a fitted ingredient slope as an insulin-resistance effect.

## Verification boundary

[Composition.lean](../NutriForm/Food/Composition.lean), [Mechanisms.lean](../NutriForm/Food/Mechanisms.lean) and [Proofs.lean](../NutriForm/Food/Proofs.lean) provide exact rational arithmetic and proofs of serving scaling, retention bounds, intake partition, dose-response bounds, conservation and missing-data behavior. `Challenge.marker_fit` constructs an exact fit for every positive marker amount at the calibration dose. This is why the full-strength contrast alone cannot identify its cause. Lean does not prove that the ingested data are accurate or the sensitivity coefficients are physiologically valid.
