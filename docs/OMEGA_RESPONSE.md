# Does omega-6 exposure change omega-3 status?

[Omega-6, EPA and cardiovascular events](OMEGA_CVD.md) · [Download the coronary evidence explorer](https://raw.githubusercontent.com/mrlzla/nutriform/main/docs/omega-heart.html)

**Higher linoleic acid (LA, omega-6) coincided with lower circulating EPA in three interventions holding plant omega-3 intake approximately constant.** This agreement supports a testable biochemical pattern. The studies do not establish an optimal intake ratio, a conversion rate or a change in cardiovascular risk.

[Model and folds](../NutriForm/Validation/OmegaResponse.lean) · [Paired inputs](../data/curated/studies/omega-response.tsv) · [Training error stress](omega-refits.csv) · [Six-mechanism report](MECHANISM_TESTS.md)

## A controlled test outside the fit

In [Sergeant et al.](https://pmc.ncbi.nlm.nih.gov/articles/PMC13259401/) 80 people entered the intervention and 52 completed it. Diets targeted 2.5% versus 10% of energy from LA for 12 weeks, both with about 1% from alpha-linolenic acid (ALA, plant omega-3). The table shows high divided by low LA. The [supplement, Tables S4–S5](https://pmc-oa-opendata.s3.amazonaws.com/PMC13259401.1/nutrients-18-01814-s001.zip) gives adjusted geometric mean ratios. The trial contributed no calibration observations.

| Week 12 plasma result | Observed ratio (95% interval) | ALA-only | LA and ALA | Plus interaction | Ratio-only |
|---|---:|---:|---:|---:|---:|
| EPA | 0.70 (0.56–0.87) | 1.000 | 0.648 | 0.652 | 0.672 |
| DHA | 0.90 (0.80–1.02) | 1.000 | 0.925 | 0.927 | 1.028 |

The EPA decrease was about 30%. The DHA interval includes no difference. For this test the reference values of one in the input file normalize observed ratios. They are not concentrations. Calibration studies measured fatty acid shares of plasma phospholipids. Transfers to plasma concentration and erythrocyte composition are separate experiments. The diets also exchanged different oil compositions.

**Why is the interaction contrast so small?** The ALA feature is centered at 1% of energy. At that dose its product with the LA feature is exactly zero in both arms. Different fitted main effects explain the small change between models. A trial at one ALA level cannot identify how the LA effect varies with ALA. An independent factorial study randomizing both would be more informative.

## Calibration and omitted studies

[Wood et al., Table 1](https://pmc.ncbi.nlm.nih.gov/articles/PMC9406118/) is the common extraction source. We use 10 contrasts from eight plasma phospholipid studies with two readable diet compositions and endpoint summaries. Repeated comparisons within a study share its weight and are always excluded together. Fit the log of the ratio of final reported EPA or DHA percentages. This uses endpoint means as printed, without baseline adjustment. Individual records, covariance and common exposure durations are unavailable.

| Model | EPA mean absolute log error | DHA mean absolute log error |
|---|---:|---:|
| ALA only | 0.223 | **0.107** |
| Dietary ALA/LA ratio only | **0.212** | 0.115 |
| Saturable competition | 0.218 | 0.120 |
| Separate LA and ALA effects | 0.242 | 0.137 |
| Separate effects plus their product | 0.226 | 0.150 |

The interaction lowered EPA error in six of eight exclusions, a 6.7% reduction against the additive model. Its DHA error increased in seven. The simpler dietary ratio did better for EPA on this small panel. It supplies neither an ideal ratio nor evidence that all pairs of intakes with that ratio are equivalent.

For each arm with ALA a and LA l in percent of energy, use x = log((0.5+a)/1.5) and z = log((3+l)/8). The additive design takes differences of x and z. The interaction also takes the difference of xz. The precursor model uses x only. The ratio model uses log(a/l). The competition model uses log(a/(1+a+l/6)). This last function encodes saturation and competition as a hypothesis. The constants are scale choices. We fit coefficients separately per endpoint using ridge 0.1 and QR on the augmented design. No intervention target is used to set a coefficient in its own fold.

The eight source studies are [Colombo](https://pubmed.ncbi.nlm.nih.gov/16240844/), [Finnegan](https://pubmed.ncbi.nlm.nih.gov/12663273/), [Goyens](https://pubmed.ncbi.nlm.nih.gov/16317123/), [Li](https://pubmed.ncbi.nlm.nih.gov/10232625/), [Mantzioris](https://pubmed.ncbi.nlm.nih.gov/7910999/), [Raatz](https://pubmed.ncbi.nlm.nih.gov/11160538/), [Valsta](https://pubmed.ncbi.nlm.nih.gov/8730609/) and [Wallace](https://pubmed.ncbi.nlm.nih.gov/12720588/). Use the larger Goyens report once and the plasma row for Mantzioris. Two additional red-cell tests use [Kontogianni](https://pubmed.ncbi.nlm.nih.gov/23347535/) and the older group from [Wensing](https://pubmed.ncbi.nlm.nih.gov/10655965/). The latter's 0.01% ALA comparator is an extreme input. Both red-cell EPA forecasts improved under the interaction, with only two tests. The DHA forecasts worsened.

## Changing the calibration observations

The [independent replay](../scripts/mechanism_audit.py) reverses the response signs of whole source studies, keeping dose labels fixed to simulate misassigned outcomes. It enumerates all 256 masks, refits all models and keeps each test observation unaltered. Percentages describe the probability of **lower mean error** across the eight plasma phospholipid omissions. This differs from counting study wins with frozen forecasts in the [outcome-only test](mechanism-stress.csv).

| Probability per study | Additive EPA error | Interaction EPA error | Interaction improves across folds |
|---|---:|---:|---:|
| 0% | 0.2422 | 0.2260 | 100% |
| 5% | 0.2572 | 0.2486 | 78.51% |
| 10% | 0.2761 | 0.2729 | 63.14% |
| 15% | 0.2983 | 0.2988 | 52.70% |
| 20% | 0.3234 | 0.3263 | 46.14% |

The error advantage vanishes in expectation by 15%. The model stays experimental. At 20%, the three fixed-ALA directional observations retain a strict majority 89.60% of the time. This uses the higher-LA Goyens contrast, [Liou's crossover](https://pubmed.ncbi.nlm.nih.gov/17374659/) and Sergeant. Liou contributes only an EPA sign. Its reported ALA levels were 1.0% and 1.1%. We do not count a second paper on the same exposure as an independent replication.

## Marine omega-3, tissue incorporation and lipid mediators

**Preformed EPA and DHA are a different exposure.** Calibrate log red-cell response per gram of achieved EPA+DHA difference from the [chronic headache trial](https://pmc.ncbi.nlm.nih.gov/articles/PMC4091836/), Tables 3 and 4. At 12 weeks the medians were 1482 vs 76 mg/day with both arms low in LA. EPA fractions were 1.42 vs 0.59 and DHA 6.79 vs 3.92. Transfer to [Ramsden's migraine trial](https://www.bmj.com/content/374/bmj.n1448), [Tables S8 and S10](https://pmc-oa-opendata.s3.amazonaws.com/PMC8244542.1/ramc061407.ww.pdf). Use the 2,000 kcal equivalent for the latter and assume the log response transfers from 12 to 16 weeks. This is a coarse dietary exposure model.

| Median at 16 weeks | Control | Higher marine omega-3 | Higher marine omega-3 plus lower LA |
|---|---:|---:|---:|
| LA, % energy | 6.8 | 7.1 | 3.2 |
| EPA+DHA, mg per 2,000 kcal | 80 | 1,484 | 1,341 |
| Red-cell EPA, % | 0.44 | 0.84 | 0.84 |
| Red-cell DHA, % | 3.4 | 5.5 | 5.0 |

The red-cell EPA medians matched between the high-marine arms despite different LA. The adjusted EPA comparison had p = 0.98. That is compatible with a different response when consuming preformed EPA. This single protocol does not demonstrate a protective interaction.

* The [Liou crossover](https://pubmed.ncbi.nlm.nih.gov/17374659/) reported arachidonic acid (ARA) to EPA ratios of 20.7 vs 12.9 at 10.5 vs 3.8% energy LA. Fit the log ratio change per LA percentage point. It predicts 1.70 for Sergeant's high vs low ARA/EPA contrast, observed 1.39. Assuming proportional transfer to the stimulated 5-HETE/5-HEPE ratio also predicts 1.70, observed 1.53. The product transfer is an assumption. ARA alone had ratio 0.95 (0.87–1.04). A rising ratio can reflect a falling denominator.
* In [chronic headache, Table 3](https://pmc.ncbi.nlm.nih.gov/articles/PMC3850757/), final plasma 17-HDHA medians of 173.7 and 72.6 pg/mL give a log response per log red-cell DHA ratio. In [post-traumatic headache, Tables 3–4](https://pmc.ncbi.nlm.nih.gov/articles/PMC12413749/) a measured red-cell DHA contrast of 5.3 vs 4.7 predicts a 17-HDHA ratio of 1.21, far below 0.19/0.066 = 2.88. The paper describes low-value imputation. This is conditional on measured DHA and uses ratios of medians.
* These assays do not measure clinical inflammation, cardiovascular events or conversion flux. There is only one held-out trial for each mediator. None passes a replication rule.

For opt-in verification use `python3 -B scripts/replay_omega_sources.py` on a host with `pdftotext`. The script checks pinned XML and supplement bytes, the paired composition inputs and selected external fields. Use `--offline` after caching. A replay verifies extraction against those tables. It cannot verify all underlying trial measurements.
