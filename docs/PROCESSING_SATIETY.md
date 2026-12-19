# Food form, satiety and subsequent intake

The [participant-level validation report](FEEDING_PANEL.md) tests personal measurements and prediction intervals across separate feeding and exercise trials.

See the [six adaptation models and their excluded-study results](ADAPTIVE_PROCESSING.md) for the next set of tests.

Food can affect how much people eat before they stop (**satiation**), how full they feel between meals (**subjective satiety**), when they start eating again, and how much they eat at that meal. These outcomes can diverge. In a fruit crossover, a solid-fruit first course reduced intake of the immediate entrée more than a juice first course, while time until the next eating occasion was similar. [Houchins et al., 2013, Table 2](https://pmc.ncbi.nlm.nih.gov/articles/PMC3582731/)

## What changed in feeding trials

| Food or preparation | Time and measured outcome | What the comparison can tell us |
|---|---|---|
| Apple segments, applesauce, apple juice | At a lunch served 15 minutes after the preload was served, the entrée averaged 709, 800 and 890 kcal, respectively, versus 1,024 without a preload. Juice with added pectin averaged 866 kcal. Including the preload, apple segments reduced total lunch energy by 187 kcal. | Preloads matched weight, nearly matched calories, and had controlled eating time. Applesauce and pectin-enriched juice contained the same measured fiber as apple segments. Chewing, structure, and expected fullness could each contribute. [Flood-Obbagy & Rolls, 2009, Tables 1 and 3](https://pmc.ncbi.nlm.nih.gov/articles/PMC2664987/) |
| Whole apple, purée and juice by MRI | Gastric half-emptying took 65, 41 and 38 minutes, respectively. Fullness and satiety ratings integrated over 270 minutes were higher for whole apple than juice. | Gastric emptying provides a measured time scale. It measures the stomach contents and differs from the duration of a behavioral effect. [Krishnasamy et al., 2020, Figure 4](https://pubmed.ncbi.nlm.nih.gov/32805050/) |
| Vegetable soup and lower-energy-density salad | Four forms of vegetable soup reduced total lunch intake with the entrée served 15 minutes after soup was served. Low-density salads reduced total lunch intake by 7% and 12% for 150 g and 300 g, respectively. High-density versions raised it by 8% and 17%. | Water incorporated into a food can make a first course substantial for its energy content. Blending chicken, vegetables and water into soup also slowed the loss of gastric volume and reduced reported hunger versus serving identical components separately over a three-hour observation. [Flood & Rolls, 2007](https://pmc.ncbi.nlm.nih.gov/articles/PMC2128765/), [Rolls et al., 2004](https://pubmed.ncbi.nlm.nih.gov/15389416/), [Marciani et al., 2012](https://pubmed.ncbi.nlm.nih.gov/22649258/) |
| Drinking yogurt, banana and crackers | After 60 minutes, 111 kcal snacks displaced 112 kcal for fiber-enriched drinking yogurt, 107 for regular drinking yogurt, 82 for banana, and 69 for crackers, versus water. | The drinkable foods had the largest mean displacements in this trial. Differences in composition and form went together, and the trial did not detect differences in satiating capacity between the four foods. [Almiron-Roig et al., 2009](https://doi.org/10.1111/j.1365-277X.2009.00978.x) |
| Protein-rich yogurt and whey drinks | At equal snack energy, 14 g protein yogurt delayed dinner by about 30 minutes and reduced dinner intake by about 100 kcal versus chocolate. In a separate equal-energy yogurt comparison, 5 versus 14 g protein produced similar appetite, timing and dinner intake. In a timed beverage trial, whey displaced more lunch energy than maltodextrin on average across 30, 60 and 120 minutes. | Protein can affect subsequent eating, with effects depending on dose, food and comparator. Yogurt versus chocolate also changes texture, fat and energy density. The whey trial found a difference in meal intake without a corresponding whey advantage in appetite ratings. [Ortinau et al., 2014](https://pubmed.ncbi.nlm.nih.gov/25266206/), [Ortinau et al., 2013](https://pmc.ncbi.nlm.nih.gov/articles/PMC3684523/), [Chungchunlam et al., 2012](https://pubmed.ncbi.nlm.nih.gov/22634189/) |
| Beans and peas, compared with veal and pork | Lunch eaten three hours after a bean-and-pea breakfast was 12% smaller in energy than after a meat breakfast matched for energy and protein. | The legume meal contained more fiber and differed in other ingredients and palatability. The measured effect describes the meals as served. [Kristensen et al., 2016, Figure 2](https://pmc.ncbi.nlm.nih.gov/articles/PMC5073301/) |
| Hydrated instant oatmeal versus ready-to-eat oat cereal | At the same breakfast energy, oatmeal increased fullness at two, three and four hours and reduced lunch intake by 85 kcal at four hours. | The oatmeal generated higher viscosity in simulated digestion. It also supplied more protein and β-glucan and less sugar, so the trial estimates the effect of replacing the breakfast. [Rebello et al., 2016, Table 2 and Figures 1 and 2](https://pmc.ncbi.nlm.nih.gov/articles/PMC4674378/) |
| Boiled potato, white bread and croissant | Over two hours, 240 kcal portions scored 323, 100 and 47, respectively, on a subjective satiety index referenced to white bread. | Serving weight varied with food, and ratings capture the specific preparation and portion. [Holt et al., 1995](https://pubmed.ncbi.nlm.nih.gov/7498104/) |

Timing depends on the food and the endpoint. With equal-energy cola and cookies, lunch intake was lower at 20 minutes than at two hours, and the trial found no intake difference by form. Comparing fat-rich and carbohydrate-rich yogurts, compensation was most precise at 30 minutes and became less precise at 90 and 180 minutes. Those comparisons support testing multiple time points rather than assigning a food-independent duration. [Almiron-Roig et al., 2004](https://pubmed.ncbi.nlm.nih.gov/15327915/), [Rolls et al., 1991](https://pubmed.ncbi.nlm.nih.gov/2012246/)

## Calibration and excluded studies

The modeled endpoint is **entrée kcal displaced**, calculated as control entrée energy minus intervention entrée energy. For a fixed preload with energy `E`, the net change in preload-plus-entrée energy is `E − displacement`. For example, 100 kcal of salad displaced 123 kcal of pasta on average in the Williams trial, a net difference of 23 kcal. The total difference was statistically inconclusive. The model uses assigned preload kcal and form as inputs. [Williams et al., online 2013, print 2014, Table 2](https://pmc.ncbi.nlm.nih.gov/articles/PMC3874079/)

The original soup calibration estimates 262.75 kcal of entrée displacement for a 150.5 kcal soup portion, or 1.746 kcal per preload kcal. The form model learns separate acute coefficients from the apple trial at its 15-minute serving interval. The ratios are 315/128 for solid, 224/128 for purée, and (158 + 134)/(123 + 125) for the two juice arms pooled. The soup coefficient represents mixed soup. Solid fruit and salad share the solid coefficient in the first-course test. [Flood & Rolls, 2007, Tables 2 and 3](https://pmc.ncbi.nlm.nih.gov/articles/PMC2128765/), [Flood-Obbagy & Rolls, 2009, Tables 1 and 3](https://pmc.ncbi.nlm.nih.gov/articles/PMC2664987/)

The time model scales the form prediction by the modeled gastric fraction still present at the test meal divided by the fraction at 15 minutes. At delay `t ≥ 15` and half-time `h`, the multiplier is `(h² + 15²)/(h² + t²)`. This reuses the gastric delivery curve in NutriForm with apple MRI half-times of 65, 41 and 38 minutes. The bounds vary each half-time by its reported standard error of 3.3, 2.8 and 2.9 minutes, respectively. The ranges measure sensitivity to that parameter choice. The procedure assumes a curve shape, treats nominal serving and post-consumption clocks alike for transfer, and reuses apple half-times for other foods such as crackers and whey. [Krishnasamy et al., 2020](https://pubmed.ncbi.nlm.nih.gov/32805050/)

| Excluded study | Comparison | Observed entrée displacement, kcal | Comparator | Model |
|---|---|---:|---:|---:|
| Houchins 2013 | Whole and dried fruit, then entrée | 543 | 698 | 984 |
| Houchins 2013 | Juice, then entrée | 294 | 698 | 471 |
| Williams 2013 | 100 kcal salad at 20 minutes | 123 | 175 | 246 |
| Almiron-Roig 2009 | Fiber-enriched drinking yogurt at 60 minutes | 112 | 131 | 43 |
| Almiron-Roig 2009 | Regular drinking yogurt at 60 minutes | 107 | 131 | 43 |
| Almiron-Roig 2009 | Banana at 60 minutes | 82 | 273 | 155 |
| Almiron-Roig 2009 | Crackers at 60 minutes | 69 | 273 | 155 |
| Chungchunlam 2012 | Maltodextrin at 30, 60 and 120 minutes | 135, 153, 107 | 386 at each time | 275, 128, 41 |
| Chungchunlam 2012 | Whey at 30, 60 and 120 minutes | 154, 206, 208 | 375 at each time | 267, 124, 40 |

The first-course comparator applies the soup coefficient to every preload. The time comparator uses the form-specific predictions at all delays. The separate full-compensation comparator predicts displacement equal to preload kcal. For Houchins, values come from total lunch calories in Table 2, removing the 400 kcal preload and comparing to each intervention period's own baseline. Those baseline visits preceded the preload visits. Snack means come from the article abstract. For Chungchunlam, preload energy comes from thesis Table 3.1 and meal energy from Table 3.5. Each time point uses its matched water condition, and values are converted from kJ with 4.184 kJ per kcal. [Houchins et al., 2013](https://pmc.ncbi.nlm.nih.gov/articles/PMC3582731/), [Williams et al., 2014](https://pmc.ncbi.nlm.nih.gov/articles/PMC3874079/), [Almiron-Roig et al., 2009](https://doi.org/10.1111/j.1365-277X.2009.00978.x), [Chungchunlam, thesis chapter 3](https://mro.massey.ac.nz/server/api/core/bitstreams/81db9da2-3c09-40fd-8ef0-49833e367dde/content)

| Comparison | Test studies | Comparator MAE | Model MAE | Parameter-sensitivity range |
|---|---:|---:|---:|---:|
| Acute form versus soup kcal calibration | 2 | 165.7 kcal | 216.1 kcal | Point estimate |
| Gastric timing versus constant form effect | 2 | 164.7 kcal | 86.1 kcal | 79.1–92.9 kcal |
| Gastric timing versus full compensation | 2 | 90.8 kcal | 86.1 kcal | 79.1–92.9 kcal |

The score gives each study equal weight after averaging its absolute arm errors. Acute form gives the correct ordering for fruit and juice but overpredicts both effects, including an impossible displacement larger than the solid arm's control lunch. The time model reduces error relative to keeping the acute effect constant, with the advantage over full compensation limited to the center of the supplied range. It predicts falling displacement for whey, while the observed whey means rise from 154 to 208 kcal. The reported drink-by-delay interaction was inconclusive. Ratings, subsequent meal timing, and longer-term intake remain distinct outcomes. [Houchins et al., 2013](https://pmc.ncbi.nlm.nih.gov/articles/PMC3582731/), [Chungchunlam et al., 2012](https://pubmed.ncbi.nlm.nih.gov/22634189/)

Build the benchmark and run its embedded checks from the NutriForm root.

```sh
lake build NutriForm.Validation.ProcessingSatiety
```
