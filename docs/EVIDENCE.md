# Seven health questions and what the evidence can establish

The [claim evaluation layer](CLAIMS.md) adds evidence requirements, cross-study comparisons and an offline explorer of the seven questions.

The [food-based optimizer and validation report](DIET.md) add measured ingredient substitutions, uncertainty ranges and prospective cohort checks. The results are separate from the original 26-record index.

The [composition guide](COMPOSITION.md) covers measured ingredient amounts, vitamin forms, retention factors, fiber and polyphenol sensitivity tests, and matched-sugar comparisons.

See also the [combined sugar and food-processing tests](TRANSFER.md) for fructose, HFCS, orange juice, repeated exercise, sleep debt and recovery. The earlier commands below retain their original scope.

The [Hall necessity test](HALL.md) is a separate argument. This guide covers 26 comparisons from 13 publications or evidence reviews, with multiple endpoints from some studies. Counts of records do not count independent replications. Some reviews may include the same trials. The selected records are a starting set for analysis. They have not undergone independent human review.

Run `lake exe nutriform claims` for the index or `lake exe nutriform claims 1` through `7` for the full comparisons. The commands below omit the `lake exe nutriform` prefix. A check asks whether a **specified quantity is at least the threshold**. The first intervention is compared with the second. A hazard ratio and a risk ratio have different meanings even when both use one as the reference value.

The [Lean findings](../NutriForm/Findings.lean) check the reported directions and positions of intervals relative to zero or one. The interpretations below include scientific judgment and source context beyond those theorems. Confidence intervals are abbreviated CI. No finding amounts to a personalized recommendation.

## 1. Does glucose or fat cause insulin resistance?

**The comparison and measurement method matter.** Higher insulin after eating, a change in fasting HOMA-IR, and reduced glucose uptake under a clamp are different observations. The library separates sugar identity, fat type and the nutrient being displaced.

