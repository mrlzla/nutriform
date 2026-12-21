# Seven health questions, scoped decisions and excluded-study tests

[Expanded 56-cohort analysis](EXPANDED.md) · [Download the interactive explorer](https://raw.githubusercontent.com/mrlzla/nutriform/main/docs/expanded.html) · [Source checks](SOURCE_GATE.md)

[Evidence reliability and robust calibration](RELIABILITY.md) · [Study inventory](EVIDENCE_INVENTORY.md) · [Comparator reversals](DIRECTION_STRESS.md)

The [conclusion records](CONCLUSIONS.md) link each answer to its evidence IDs, assumptions and fixed study exclusions.

See [the larger longitudinal tests](PROSPECTIVE.md) for updated meal forecasts and separate cohorts with diabetes and cardiovascular follow-up.

See the [six adaptation models and their excluded-study results](ADAPTIVE_PROCESSING.md) for the next set of tests.

See [food processing and health outcomes](PROCESSING_HEALTH.md) for the linked mortality analysis, trial transfers, satiety and mitochondrial measurements.

See the [seven food processing mechanisms](UPF.md) for excluded-study tests of meal intake, frying products and intestinal markers.

See [seed oils, food processing and heart disease](OIL_CONTEXT.md) for historical US trends, linked mortality analyses and food processing trials.

**The layer distinguishes a finding about a particular comparison from a prediction for another study.** It contains 53 records with source links, grouped into seven questions. The original 26-record [evidence index](EVIDENCE.md) and its commands remain available. The [expanded library](../NutriForm/ClaimLibrary.lean) adds 27 records. Different outcomes and publications using the same people share cohort identifiers.

The cautious forecast improved on the unmodified training average in 9 of 14 excluded studies. Only 3 of 11 comparison families had lower mean absolute error than both the training average and no difference. On ten separate existing model tests, the adjustment improved four but never beat both alternatives. These checks do not justify changing the default simulation or using a single score for overall health.

[Study-level contrasts](claim-holdouts.csv) · [Errors and direction checks](claim-scores.csv) · [Existing model comparison](claim-models.csv) · [All claim decisions and sources](claims.json)

## Use the evaluator

From the repository root, build the executable and generate the interactive explorer. Open `data/build/claims.html` locally. The HTML embeds aggregate data and requires no network connection to view. Source links open the publications.

```sh
lake build
python3 -B scripts/claims_report.py
bin=.lake/build/bin/nutriform
$bin claims evaluate
$bin claims evaluate 2
$bin claims judge cv-events lower clinical
$bin claims judge cv-events lower clinical 0 0.02
$bin claims judge twins-ldl lower randomized 10
$bin claims judge meat-total lower clinical
$bin claims compare plants 5
$bin claims absolute cv-events 100
$bin claims validate
```

* `evaluate N` displays the question, selected studies, evidence gaps and prediction checks. The main answers are curated interpretations. The gates, margins, interval checks and forecast errors are computed in Lean.
* `judge ID lower|higher [report|randomized|clinical [MARGIN [EXTRA_ERROR]]]` uses the specified record's actual population, comparison, endpoint and duration. The starting scope is printed. The Lean API also accepts a user-specified scope. `report` keeps the published design, `randomized` requires a trial or randomized-trial review, and `clinical` also requires a disease event. A sunburn rating, weight or LDL measurement cannot answer a clinical-event request.
* Ratios are measured from one and differences from zero. For a lower claim the directed contrast is null minus estimate. For a higher claim it is estimate minus null. A positive decision requires the entire directed 95% interval, widened by the user-supplied absolute discrepancy, strictly above the margin. An interval touching the margin is inconclusive. The extra discrepancy represents an assumption. Passing a margin of 0.10 for an RR asks for more than a 10% relative effect. A missing contrast interval leaves a point-only result, even if a P value is available.
* `compare FAMILY [MARGIN]` applies the direction of the original calibration mean to all listed studies. It reports reversals, margin failures and missing or overlapping intervals separately. This diagnostic explicitly relaxes exact study matching to test transfer. It is not a pooled causal estimate. `claims validate` lists the family IDs.
* `absolute` maps a randomized clinical RR and its interval to fewer events per 1,000 at a stipulated baseline risk. For a compatible risk of 100 per 1,000, RR 0.83 (0.70–0.98) maps to 17 fewer (2–30). The assumed comparator risk has no uncertainty in this calculation. Hazard ratios, rate ratios and nonclinical outcomes are ineligible.

The [evaluation code](../NutriForm/ClaimEvaluation.lean) never turns a successful forecast into a positive clinical finding. The [proofs](../NutriForm/ClaimProofs.lean) establish the exact support criterion, the randomized-event requirement for a clinical pass and that increasing extra error cannot turn a failed claim into a pass. These are guarantees about classification of the inputs. They cannot establish source accuracy, biological truth or the validity of extrapolation.

## What the evidence says

### 1. Glucose, fat type and insulin resistance

The [sequential mediation tests](MEDIATION.md) examine early energy intake, weight, sensor glucose, tissue lipids and hormonal markers before later insulin-sensitivity measurements. No single intermediate reliably explained the diet contrasts.

The [randomized diet comparisons](CAUSAL.md) distinguish assignment effects on fasting glucose from changes in insulin-resistance indices. Neither the fasting measures nor the diet contrasts isolate glucose, insulin clearance or a particular fat as the cause.

The [longitudinal tests](INTERVENTIONS.md) compare follow-up forecasts based on diet and weight, tissue lipids, fasting fatty acids and pancreatic markers. The additional measurements did not consistently improve predictions in excluded studies.

The [physiological tests](PHYSIOLOGY.md) estimate insulin resistance against measured suppression and clamp outcomes. These studies cannot distinguish the causal effects of long-term glucose and fat intake.

In [Aeberli](https://pmc.ncbi.nlm.nih.gov/articles/PMC3526231/), nine men had greater insulin-mediated suppression of liver glucose production after glucose than after fructose. The direction of fasting insulin differed between this study and [Kuzma](https://pmc.ncbi.nlm.nih.gov/articles/PMC6395516/). Fasting insulin, clamp response and insulin resistance are distinct. In an [isocaloric feeding review](https://doi.org/10.1371/journal.pmed.1002087), replacing 5% of energy from saturated fat with polyunsaturated fat lowered HOMA-IR by 4.1% on average. A separate minimal-model sensitivity analysis was inconclusive. No exact year-long pure glucose versus saturated fat clamp study appears in the library.

The [HFCS dose experiment](https://pmc.ncbi.nlm.nih.gov/articles/PMC9030734/) cannot isolate glucose from fructose because their proportions were fixed. In the [juice pilot](https://pmc.ncbi.nlm.nih.gov/articles/PMC7996959/) both arms declined on the Matsuda index and the juice versus sucrose difference was inconclusive. A [calorie-restricted trial](https://pubmed.ncbi.nlm.nih.gov/28526377/) reported lower HOMA-IR with juice. Neither comparison establishes that orange juice protects against HFCS. The [glucose peak check](LONGITUDINAL.md) shows that the small gain over glucose area reversed under denser sampling. See also [fiber and polyphenols](INTERACTIONS.md), [vitamins and processing](COMPOSITION.md) and [movement and sleep](VALIDATION.md).

### 2. Saturated fat, cholesterol and cardiovascular outcomes

The [2020 Cochrane review](https://www.cochrane.org/evidence/CD011737_effect-cutting-down-saturated-fat-we-eat-our-risk-heart-disease) estimated RR 0.83 for combined cardiovascular events and 0.95 (0.80–1.12) for cardiovascular mortality. A [later review](https://pubmed.ncbi.nlm.nih.gov/41397264/) reported RR 0.75 (0.58–0.99) for nonfatal MI in the polyunsaturated substitution subgroup. The replacement and starting risk matter. Low event rates in particular high-fat populations are compatible with a relative effect.

The historical Oslo-to-Sydney test below deliberately stresses portability between dissimilar interventions. Their endpoints differ from the combined-event review. Neither review is used to forecast a constituent trial. The [oil guide](OILS.md) distinguishes cultivar, refining, hydrogenation and repeated heating. [Measured loss of minor constituents during refining](https://pmc.ncbi.nlm.nih.gov/articles/PMC8839766/) does not quantify clinical harm. For uncertainty between [lipid exposure and arterial outcomes](FORECAST.md), the engine retains separate model comparisons.

### 3. Sunlight, UV dose and sunscreen

UVB contributes to vitamin D synthesis. Excess UV harms skin and eyes. [WHO guidance](https://www.who.int/news-room/questions-and-answers/item/radiation-protecting-against-skin-cancer) recommends protection when the UV index reaches 3, including shade, clothing and broad-spectrum SPF 30 or higher. At the same ten minutes, the [ambient dose calculation](../NutriForm/UV.lean) gives 45 J/m² at index 3 and 120 J/m² at index 8. Neither specifies a personal safe time. [SPF](https://www.fda.gov/about-fda/center-drug-evaluation-and-research-cder/sun-protection-factor-spf) is a test-dose ratio.

[Nambour](https://pubmed.ncbi.nlm.nih.gov/10475183/) found fewer squamous-cell tumours with daily sunscreen. The first-new-cancer interval included the null. [Sun-D](https://pubmed.ncbi.nlm.nih.gov/40927943/) found a smaller rise in vitamin D with routine SPF 50+ use. The field comparison below tests two formulations and sunburn, without equating higher SPF to longer exposure or a cancer endpoint.

### 4. Meat and replacements

Replacing red meat with nuts, legumes or soy was associated with lower coronary risk in [US male health professionals](https://www.bmj.com/content/371/bmj.m4141). The association cannot establish a randomized effect. The [feeding study](https://pmc.ncbi.nlm.nih.gov/articles/PMC6599736/) observed higher LDL with both red and white meat than nonmeat protein in the tested menus. Processed meat and colorectal cancer are a separate issue covered by [IARC](https://www.iarc.who.int/wp-content/uploads/2018/11/Monographs-QA_Vol114.pdf). Different plant analogues produced different responses in the trials below.

### 5. Plant-based diets

The [twin trial](https://pubmed.ncbi.nlm.nih.gov/38032644/) found lower LDL-C and weight after eight weeks on a healthy vegan diet. The [74-week diabetes trial](https://pmc.ncbi.nlm.nih.gov/articles/PMC2677007/) reported a smaller, uncertain all-participant LDL-C difference. Its estimate using measurements before medication changes was larger. Medication changes, caloric intake and comparator menus affect interpretation. Adequacy depends on actual foods, including a [reliable B12 source](https://ods.od.nih.gov/factsheets/VitaminB12-HealthProfessional/) for vegan diets.

### 6. Protein, fat and carbohydrate

Adult population reference ranges of 10–35%, 20–35% and 45–65% of energy, respectively, leave many possible combinations. [National Academies](https://www.nationalacademies.org/read/27957/chapter/5) These are population ranges, not an individualized optimum. [POUNDS LOST](https://pubmed.ncbi.nlm.nih.gov/19246357/) found similar two-year weight loss across assigned targets. The twelve-month trial differences below varied. `macros` demonstrates changing goals and constraints, and `diet optimize` evaluates the specified menu and nutrient goals. Acute muscle protein synthesis cannot establish optimal daily protein intake.

### 7. Is keto sound?

The [Keto-Med trial](https://pubmed.ncbi.nlm.nih.gov/35641199/) found no clear HbA1c advantage at 12 weeks. Triglycerides fell more with keto, while LDL-C increased relative to Mediterranean-plus. This trade-off remains even if ketosis is successfully predicted. The two high-saturated-fat, very-low-carbohydrate trials below concern specific diets. They do not establish the response to an unsaturated-fat-rich ketogenic diet or long-term cardiovascular safety.

## How the excluded studies were tested

The [transfer module](../NutriForm/Validation/ClaimTransfer.lean) fits the average signed study contrast within each family. Predictions are issued for each excluded study using only the training values. The cautious rule gives one additional study's weight to no difference. With `n` training studies and null `z`, the prediction is `(sum(training contrasts) + z) / (n + 1)`. This fixed regularization strength is a modeling choice. Shrinkage cannot change the predicted sign. No held-out outcome sets the shrinkage strength or corrects a prediction. These studies were selected retrospectively with published results available. The tests are neither blinded nor a systematic review.

The fixed split has 13 training and 14 test cohorts. The code rejects duplicate training or test cohorts and overlap across sides, including across families. The rotation reuses the same 27 studies and scores each once while excluded from its family fit. Trial assignments, means, subgroup results and interventions differ. Read every transfer as conditional on the assumptions in the [score file](claim-scores.csv).

| Study family and held-out endpoint | No difference | Training mean | Cautious | Sign matches |
|---|---:|---:|---:|---:|
| Sugar, fasting insulin ratio | **0.134** | 0.208 | 0.171 | 0/1 |
| Saturated vs monounsaturated fat, sensitivity change in pp | 6.20 | 5.80 | **0.20** | 1/1 |
| Diet and activity, diabetes incidence-rate ratio | 0.476 | **0.114** | 0.181 | 2/2 |
| Walking breaks, glucose iAUC ratio | 0.388 | **0.142** | 0.265 | 1/1 |
| Sleep restriction, clamp glucose production ratio | **0.367** | 0.589 | 0.478 | 0/1 |
| Modified fat diet, coronary death RR | **0.614** | 0.773 | 0.694 | 0/1 |
| SPF products, net paired sunburn difference in pp | 16.67 | 33.58 | **8.46** | 1/1 |
| Plant substitutes vs meat, LDL-C mg/dL | 4.54 | 6.26 | **1.46** | 2/2 |
| Vegan diets, LDL-C mg/dL | 14.35 | **2.65** | 6.55 | 2/2 |
| Low fat vs low carb, 12-month weight in kg | **0.70** | 2.00 | 1.10 | 1/1 |
| Very low carbohydrate, LDL-C mmol/L | 1.82 | **1.22** | 1.52 | 1/1 |

Values are mean absolute errors, so lower is better. The direction matched 11/14 held-out estimates. The cautious rule beat the mean in 7/11 families, and both alternatives in the fat-type, SPF and meat families. Rotating exclusions gave 14/27 wins against the mean and 21/27 directional matches. These counts describe the selected comparisons. They are not a performance probability for a new clinical claim.

### Calibration and exclusion ledger

| Family | Training | Excluded observations and caveats |
|---|---|---|
| Sugar | [Aeberli](https://pmc.ncbi.nlm.nih.gov/articles/PMC3526231/), glucose/fructose fasting insulin 105.4/113.8 | [Kuzma B](https://pmc.ncbi.nlm.nih.gov/articles/PMC6395516/), 9.3/8.2. Ratios cancel units. Doses, populations and timing differ. |
| Fat type | [KANWU](https://pubmed.ncbi.nlm.nih.gov/11317662/), −10 minus +2 | [RISCK Table 2](https://pmc.ncbi.nlm.nih.gov/articles/PMC3594881/), high-GI arms −4.1 minus +2.1. The reported global test was inconclusive. |
| Lifestyle | [Finnish DPS](https://doi.org/10.1056/NEJM200105033441801), 32/78 | [DPP](https://pubmed.ncbi.nlm.nih.gov/11832527/), 4.8/11 and [Da Qing](https://pubmed.ncbi.nlm.nih.gov/7796655/), 9.6/15.7. Rates within trials use matching denominators. These bundled interventions cannot isolate one food. |
| Walking | [Dunstan](https://pubmed.ncbi.nlm.nih.gov/22374636/), 5.2/6.9 | [Dempsey](https://pubmed.ncbi.nlm.nih.gov/27208318/), 14.8/24.2. Brief walking occupies 10% of each interval. |
| Sleep | [Donga](https://pubmed.ncbi.nlm.nih.gov/20371664/), 4.4/3.6 | [Rao](https://pmc.ncbi.nlm.nih.gov/articles/PMC4399283/), 0.19/0.30. One versus five nights, different clamp procedures. |
| Coronary death | [Oslo](https://doi.org/10.1161/01.CIR.42.5.935), 79/206 versus 94/206 | [Sydney](https://www.bmj.com/content/346/bmj.e8707), rounded 16.3%/10.1%. Crude RR differs from the published time-to-event HR. Follow-up and replacement foods differ. |
| SPF | [Vail](https://pubmed.ncbi.nlm.nih.gov/29291958/), (110−10)/199 | [Florida Table 1](https://doi.org/10.1016/j.jaad.2019.09.018), (9−0)/54 on day one. Numerator counts worse on SPF 50+ minus worse on SPF 100+. All ties remain in the denominator. The cumulative (31−4)/55 is the same study. The trials shared a sponsor. |
| Meat | [SWAP-MEAT](https://pmc.ncbi.nlm.nih.gov/articles/PMC7657338/), −10.8 mg/dL | [Toh Table 4](https://pubmed.ncbi.nlm.nih.gov/38599522/), −0.08 mmol/L from displayed changes and [FOOD-1](https://doi.org/10.1038/s41598-026-41165-3), −6.0 mg/dL. Phase-end and change contrasts are approximate matches. |
| Plants | [Barnard diabetes](https://pmc.ncbi.nlm.nih.gov/articles/PMC2677007/), −4.1 mg/dL and [Kahleova](https://jamanetwork.com/journals/jamanetworkopen/fullarticle/2773291), −0.5 mmol/L | [Barnard Mediterranean](https://pubmed.ncbi.nlm.nih.gov/33544066/), −14.8 mg/dL, stable medication subset and [Landry](https://pubmed.ncbi.nlm.nih.gov/38032644/), −13.9 mg/dL. LDL-C in mmol/L is divided by 0.0259 for both mg/dL families. |
| Macros | [Stern](https://pubmed.ncbi.nlm.nih.gov/15148064/), +1.9 kg and [Bazzano](https://pubmed.ncbi.nlm.nih.gov/25178568/), +3.5 kg | [DIETFITS](https://pubmed.ncbi.nlm.nih.gov/29466592/), +0.7 kg. All signs are low-fat minus low-carbohydrate weight change. |
| Keto | [Brinkworth](https://pubmed.ncbi.nlm.nih.gov/19439458/), +0.60 mmol/L | [Burén](https://pubmed.ncbi.nlm.nih.gov/33801247/), +1.82 mmol/L. Burén overlaps the Sjödin ketone work and contributes once here. |

### Does the adjustment improve existing engine predictions?

The [ten model comparisons](claim-models.csv) bring the same skeptical weighting to the prior [registry](DIET.md). For each row, use `(n × model + baseline) / (n + 1)` where `n` counts training groups listed in the benchmark. This count can differ from independent studies supporting all parameters. The original benchmark scorer averages test arms within study before averaging studies. The rule lowered MAE for juice peaks, polar compounds, daily nitrogen balance and ketones. The simpler comparator still performed better in each of those four. In the remaining six the original model beat the adjustment. These secondary results share cohorts and include laboratory endpoints. They do not expand the primary study count.

### Reproduce the exports

```sh
lake build
lake test
bin=.lake/build/bin/nutriform
$bin claims export > docs/claims.json
$bin claims validate csv > docs/claim-scores.csv
$bin claims validate rows > docs/claim-holdouts.csv
$bin claims validate models > docs/claim-models.csv
python3 -B scripts/claims_report.py
python3 -B -m unittest discover -s scripts
```

[Independent tests](../scripts/test_claims.py) reconstruct the predictions and scores from the rotation ledger, check patient-cohort separation at the identifier level, verify gates and compare regenerated exports. No participant-level records appear in the report.
