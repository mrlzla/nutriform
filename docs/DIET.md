# Which additions improve held-out predictions?

**The most consistent improvement in the new feeding tests was the liver-fat contrast between two overfeeding oils.** That result comes from one excluded study. The [cholesterol audit](CHOLESTEROL.md) found that detailed LDL-C modeling lost under rotation of the original three studies but improved the average after adding a fourth. The ketone curve beat a constant high-carbohydrate value and lost to a rule that selected the nearer measured diet. The optimizer therefore uses food composition and explicit preferences. The biological readouts remain available for separate comparisons.

The [vascular and food-matrix report](VASCULAR.md) covers the eight additional comparisons, including failed transfer tests.

## Study-level scorecard

The [registry](../NutriForm/Validation/Registry.lean) contains 24 comparisons and 154 arm or contrast rows, including repeated endpoints and sensitivity comparisons. The [common scorer](../NutriForm/Validation/Benchmark.lean) compares predictions on identical observations. It averages absolute error within each cohort, then gives each cohort equal weight. Units are specific to each row. There is no pooled error across biological endpoints.

| Excluded endpoint | Simpler comparator | Comparator MAE | New MAE | Studies improved / tested |
|---|---|---:|---:|---:|
| [Acute whey muscle synthesis](PROTEIN.md), %/h | Training mean | 0.00500 | 0.00853 | 0/1 |
| Same study, 40 g minus 20 g, points/h | No dose difference | 0.01000 | 0.00713 | 1/1 |
| Daily apparent N balance, mg N/kg/day | Zero net balance | 1.475 | 16.846 | 0/2 |
| [Total fat gain](ADIPOSE.md), L | Pooled oils | 0.675 | 0.675 | 0/1 |
| Visceral fat gain, L | Pooled oils | 0.139 | 0.139 | 0/1 |
| Visceral gain given measured total gain, L | Pooled partition | 0.0485 | 0.0518 | 0/1 |
| Liver fat change, percentage points | Pooled oils | 0.815 | 0.537 | 1/1 |
| [Relative LDL-C change](CHOLESTEROL.md), percentage points | SFA displacement alone | 3.347 | 2.263 | 3/3 |
| [Fasting BHB](KETONES.md), mmol/L | Constant high-carb value | 0.831 | 0.582 | 2/2 |
| Same BHB cohorts | Nearest measured diet | 0.503 | 0.582 | 0/2 |
| Fasting glucagon change, points | No change | 14.04 | 20.58 | 0/1 |
| Gluconeogenesis rate change, points | No change | 17.93 | 3.39 | 1/1 |
| [HFCS first-hour glucose area](DOSE_RESPONSE.md), mmol·min/L | Four-arm additive | 28.07 | 12.64 | 2/2 |
| [OJ glucose peak contrast](ORANGE_INTERACTION.md), mg/dL | Juice + hesperidin main effects | 1.46 | 2.52 | 0/1 |

The final two rows import earlier experiments into the common scorer. HFCS and juice were tested on different acute outcomes. Neither estimates their comparative chronic effects. The gluconeogenesis test also changed protein and exercise context. The lower BHB error relative to a flat comparator partly reflects recognition of a ketogenic diet. Both ketogenic test means were underestimated. For the alternative benchmark the rule picks the closer of Hall 2016's two measured carbohydrate energy shares and returns the associated mean BHB. This is a retrospective comparator.

**Longitudinal checks use measured exposures.** A diabetes odds ratio of 1.60 per baseline visceral-fat SD in a Japanese American cohort was compared with 1.68 and 2.42 in IRAS Family and Dallas, yielding an OR-scale discrepancy of 0.45 versus 1.05 for a null association. Adjustments and imaging scales differ. UK Biobank's positive association of measured apoB with subsequent myocardial infarction also had positive direction in both Copenhagen sex strata. The exposure contrasts differ, so this is a sign check only. See [adipose studies](ADIPOSE.md) and [apoB studies](CHOLESTEROL.md). Neither check validates a path from a model-generated diet to individual clinical risk.

## Calibration, uncertainty and rotating exclusions