| ID | Specific comparison | Reported result |
|---|---|---|
| `glucose-fructose` | 80 g/day glucose vs fructose, three weeks each in nine healthy young men | Insulin suppressed liver glucose production by 70.3% vs 59.4% during a clamp. [Aeberli et al.](https://pubmed.ncbi.nlm.nih.gov/22933433/) |
| `kanwu` | Saturated vs monounsaturated fat, three months at equal energy | Insulin sensitivity changed by −10% vs +2%, with a between-diet p-value of 0.05. [KANWU trial](https://pubmed.ncbi.nlm.nih.gov/11317662/) |
| `mufa-carb`, `pufa-carb`, `pufa-sfa` | Replace 5% of energy from carbohydrate with monounsaturated or polyunsaturated fat, or saturated fat with polyunsaturated fat | Estimated HOMA-IR differences were −2.4%, −3.4% and −4.1%, respectively. The review found no significant substitution effect on a separate minimal-model sensitivity index. [Imamura et al., Table 2 and Results](https://journals.plos.org/plosmedicine/article?id=10.1371/journal.pmed.1002087) |

`check pufa-sfa ci 0` tests the published HOMA-IR interval. Its upper limit is −1.6%. A decrease in this surrogate under one substitution does not establish a universal cause. Neither the fructose comparison nor the pooled carbohydrate category directly answers what replacing pure glucose with saturated fat would do for a year at stable weight.

The separate [mechanistic insulin model](INSULIN.md) asks how liver production and peripheral uptake could respond differently to the same surplus. Run `ir paired` for two indistinguishable infusion rates and `ir study` for a check against the [Brøns overfeeding study](https://pmc.ncbi.nlm.nih.gov/articles/PMC2697306/). These simulations are distinct from the dietary contrasts above.

The [matched feeding analysis](FEEDING.md) now checks liver-fat changes and two candidate pathways outside the index. The [Luukkonen trial](https://pmc.ncbi.nlm.nih.gov/articles/PMC7082640/) used mixed sugars, so a response to pure glucose requires another assumption or study. Neither the liver-fat change nor the modeled clamp flux establishes the independent clinical effect of glucose.

[The validation report](VALIDATION.md) tests beverage carbohydrate, glucose and fructose hypotheses against the Matsuda index, including the orange juice versus sucrose pilot. It also distinguishes sleep restriction and movement effects from the dietary contrasts.

## 2. Does saturated fat cause heart problems?

**Reducing saturated fat can reduce combined cardiovascular events. The effect depends on the replacement and outcome.** In a review of randomized trials lasting at least two years, the combined-event risk ratio was 0.83 (95% CI 0.70–0.98). The cardiovascular mortality ratio was 0.95 (0.80–1.12). The first interval excludes one and the second includes it. This is not a demonstration of zero mortality effect. [Cochrane review, main results](https://www.cochrane.org/evidence/CD011737_effect-cutting-down-saturated-fat-we-eat-our-risk-heart-disease)

A later risk-stratified review found a nonfatal myocardial infarction risk ratio of 0.75 (0.58–0.99) in the polyunsaturated-fat replacement subgroup. Absolute benefit depends on baseline risk. Interpret the subgroup separately from the overall result. [Risk-stratified review](https://pubmed.ncbi.nlm.nih.gov/41397264/)

Try `check cv-events ci 1`, `check cv-death ci 1` and `check mi-pufa ci 1`. The last comparison specifically names the alternative fat. None compares every food containing saturated fat.

## 3. How much sun, and what about SPF?

**Minutes alone cannot specify ultraviolet exposure.** Try `uv 2 1` and `uv 2 3`. The [UV model](../NutriForm/UV.lean) integrates erythemally weighted irradiance on a reference surface. For constant UV Index U over m minutes, the model gives $1.5Um$ J/m². Equal time at index 3 delivers triple the modeled dose at index 1. This is a physical conversion, with no safety cutoff. It does not account for clothing, exposed area, skin response, shade or sunscreen use. [WHO and WMO UV Index guide, Annex C](https://iris.who.int/bitstream/handle/10665/42459/9241590076.pdf#page=25)

- `scc-count` and `scc-first` come from one randomized study of daily SPF 15+ use at specified sites in Australia. Squamous-cell tumour incidence had a rate ratio of 0.61 (0.46–0.81). Counting people with a first new squamous-cell carcinoma gave 0.88 (0.50–1.56). The endpoint changes the interpretation. [Nambour trial](https://pubmed.ncbi.nlm.nih.gov/10475183/)
- `sun-d` concerns a separate trial. Routine SPF 50+ use on forecast UV-index ≥3 days produced a smaller rise in serum 25(OH)D than discretionary use, a between-group difference of −5.2 nmol/L (−7.2 to −3.2). This biomarker gives no direct estimate of the net clinical tradeoff. [Sun-D trial](https://pubmed.ncbi.nlm.nih.gov/40927943/)

UVB contributes to vitamin D production and excessive UV exposure harms skin and eyes. Visible daylight and UV require separate models. WHO recommends protection at UV index 3 or higher, including shade, clothing and broad-spectrum SPF 30+ sunscreen on exposed skin. SPF is not a multiplier for time in the sun. These are public-health recommendations, separate from the model. [WHO health effects](https://www.who.int/news-room/questions-and-answers/item/radiation-the-known-health-effects-of-ultraviolet-radiation), [UV Index](https://www.who.int/news-room/questions-and-answers/item/radiation-the-ultraviolet-%28uv%29-index), [protection guidance](https://www.who.int/news-room/questions-and-answers/item/radiation-protecting-against-skin-cancer)

## 4. Is meat good or bad?

**Specify the meat, the replacement and the endpoint.** In US male health professionals, replacing one daily serving of total, processed or unprocessed red meat with nuts, legumes or soy was associated with coronary heart disease hazard ratios of 0.86, 0.83 and 0.87. The IDs are `meat-total`, `meat-processed` and `meat-unprocessed`. These are adjusted associations in a single cohort. `check meat-total randomized 1` returns an evidence-design error. [Al-Shaar et al.](https://www.bmj.com/content/371/bmj.m4141)

In a randomized feeding study, the displayed LDL concentrations after four weeks were higher with red and white meat than with nonmeat protein in both saturated-fat strata. The differences were 0.18 and 0.15 mmol/L in the high stratum and 0.13 and 0.16 mmol/L in the low stratum. Try `red-high`, `white-high`, `red-low` and `white-low`. A biomarker result cannot supply a missing event estimate. [Bergeron et al., Table 3](https://pmc.ncbi.nlm.nih.gov/articles/PMC6599736/)

Cancer is a separate question. IARC considers the evidence that processed meat causes colorectal cancer sufficient. This hazard assessment is additional context outside the current formal coronary and lipid comparisons. [IARC assessment](https://www.iarc.who.int/wp-content/uploads/2018/11/Monographs-QA_Vol114.pdf)

## 5. What about plant-based diets?

**The exact diets matter.** In 22 pairs of identical twins, a healthy vegan diet compared with a healthy omnivorous diet produced a greater mean LDL reduction of 13.9 mg/dL and a greater mean weight reduction of 1.9 kg over eight weeks. The signed contrasts are negative in `twins-ldl` and `twins-weight`. The study does not separate every component of the diet or establish lifelong clinical outcomes. [Landry et al.](https://pubmed.ncbi.nlm.nih.gov/38032644/)

`check twins-ldl bound 0 13` and `check twins-ldl bound 0 13.9` illustrate how the assumed total discrepancy changes the sign guarantee. Neither bound comes from the paper. Nutrient adequacy requires a separate intake model. In particular, a vegan diet needs a reliable vitamin B12 source from fortified foods or supplements. [NIH Office of Dietary Supplements](https://ods.od.nih.gov/HealthInformation/ODS_Frequently_Asked_Questions/)

## 6. Which macro split is optimal?

**There is no objective-independent optimum in the model.** The [macro proofs](../NutriForm/MacroProofs.lean) show that every positive energy target admits distinct nonnegative macro splits and that different priorities can produce different unique choices from the same feasible menu. `macros` is a mathematical example, with synthetic inputs unrelated to a person's caloric requirements.

For weight loss, `pounds-protein`, `pounds-fat` and `pounds-carb` use two-year results from the same four-arm trial. The assigned high vs lower protein targets yielded 3.6 vs 3.0 kg lost, high vs lower fat 3.3 vs 3.3 kg, and lowest vs highest carbohydrate 3.4 vs 2.9 kg. None of these comparisons was statistically significant. Assigned and achieved intake differed. [POUNDS LOST](https://pubmed.ncbi.nlm.nih.gov/19246357/), [adherence analysis](https://pubmed.ncbi.nlm.nih.gov/22258266/)

`dietfits` uses **weight change** instead of positive kilograms lost. Healthy low-fat minus healthy low-carbohydrate was +0.7 kg (−0.2 to +1.6) at 12 months. A confidence interval spanning zero cannot prove equivalence. Weight loss alone cannot optimize strength, nutrient adequacy and long-term disease outcomes. [DIETFITS](https://pubmed.ncbi.nlm.nih.gov/29466592/)

## 7. Is keto sound?

**There are measurable tradeoffs in the studied population.** Keto-Med compared a well-formulated ketogenic diet with Mediterranean-plus for 12 weeks each in adults with prediabetes or type 2 diabetes. The primary analysis of 33 completers found no significant between-diet difference in HbA1c. Triglycerides changed by −16% vs −5%, while LDL changed by +10% vs −5%. The correction clarified the figure axis without changing the data. [Trial](https://pubmed.ncbi.nlm.nih.gov/35641199/), [published correction](https://doi.org/10.1093/ajcn/nqac279)

`check keto-tg point 0` and `check keto-ldl point 0` check the two contrasts of −11 and +15 percentage points. [OutcomeTradeoff.lean](../NutriForm/OutcomeTradeoff.lean) proves that neither arm wins on both displayed endpoints if lower is preferred. For positive weights, the ketogenic-minus-comparator score is

$$
15w_{\mathrm{LDL}}-11w_{\mathrm{TG}}.
$$

Run `keto 1 2` and `keto 1 1` to change the weights on LDL and triglycerides. Add the absolute error budgets in percentage points with `keto 1 2 1 3`. The resulting interval reaches zero.

Keto ranks lower if $11w_{\mathrm{TG}}>15w_{\mathrm{LDL}}$. The ranking reverses if the inequality reverses. For independent absolute discrepancy bounds on the displayed contrasts, strict preference is robust exactly when the absolute score gap exceeds the sum of weighted bounds. That ranking is conditional on the score. The trial does not determine the weights or long-term cardiovascular safety.

## Adding a stronger claim

Add the exact study scope in [Library.lean](../NutriForm/Library.lean), then state the desired conclusion and any bridge in Lean. Include the source locator, a test with an inappropriate comparator or time horizon, and either a witness or an example where the conclusion fails. [Questions.lean](../NutriForm/Questions.lean) gives one unmatched comparison per topic. Those examples demonstrate what the selected library lacks. They are not claims that no relevant study exists anywhere.
