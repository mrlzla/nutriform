# Sunflower oil, processing and the saturated-fat question

[Extraction, refining, storage and heat transfer tests](OIL_PROCESSING.md) · [Omega-6 and omega-3 interactions](OMEGA_RESPONSE.md)

See [seed oils, food processing and heart disease](OIL_CONTEXT.md) for historical US trends, linked mortality analyses and food processing trials.

Additional endpoints are documented in [Heated-oil chemistry](OXIDATION.md) and [food-matrix validation](VASCULAR.md).

**The original menu search favored sunflower oil because it minimized saturated fat while maximizing protein and fiber.** It had one sunflower entry, for a linoleic-rich oil. There was no test of refining, repeated frying, or heart attacks in that ranking. Adding a high-oleic entry changes which menus reach the frontier. This sensitivity to small differences in the food table is a reason to interpret the frontier as a composition comparison.

## What changes during processing?

Cultivar, refining, hydrogenation and cooking history are separate attributes. A bottle can be high-oleic and refined at the same time. A generic name cannot establish extraction conditions or frying history.

| Question | Observed result | What the engine does |
|---|---|---|
| Which sunflower oil? | Per 25 g, USDA linoleic oil contains about 4.88 g MUFA and 16.43 g PUFA. High-oleic has 20.93 g and 0.95 g respectively. Saturated fat is similar at 2.58 and 2.47 g. | Uses separate USDA records `us171025` and `us172338`. |
| Industrial refining | In one six-stage process the major fatty-acid proportions showed no significant differences. Total tocopherols fell 8.51% and total phytosterols 19.53%. | Stores the measured crude and refined samples separately. No second adjustment to measured retail records. |
| Repeated frying | In a sunflower/palm-olein blend, total polar compounds increased from 7.2% to 23.8%. | Reports the experimental conditions and measurements. No conversion to disease probability. |
| Partial hydrogenation | This process can introduce industrial trans fat. A three-fat-class model has no separate trans-fat coefficient. | Keeps the USDA partially hydrogenated record `us172328` distinct. Refuses the LDL swap for it and for foods labeled partially hydrogenated. The composition search still displays such foods if explicitly supplied. |