Each endpoint has its own study inputs and fitted parameters. The shared checks reject empty splits, duplicate study/arm keys, train/test ID overlap and invalid scenario envelopes. The study identifiers are curated. Alias detection, verification of participant overlap across papers and source transcription still require review. The [scorecard](../NutriForm/CLI/Diet.lean) shows training and held-out losses side by side. Exact interpolation of two or three calibration points provides little evidence of transfer.

For a prediction interval supplied as `[lo,hi]`, the minimum absolute error is distance from the observed point to the interval. The maximum is the greater distance to either endpoint. Lean checks the pointwise inequality and propagates both bounds with identical study weights. Model parameters shared between arms can make simultaneous extremes unattainable. These are conservative scenario bounds with a fixed comparator. A point-only row has no uncertainty analysis. These bounds do not estimate individual or sampling uncertainty. Varying the LDL response ±25% gave an MAE envelope of 0.97–5.25, which spans the 3.35 baseline. Varying the oil-specific rates ±20% gave 0.473–0.601 for liver-fat change, below 0.815 in that chosen range.

The [rotating study test](../NutriForm/Validation/StudyFolds.lean) holds one entire cohort out, fits using only the other studies, passes test inputs to the frozen predictor, and scores after prediction. One regression test changes all excluded DIVAS outcomes and checks that no prediction changes. Each study receives one total unit of fitting weight. These refits are sensitivity tests in addition to the original split.

| Outcome | Excluded study | Simple MAE | Detailed MAE |
|---|---|---:|---:|
| LDL-C, points | DIVAS | 2.375 | 1.684 |
| | RISSCI-1 | 2.232 | 3.455 |
| | Mensink–Katan | 5.975 | 4.397 |
| | Brassard | 2.879 | 2.123 |
| | **Mean across studies** | **3.365** | **2.915** |
| N balance, mg N/kg/day | Campbell 2008 | 16.833 | 16.826 |
| | Campbell 1994 | 1.600 | 8.028 |
| | Gersovitz 1982 | 1.350 | 8.621 |
| | **Mean across studies** | **6.594** | **11.158** |

For LDL-C the tracer slope is fixed separately, then the clearance slopes are estimated by weighted least squares on implied clearance changes. The test repeats with the tracer slope scaled by 0.75 and 1.25, refitting clearance each time. The resulting average model error ranges from 2.848 to 2.982 points. Nitrogen refits the intake slope and intercept. Holding out Campbell 2008 leaves a narrow intake range near 0.8 g/kg/day and requires extrapolation. These checks are retrospective. None of the new readouts has been promoted to a universal diet score.

## Running the optimizer

```sh
lake build
lake test
bin=.lake/build/bin/nutriform
$bin diet optimize
$bin diet optimize 2000 80 25 10 2.4
$bin diet list
$bin diet show tofu-beans-sunflower 2000 80
$bin diet compare beef-rice-butter beef-rice-sunflower 2000 3
$bin diet compare butter olive 2000 3 --file data/diets/example.txt
$bin diet whey 20
```

`optimize` takes catalog kcal, minimum protein g, minimum fiber g, maximum saturated fat as percent of energy, and optional minimum B12 µg. The no-argument example uses 2,000 kcal, 80 g, 25 g, 10% and no B12 constraint. Those are illustrative choices. The [menu generator](../NutriForm/Food/Plans.lean) combines a common seven-food base with five protein foods, three starch or legume choices and four fats, plus a separate low-carbohydrate example. All gram weights scale together to exactly match the catalog energy target. Food data come from the bundled [USDA table](../data/foods/README.md).

The example yields 39 feasible menus out of 61. Four are undominated under the specified preference for more protein, more fiber and less saturated fat. With a 2.4 µg B12 floor, 18 are feasible and three are undominated. This is a finite menu search. The emphasis on maximizing fiber and protein can favor impractically large servings. The food choices, limits and objectives do not define a complete, safe or recommended meal plan. Some templates contain no source of B12. Unknown B12 fails a positive floor. Calcium, iron and sodium are reported as measured composition only. No bioavailability correction or clinical upper limits are inferred.

