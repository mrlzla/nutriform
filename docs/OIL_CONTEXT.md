# Seed oils, food processing and heart disease

[Omega-6, EPA and cardiovascular events](OMEGA_CVD.md) · [Download the coronary evidence explorer](https://raw.githubusercontent.com/mrlzla/nutriform/main/docs/omega-heart.html)

See [the larger longitudinal tests](PROSPECTIVE.md) for updated meal forecasts and separate cohorts with diabetes and cardiovascular follow-up.

See [food processing and health outcomes](PROCESSING_HEALTH.md) for the linked mortality analysis, trial transfers, satiety and mitochondrial measurements.

See the [seven food processing mechanisms](UPF.md) for excluded-study tests of meal intake, frying products and intestinal markers.

**The US timeline does not support a simple claim that more cooking oil consistently led to more heart-disease deaths.** In an exploratory analysis of 9,018 adults, accounting for food processing and dietary composition changed the estimated oil association very little. Repeating the analysis with two dietary recalls also showed no clear association. Much of the estimated oil was in mixed foods with uncertain processing labels. The data cannot establish the safety or harm of an isolated oil, the effect of replacing butter, or which component of a packaged food caused an outcome.

[Historical series](../data/curated/studies/us-heart-disease.csv) · [Lean survey model](../NutriForm/Validation/OilContext.lean) · [Preparation](../scripts/prepare_oil_context.py) · [Independent audit](../scripts/test_oil_context.py)

## 1. Did the two historical trends rise together?

I used US data because the proposed post-WWI timing can be checked against a long national series. Cottonseed oil was available before the war. A reconstruction estimated US availability of 0.4 kg per person in 1909. Soybean oil subsequently grew from roughly 0.01 kg in 1909 to 11.6 kg in 1999. These figures are estimates from food supply, not individual consumption. [Blasbalg et al., Table 2](https://pmc.ncbi.nlm.nih.gov/articles/PMC3076650/)

![Historical cooking-oil availability and age-adjusted mortality](oil-history.svg)

The oil category in [USDA Table 1c](https://www.govinfo.gov/content/pkg/GOVPUB-A-PURL-LPS25158/pdf/GOVPUB-A-PURL-LPS25158.pdf#page=19) includes salad and cooking oils of different origins. The table reports butter, margarine and shortening separately. The lower chart averages the annual [NCHS age-adjusted heart-disease death rates](https://data.cdc.gov/d/6rkc-nb2q) within the same periods. The first period covers 11 years. Rates are per 100,000. The chart uses a single NCHS series throughout.

* **Early period.** From 1909–19 to 1950–59 oil availability rose from 2.1 to 9.7 lb per person per year while the average death rate rose from 351 to 565.
* **Later period.** From 1950–59 to 1990–99 oil availability rose to 29.4 lb, roughly tripling. The average death rate fell about 48% to 296.
* **Delayed effects.** The [Lean check](../NutriForm/Validation/OilHistory.lean) counts oil increases followed by mortality decreases. There were 4 of 8 adjacent changes at zero lag and 4 of 7, 4 of 6 and 4 of 5 with lags of one, two or three periods. Oil supply increased at every step. Moving the exposure earlier therefore provides little information about the true delay. These are descriptive counts from correlated observations.

**Incidence and death rates differ.** Deaths reflect how often people develop disease and how well they survive it. [CDC](https://www.cdc.gov/mmwr/preview/mmwrhtml/mm4830a1.htm) dates the broad heart-disease mortality peak to 1950 and the narrower coronary mortality peak to 1963. [Death registration](https://www.cdc.gov/nchs/nvss/mortality/hist290a.htm) covered a changing set of states before 1933, and cause-of-death coding changed over time. In four US communities, [ARIC surveillance](https://pmc.ncbi.nlm.nih.gov/articles/PMC3341729/) found declines in both incident infarction and case fatality between 1987 and 2008 after accounting for changing diagnostic biomarkers. [Ford et al.](https://pubmed.ncbi.nlm.nih.gov/17554120/) estimated that both improved treatments and changes in risk factors contributed to the national decline in coronary mortality. Those differences can mask harmful or protective effects. The historical comparison cannot isolate causation.

## 2. Can we separate the oils from the food?

The [NOVA framework](https://pmc.ncbi.nlm.nih.gov/articles/PMC10261019/) classifies ordinary culinary oils as processed culinary ingredients. A snack containing the oil can be ultra-processed. Refining, partial hydrogenation, repeated high-temperature use and the formulation of a finished food are distinct. See the [oil chemistry guide](OILS.md) and [FDA assessment of partially hydrogenated oils](https://www.fda.gov/food/food-additives-petitions/final-determination-regarding-partially-hydrogenated-oils-removing-trans-fat).

I linked [NHANES food recalls](https://wwwn.cdc.gov/Nchs/Data/Nhanes/Public/2009/DataFiles/DR1IFF_F.htm) from 2005–10 to [EPA's food commodity recipe database](https://fcid.foodrisk.org/dbc/), [food-level labels and predictions](https://github.com/menicgiulia/MLFoodProcessing/tree/9a481b53f7d33348a47047c4b88a6d71209fb428), and the [2019 public linked mortality release](https://www.cdc.gov/nchs/data/datalinkage/public-use-linked-mortality-file-description.pdf). The recipe release ends with the 2009–10 cycle. Individual records stay in the local ignored build cache.

**Oil definition.** Combine estimated soybean, corn, rapeseed/canola, safflower, sunflower and cottonseed oil grams. For each food and reported modification code, multiply consumed grams by the sum of corresponding commodity weight percentages divided by 100. All included lines matched recipes. [EPA codebook, Table A.4](https://fcid.foodrisk.org/docs/WWEIA-FCID_0510_Background-Codebooks-ControlStats.pdf#page=13) Unspecified vegetable oil is distributed across several sources by recipe assumptions. This is a commodity-equivalent estimate. It is not a laboratory measurement of the actual brand, refining, trans-fat content, oxidation or oil reuse.

**Processing definition.** Use explicit NOVA 1–4 labels in the published 2009–10 FNDDS training file when available. Put mixed or unclassified labels 12 and 0, and unmatched food codes, in a separate unknown group. Map the same codes across the three cycles. Each participant contributes a fraction of calories explicitly labeled group 4 and a fraction uncertain. The remaining reference includes groups 1 through 3. This is a partial food-code classification. The [full NHANES implementation](https://pmc.ncbi.nlm.nih.gov/articles/PMC10127522/) also disaggregates recipes and uses context. Its [NCI release](https://epi.grants.cancer.gov/nova/) requires a proposal. I did not treat the incomplete labels as a complete NOVA assessment.

A sensitivity analysis fills uncertain matched foods with [FoodProX](https://doi.org/10.1038/s41467-023-37457-1) class-4 probabilities from the published 62-nutrient model and adjusts for unmatched energy. It relies partly on the same nutritional information in the regression. It cannot provide an independent measurement of processing. All 62 input columns and training labels are checked for row alignment before use.

| Primary survey-weighted exposure summary | Estimate |
|---|---:|
| Combined recipe oil per 2,000 kcal | 27.1 g |
| Soybean / sunflower share of estimated oil | 84.82% / 0.52% |
| Oil in labeled group 4 foods | 58.72% |
| Oil in uncertain foods | 40.72% |
| Oil in other labeled foods | 0.56% |
| Energy explicitly labeled group 4 | 44.50% |
| Energy uncertain, including unmapped | 36.72% |
| Energy share under the expanded classifier | 67.87% |

The oil shares are fractions of weighted total grams. Nutrient densities and calorie shares are participant-weighted means. The small other-labeled fraction reflects classification gaps, especially for recipes. It should never be interpreted as the fraction of all cooking done at home. In particular we lack enough confidently classified oil outside group 4 to contrast a spoonful in a home-cooked meal against the same oil in an industrial product.

## 3. Eight-year heart-disease mortality

I used all eligible adults aged 40–79 with a reliable day-one recall, positive dietary weight, eligible mortality linkage, known follow-up status and complete covariates. Of 9,958 adults in the age range, 9,235 had eligible day-one recall information, 9,228 met the linkage and outcome criteria, and 9,018 entered the analysis. There were 200 heart-disease deaths and 973 deaths from any cause within 96 months of examination. The target is public leading cause 001. Other deaths count as competing events with target zero. The public file can contain perturbed causes or follow-up times. It does not measure nonfatal heart attacks.

![Adjusted associations for one and two recalls](oil-associations.svg)

**Main estimate.** Each odds ratio compares an additional 10 g estimated oil per 2,000 kcal at fixed modeled covariates. One indicates no association. The outcome is odds of death within eight years. This comparison does not specify which food, fat or carbohydrate the oil replaces.

| Model or sensitivity | One recall, n=9,018 | Both recalls, n=8,086 |
|---|---:|---:|
| Background factors + oil | 1.040 (0.958–1.130) | 1.028 (0.911–1.160) |
| Also adjust group 4 and unknown energy | 1.039 (0.958–1.128) | 1.029 (0.930–1.140) |
| Also adjust nutrients, drinks and meats | 1.038 (0.946–1.139) | 1.000 (0.902–1.108) |
| Substitute the expanded processing measure | 1.034 (0.943–1.135) | 0.992 (0.892–1.103) |
| Cap recipe oil at reported fat per item | 1.052 (0.937–1.182) | 1.023 (0.909–1.150) |
| Soybean oil alone | 1.049 (0.948–1.160) | 1.010 (0.896–1.138) |
| Exclude prior disease and intakes outside 500–5,000 kcal | 1.037 (0.907–1.185) | 0.949 (0.782–1.151) |

The two-day subset had 173 heart-disease deaths. Using only day one in those same people with the same two-day weights gave 1.028 (0.934–1.130) for the full model. Adding the second day brought it closer to one. Neither one nor two recalls establishes habitual intake. The earlier and later one-day estimates were 1.008 and 1.114. The corresponding two-day estimates were 1.040 and 0.899. A positive estimate in a single specification should be interpreted alongside this instability.

**Components.** The full model uses saturated fat share, fiber, sodium, total sugar, energy from soft drinks, fruit drinks and sport/energy drinks, and energy from cold cuts, cured meats, bacon, frankfurters and sausages. Food categories omit some mixed dishes. In the first analysis the beverage term per 10 percentage points of energy was 1.35 (1.04–1.76). With day one in the matched sample it was 1.36 (1.00–1.86), and with both days it was 0.96 (0.66–1.38). This was unstable, one of many tests, and does not establish a protective or harmful independent effect.

**Effect modification.** Adding a product of oil density and the labeled group 4 share gave OR 0.985 (0.931–1.042) per joint 10 g and 10 percentage-point increment. With both days it was 0.956 (0.867–1.053). The extra coefficient for 10 g of oil from labeled group 4 foods at fixed total oil was 0.864 (0.704–1.060) and 0.756 (0.570–1.004). Almost all of the residual oil came from uncertain foods. These results cannot establish whether a food matrix changes the causal effect of oil.

**Statistical choices.** Survey-weighted logistic regression adjusts for age, age squared, sex, education level, income-to-poverty ratio with a missing indicator, current and former smoking, BMI, reported diabetes, previous coronary disease, infarction or stroke, and daily energy. Some variables could mediate effects of long-term diet. The full adjustment can remove part of a total association. A separate model substitutes dietary 18:2 per 5 g per 2,000 kcal. Total 18:2 includes other food sources. Estimated associations use a near-zero ridge penalty of 0.000001, weights normalized to mean one and an unpenalized intercept. Standard errors linearize the weighted scores, cluster by masked PSU within survey stratum and use normal 1.96 bounds. These approximate intervals omit exposure uncertainty and multiple-testing adjustment. The sample is restricted, with no recalibration of weights for missingness or linkage exclusions.

## 4. Did the additional information improve prediction?

The model fit 2005–08 (5,627 people, 134 heart deaths) and predicted 2009–10 (3,391 people, 66 heart deaths). Each prediction used only earlier-cycle outcomes in fitting. Follow-up calendar windows overlap. These are different participants from the same survey. Group-level associations refit on the full sample or later cycle are separate descriptive analyses.

| Held-out forecast | ROC AUC | Brier error × 1,000 |
|---|---:|---:|
| Background factors | 0.7913 | 14.570 |
| Add oil | 0.7921 | 14.565 |
| Add processing to background | 0.7919 | 14.592 |
| Oil and processing | 0.7927 | 14.587 |
| Also add their interaction | 0.7889 | 14.607 |
| Processing and components without oil | 0.7845 | 14.690 |
| Full model including oil | 0.7852 | 14.687 |
| Also distinguish oil from labeled group 4 foods | 0.7870 | 14.729 |

Lower Brier error is better. Adding oil to background factors reduced error by 0.0058 per 1,000 (paired SE 0.0072). Adding it to the component model reduced error by 0.0027 (SE 0.0015), but the corresponding two-recall test increased error by 0.0072 (SE 0.0111). Adding processing and food components to the oil model increased error. No consistent gain emerged. Prediction uses unit ridge for slopes, a separate choice from the association fits. Paired SEs are conditional on training. The design has limited information for all these predictors.

| Exports | Sample | Odds ratios | Prediction errors |
|---|---|---|---|
| One day | [Summary](oil-sample-one.txt) | [Models](oil-odds-one.csv) | [Scores](oil-predictions-one.csv) |
| Same two-day participants, day one | [Summary](oil-sample-matched.txt) | [Models](oil-odds-matched.csv) | [Scores](oil-predictions-matched.csv) |
| Average both days | [Summary](oil-sample-two.txt) | [Models](oil-odds-two.csv) | [Scores](oil-predictions-two.csv) |

## 5. What can independent experiments tell us?

In [Hall et al.](https://pubmed.ncbi.nlm.nih.gov/31105044/) 20 hospitalized participants ate about 508 kcal/day more on the ultra-processed diet. Using that single contrast to forecast two independent randomized crossover trials gave mean absolute error **243.1 kcal/day**, compared with **570.4** for predicting no difference. [Hamano et al.](https://pubmed.ncbi.nlm.nih.gov/39267249/) observed +813.5 kcal/day in nine men. [UPDATE](https://doi.org/10.1038/s41591-025-03842-0) reported +327.3 kcal/day by self-report, and both diets produced weight loss. A [separate texture trial](https://pubmed.ncbi.nlm.nih.gov/41314613/) found 369 kcal/day lower intake on slower-to-eat ultra-processed menus than faster-to-eat ultra-processed menus. The [Lean test](../NutriForm/Validation/ProcessingTrials.lean) keeps that last comparison separate. The trials concern how much people ate. None assigns the same oil in matched foods and measures later heart attacks.

* [Three US prospective cohorts](https://pmc.ncbi.nlm.nih.gov/articles/PMC11403639/) found an adjusted CVD hazard ratio of 1.11 (1.06–1.16) for highest versus lowest total UPF intake. Removing sugary drinks and processed meat from the UPF grouping attenuated it to 1.00 (0.96–1.05). Changing the grouping changes the comparison. It cannot prove those two foods caused all the difference.
* [NutriNet-Santé](https://pubmed.ncbi.nlm.nih.gov/37673430/) reported associations for specific emulsifiers, including cellulose derivatives and some mono- and diglyceride esters. Additive doses were unavailable in this NHANES test. No coefficient was inferred from a recipe name. Sodium and total sugar cannot stand in for every additive, nor can the model recover trans fat, food texture, heating history or a brand's formulation.
* [A pooled cohort analysis](https://pubmed.ncbi.nlm.nih.gov/25161045/) estimated CHD RR 0.91 (0.87–0.96) for replacing 5% of energy from saturated fat with linoleic acid. [Thirty prospective biomarker studies](https://pmc.ncbi.nlm.nih.gov/articles/PMC6582360/) also found lower total CVD risk with higher linoleic acid biomarkers. These observational estimates are compatible with benefit, but neither directly isolates industrial refining.
* [Cochrane's randomized omega-6 review](https://www.cochrane.org/evidence/CD011094_omega-6-fats-prevent-and-treat-heart-and-circulatory-diseases) reported CVD-event RR 0.97 (0.81–1.15), with low certainty. The [Minnesota trial reanalysis](https://www.bmj.com/content/353/bmj.i1246) found no mortality benefit despite lower cholesterol. [Sydney](https://www.bmj.com/content/346/bmj.e8707) found higher coronary mortality in its particular safflower oil and margarine intervention. The broader [saturated-fat reduction review](https://www.cochrane.org/evidence/CD011737_effect-cutting-down-saturated-fat-we-eat-our-risk-heart-disease) addressed different interventions and found fewer combined cardiovascular events. Reviews can include the same trials.
* A reported 17% lower **all-cause** mortality with modeled replacement of 10 g/day butter by plant oils cannot be described as a 17% reduction in cardiovascular mortality. The latter estimate was HR 0.94 (0.86–1.03), and the oil category included olive oil. [Zhang et al., substitution analysis](https://jamanetwork.com/journals/jamainternalmedicine/fullarticle/2831265)

The clearest unresolved comparison is equal-energy replacement of a named fat with a specified oil, using the same food matrix, similar nutrient profiles and measured heating history. Separating that question from adding oil to an existing diet is essential.

## Reproduction

Use the pinned Lean environment with Python 3, requests, pandas and NumPy. SciPy enables the independent regression checks. Inputs remain under the ignored `data/build/oil-context/` directory. The script checks source hashes for the recipe and processing databases, resolves each food plus its modification code and verifies recall energy against reported daily totals. Use `--source DIRECTORY` to point to a local cache.

```sh
lake build
lake test
python3 -B scripts/prepare_oil_context.py
python3 -B scripts/prepare_oil_context.py --two-days
python3 -B scripts/prepare_oil_context.py --matched-day-one
bin=.lake/build/bin/nutriform
$bin diet validate oil-context history
$bin diet validate oil-context trials
$bin diet validate oil-context sample
$bin diet validate oil-context predictions
$bin diet validate oil-context odds
$bin diet validate oil-context odds matched
$bin diet validate oil-context odds two
python3 -B scripts/oil_context_figure.py
python3 -B -m unittest discover -s scripts
```

Both the predictions and sample commands accept `matched` or `two`. The two-day versions use WTDR2D and require two reliable recalls. The primary panel uses WTDRD1. Dietary density for two days is computed from average amounts divided by average energy. The independent audit refits key specifications with BFGS, checks clustered coefficient uncertainty, verifies denominator alignment and recomputes historical averages from annual NCHS data.