The local [USDA source guide](../data/foods/README.md) describes the database. [Rhazi et al., Tables 1 and 3](https://pmc.ncbi.nlm.nih.gov/articles/PMC8839766/) reported 764.82 to 699.67 mg/kg total tocopherols and 274.78 to 221.12 mg/100 g total phytosterols. For a common 25 g serving these correspond to 19.12 versus 17.49 mg and 68.70 versus 55.28 mg. Total tocopherols differ from an assay of alpha-tocopherol alone. Crude oil in this process is not a consumer cold-pressed product. [Different refining methods](https://academic.oup.com/ijfst/article/36/7/737/7912717) also produced different tocopherol losses. The human studies reviewed here do not isolate refining of the same sunflower cultivar as a cause of higher LDL or cardiovascular events.

[Sunflower frying experiments](https://pubmed.ncbi.nlm.nih.gov/22980810/) found less formation of degradation products with less unsaturated, lower-linoleic oils under the tested conditions. In a [randomized acute crossover](https://doi.org/10.1002/lipd.70052), the test blend contained 44% high-oleic sunflower oil, 26% conventional sunflower oil and 30% palm olein. It was heated to 180 °C repeatedly over ten days. The trial in 19 men found no detectable difference in vascular responses over four hours. That endpoint cannot establish safety over years. For routine cooking the American Heart Association advises avoiding oil that smokes and avoiding reuse of cooking oil. [Cooking guidance](https://www.heart.org/en/healthy-living/healthy-eating/eat-smart/fats/healthy-cooking-oils), [WHO on trans fat](https://www.who.int/news-room/fact-sheets/detail/trans-fat).

## Cholesterol and cardiovascular events

- **Human oil comparison.** A [controlled feeding study](https://pubmed.ncbi.nlm.nih.gov/2333839/) observed lower LDL-C and apoB-100 with diets based on high-oleic sunflower or corn oil compared with butter. It did not randomize the refining method. A [two-year coconut versus sunflower trial](https://pmc.ncbi.nlm.nih.gov/articles/PMC4990731/) found no significant between-group differences in the measured outcomes. All 200 completers with stable coronary disease took statins, and only two people per group underwent revascularization. That is limited evidence for a claim of equal long-term risk.
- **Food structure.** [Brassard et al.](https://doi.org/10.3945/ajcn.116.150300) reported mean LDL-C of 3.19 mmol/L with cheese versus 3.30 with butter despite very similar saturated-fat shares of 12.6% and 12.4% of energy. Calcium and other attributes also differed. An [independent dairy experiment](https://pubmed.ncbi.nlm.nih.gov/30107488/) found lower LDL-C when dairy fat was delivered in the intact cheese matrix than when its components were provided separately. The [fat-class predictor](CHOLESTEROL.md) cannot resolve such differences.
- **Traditional diets.** In [Pukapuka and Tokelau](https://www.sciencedirect.com/science/article/pii/S0002916523430390), investigators reported uncommon vascular disease in both populations and higher serum cholesterol in Tokelau. They reported 63% of energy from coconut in Tokelau. That percentage describes the food source, not the percentage of energy from saturated fatty acids. The comparison cannot tell us what would have happened if the same population had replaced part of the coconut fat with unsaturated fat. Separately, an [autopsy study of 50 Maasai men](https://academic.oup.com/aje/article-abstract/95/1/26/167903) found extensive aortic disease and coronary intimal thickening despite relatively few complicated lesions. Recorded events and plaque burden can tell different stories.
- **Modern cohorts.** In [PURE](https://pubmed.ncbi.nlm.nih.gov/28864332/), saturated fat was not significantly associated with myocardial infarction or cardiovascular mortality. An association across participants' habitual diets does not estimate a controlled exchange of one specified fat for another. The [2024 KETO imaging comparison](https://pubmed.ncbi.nlm.nih.gov/39372369/) reported similar plaque burden in selected people following ketogenic diets and matched controls. This was a cross-sectional comparison of plaque, with no randomized saturated-fat substitution. The separate [longitudinal KETO-CTA paper was retracted](https://www.jacc.org/doi/10.1016/j.jacadv.2026.102824) and is excluded here.
- **Trial evidence.** A [risk-stratified review of 17 randomized trials](https://pubmed.ncbi.nlm.nih.gov/41397264/) found small estimated absolute effects over five years at low initial risk and potentially larger effects at high risk. The nonfatal MI estimate for replacing saturated fat with PUFA was RR 0.75 (95% CI 0.58–0.99), a subgroup result. A [Cochrane review](https://www.cochrane.org/evidence/CD011737_effect-cutting-down-saturated-fat-we-eat-our-risk-heart-disease) distinguished combined cardiovascular events from cardiovascular mortality. The [Minnesota Coronary Experiment reanalysis](https://www.bmj.com/content/353/bmj.i1246) found a fall in serum cholesterol without a demonstrated mortality benefit in the corn-oil intervention. None of those findings quantifies the risk from a particular bottle of sunflower oil.

Low absolute risk is compatible with a relative effect. For illustration, a hypothetical 20% relative decrease changes a five-year risk of 1% to 0.8%, or 2 fewer events per 1,000. At a starting risk of 10%, the same relative change gives 20 fewer per 1,000. The starting risks and relative effect here are illustrative. Evidence from [LDL-lowering drug trials](https://pubmed.ncbi.nlm.nih.gov/22607822/) supports the relevance of LDL lowering to vascular events. Applying that drug-trial effect directly to a modeled food swap would require further assumptions.

## Reproduce

```sh
bin=.lake/build/bin/nutriform
$bin diet oils 25
$bin diet cholesterol
$bin diet compare beef-rice-butter beef-rice-sunflower 2000 3
$bin diet compare beef-rice-butter beef-rice-high-oleic 2000 3
$bin diet validate folds
```

`diet oils` scales measured composition to the supplied grams. `diet cholesterol` shows the excluded diets, the effect of rotating cohorts, an achieved-dose sensitivity and the dairy limitation. The menu search does not simulate oxidation from a label or use a frying history. No single score ranks oils by net health.