`show` takes a menu ID, kcal and body mass in kg. Apparent daily nitrogen balance is available only within the calibration range. The separate whey command applies to a single whey-isolate serving. It is never applied to a mixed daily menu. `compare` takes two IDs, kcal and a reference LDL-C in mmol/L. It reports dominance, a BHB scenario and an LDL-C estimate only for sufficiently matched exchanges. In addition to the [fat-exchange limits](CHOLESTEROL.md), changes in protein, available carbohydrate and total fat must each be within 1.5 energy points. Co-changing micronutrients, food structure and matrix can still confound the interpretation. The illustrative butter → linoleic sunflower swap at a reference 3 mmol/L yields −0.312 mmol/L with a scenario range of −0.390 to −0.234. The high-oleic version yields −0.230 mmol/L. The [oil guide](OILS.md) explains why the compositional ranking of these oils differs from the LDL scenario and why neither scores processing. This result cannot predict an infarction.

For a custom menu, use one line per named day, as in [example.txt](../data/diets/example.txt). Use a unique one-word name, then space-separated `usID=grams` entries. Weights must correspond to the listed food state, such as cooked beans or dry oats. Find IDs with `nutriform food find TEXT us`. Append `--file PATH` to list, show, compare, optimize or simulate. Missing required nutrients or unrecognized foods fail the request. The [proofs](../NutriForm/Food/PlanProofs.lean) characterize exactly the feasible undominated set.

## Combined accounting

```sh
$bin diet simulate low-carb 2000 3 200 0.1 0.2 50
$bin diet simulate beef-rice-butter 2000 7 0
```

The [six-hour experiment](../NutriForm/Insulin/WholeDiet.lean) takes menu ID, catalog kcal, days and the stipulated daily surplus in kcal. Optional inputs are the fraction of dietary fat energy entering ketogenesis, the fraction of released amino-acid energy assigned to gluconeogenesis, and optional extra non-visceral storage capacity in kcal. The two fractions default to zero and the capacity to unlimited. The first example is a stress test. Its 50 kcal spare capacity is deliberately restrictive. There is no measured estimate of personal capacity.

The ledger uses four equal feedings, 4 kcal/g available carbohydrate, 9 kcal/g fat and 4 kcal/g protein. Available carbohydrate is approximated by USDA total carbohydrate minus fiber. The reported catalog kcal and reconstructed substrate kcal can differ. The specified surplus is relative to the reconstructed total. The simulation assumes neutral net tissue protein balance, processes dietary protein as available substrate, and accounts for 25 kcal per gram of nitrogen leaving the amino pool. Its nitrogen loss records do not remove that energy a second time. Nitrogen excretion, tissue turnover, ketone yields and precursor assignments are model assumptions. The CLI uses immediate processing, full energy transfer yield and full use of available ketones, while the Lean model exposes processing and utilization fractions. Conversion losses, if present, count toward energy demand. Negative remaining demand or invalid stores reject a step.

The [combined proof](../NutriForm/Validation/WholeDietProofs.lean) checks that the change in stored energy plus excreted ketone energy equals one quarter of daily macro energy minus one quarter of daily demand. Visceral fat is inside the adipose pool. The separate hourly apoB steps use normalized particle units. Blood BHB, fasting glucagon, nitrogen balance, acute muscle synthesis and percentage-point MRI estimates are independently calibrated readouts. Their concentrations or rates do not set unmeasured energy transfers. The full time course has no independent end-to-end clinical validation. Lean verifies conservation under the chosen assumptions.

## Export and test

```sh
$bin diet validate
$bin diet validate details
$bin diet validate folds
mkdir -p data/build
$bin diet validate csv > data/build/diet-validation.csv
$bin diet validate rows > data/build/diet-arms.csv
python3 -B -m unittest discover -s scripts
```

All numerical model fits, uncertainty propagation, comparisons and menu selection run in Lean. The validation command reports the study-specific bounds and cohort identifiers. Older [meal](MEALS.md), [glucose](REGULATION.md) and [longitudinal](LONGITUDINAL.md) commands remain available for analyses that use different sampling designs or losses.
