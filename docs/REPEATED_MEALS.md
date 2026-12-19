# How predictable is the same meal on a different day?

See [repeat challenge parameter estimates](HIERARCHY.md#standardized-repeat-challenges) for a comparison of partial pooling and the original fitted forecast.

[Download the offline explorer](https://raw.githubusercontent.com/mrlzla/nutriform/main/docs/repeated.html) · [Held-out scores](challenge-repeats.csv) · [Synthetic paired example](../examples/paired-meals.tsv)

**An earlier response helped forecast the same breakfast. A single comparison between foods was a weak guide to the next comparison.** Across three excluded studies, the mean absolute error (MAE) of the two-hour mean change fell from 10.56 to 9.29 mg/dL when each study counted equally. Predicting which food would produce the higher response got worse in both studies with usable comparisons. These are exploratory predictions of sensor glucose over two hours. They cannot establish insulin resistance, long-term benefit or individual dietary safety.

## What was measured

We used public participant records from three standardized breakfast protocols. A visit had to have a usable sensor trace. A person had to repeat the same challenge to enter the main analysis. One person could contribute multiple foods.

| Study | Eligible visits | People before pairing | People with repeats | First-to-second pairs |
| --- | ---: | ---: | ---: | ---: |
| Food & You | 4,069 | 955 | 810 | 1,471 |
| Stanford | 136 | 30 | 24 | 48 |
| Duke BIG IDEAs | 30 | 11 | 8 | 8 |
| Total | 4,235 | 996 | 842 | 1,527 |

- **Food & You.** The EPFL release contains processed glucose traces for individual meals. We selected standardized challenges with the expected ingredients and modal carbohydrate, fat and protein totals in grams. The glucose drink had 50, 0, 0. White bread had 53.79, 0.88, 9.35. Bread with butter had 54, 25.57, 9.56. We required logged gaps of at least eight hours before and two hours after, and sensor gaps of at most 20 minutes. The resulting 603 drink, 471 bread and 397 bread-with-butter pairs use our own filters. The protocol often scheduled repeats on consecutive days, limiting comparisons where both first visits precede either repeat. [Study protocol](https://lasy.github.io/files/papers/2023_Heritier_FoodandYou.pdf) · [Pinned repository](https://github.com/digitalepidemiologylab/postprandial-glucose-traits-analyses/tree/104a20706c36a052111c63fe8ec5984d5725df2a) · [Data dictionary](https://github.com/digitalepidemiologylab/postprandial-glucose-traits-analyses/blob/104a20706c36a052111c63fe8ec5984d5725df2a/Data/data_description/README.md)
- **Stanford.** Hall et al. supplied three breakfasts. There were 17 cornflake, 18 peanut butter and bread, and 13 protein bar pairs. In S6 the mealtime is inferred from the protocol window. We retained only traces spanning the full 180 minutes and assigned the meal to 30 minutes after the first time stamp. We averaged duplicate times and rejected nonnumeric values in the evaluation window or gaps over 15 minutes. A shifted meal time would affect both baseline and outcome. [Original paper](https://journals.plos.org/plosbiology/article?id=10.1371/journal.pbio.2005143) · [S6 data](https://doi.org/10.1371/journal.pbio.2005143.s015)
- **Duke.** The study provided alternate-day breakfasts. We used morning food logs from 04:00 to before noon with standardized breakfast or cereal labels and permitted milk entries. We kept 230 and 280 kcal logs separate, required eight hours without another logged meal before and two hours after, and required sensor gaps of at most 10.1 minutes. This small, selected sample is a weak test of generalization. [PhysioNet v1.1.2](https://physionet.org/content/big-ideas-glycemic-wearable/1.1.2/) · [Study report](https://pmc.ncbi.nlm.nih.gov/articles/PMC8172541/)

These were standardized challenges with varying supervision. Logs cannot prove adherence, fasting or identical preparation. Other conditions can change between days. For each trace, Python interpolates without extrapolation onto nine readings every 15 minutes from 0 to 120. It rejects nonfinite, constant or out-of-range source traces. The aligned file replaces source identifiers and dates with local numbers and elapsed minutes. Raw files stay in the ignored build directory.

## Whole-study tests

Lean computes three endpoints relative to the glucose reading at time zero. The primary endpoint is the signed trapezoidal area divided by 120 minutes. Peak is the maximum sampled rise including time zero. Positive iAUC integrates only the part above baseline, splitting each line at a crossing. Sampling every 15 minutes can miss a brief peak. The [free-living analysis](PRIOR_DAY.md) uses a different, 30-minute baseline.

For each food and person the first eligible visit predicts the second, at least 12 hours later. Each held-out study contributes no rows to coefficient estimation. The person's first outcome and both starting glucose readings are available when predicting the repeat.

```text
predicted response = intercept + b × earlier response + c × (new starting glucose − earlier starting glucose)
```

We fit weighted least squares with a ridge penalty of 0.000001 on slopes and weights normalized to mean one. Each source study has equal weight, each person within a study has equal weight, and each person's foods divide that weight. Testing averages losses within person, then across people. The paired standard error (SE) is the sample SD of participant-level MAE gains divided by the square root of the participant count. It conditions on the fitted coefficients and omits uncertainty in selecting studies or fitting the model.

**Two-hour mean change, MAE in mg/dL.** Lower is better. The source mean uses training outcomes. Copy uses the person's earlier response unchanged. The two middle models each refit a single predictor. Gain is copy error minus full-model error.

| Excluded study | Source mean | Copy | Earlier response only | Starting change only | Both | Gain ± SE |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Food & You | 11.39 | 9.63 | 8.85 | 11.39 | 8.33 | 1.30 ± 0.16 |
| Stanford | 16.78 | 12.34 | 11.35 | 16.99 | 12.04 | 0.30 ± 1.39 |
| Duke | 9.25 | 9.72 | 8.10 | 9.44 | 7.49 | 2.24 ± 2.48 |

All three point estimates improved over copying. Only Food & You had a gain clearly larger than its SE. Stanford favored the simpler earlier-response model. Starting glucose also enters the outcome by subtraction, so a fitted association may reflect measurement error and regression toward the mean. It does not identify a physiological effect of changing starting glucose.

Across studies with equal weight, peak MAE fell from 15.82 to 13.84 mg/dL and positive area MAE from 1,107 to 995 mg·min/dL. The first-to-final sensitivity test overlaps the primary sample and changed the Duke mean result from a gain to a small loss (12.36 to 12.59). These results cannot tell us whether peak or area predicts future disease.

### How much does an identical food vary?

In Food & You, mean absolute differences between two visits were 8.56 mg/dL for white bread, 7.85 for bread with butter and 11.12 for glucose. For bread the 90th percentile was 18.82. The [variation table](challenge-noise.csv) also gives the square root of half the mean squared paired difference. This includes drift, sensor noise and any real variation. It omits groups smaller than five. The main CSV reports the weighted training 90th percentile of absolute repeat gaps and the held-out fraction within that gap. This is a descriptive check of the copy rule.

For participants with three visits, we compared copying visit two against averaging the first two, always scoring visit three. In Food & You (135 people, 243 person-food series), mean-change MAE fell from 9.43 to 8.16 mg/dL. In Duke (seven people) it rose from 9.94 to 11.68. Applying coefficients learned on first-to-second pairs from other studies to those averages gave 7.86 and 10.58 respectively. [Third-visit scores](challenge-third.csv)

### Can we rank two foods for one person?

Both first response windows must finish before either repeat begins. We subtract the alphabetically first food from the second. The fit includes reversed signs for both inputs and outcome to enforce zero intercept. Predictions use both repeat starting levels, so this is a comparison conditional on the starts of those visits. It cannot be used to choose between two future meals with unknown starting glucose.

| Excluded study | People | Comparisons | Copy MAE | Fitted MAE | Copy ranking | Fitted ranking |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Food & You | 53 | 78 | 13.95 | 13.74 | 67.6% | 65.1% |
| Stanford | 9 | 13 | 10.67 | 12.93 | 74.1% | 55.6% |

Each study trains on the other. MAE is in mg/dL for differences of mean responses. Ties count as half for ranking. The improvement in the first table did not carry over to ranking.

A separate [within-study comparison](challenge-peers.csv) uses the first and last blocks of one or two observations per food. It compares personal history with the other participants' initial average difference, excluding the target person. Among 61 Food & You participants, bread with butter minus bread averaged −3.21 mg/dL on the later visits. Copying one's own initial difference had MAE 11.94, versus 8.61 using peers and 8.74 assuming zero difference. These participants and visits differ from the primary ranking sample. This result cannot separate butter, calories, visit order or unmeasured conditions.

## Three additional mechanisms

| Question | Validation and decision |
| --- | --- |
| [Does course order matter?](MEAL_SEQUENCE.md) | Published trial means, with each study excluded in turn. Pooled vegetable and protein precedence lowered error against assuming zero change from 42.04 to 3.35 percentage points in three two-hour studies and from 36.16 to 8.21 in four three-hour studies. Separate slopes gave no consistent advantage. In a separate CGM study the three-hour vegetable–protein–carbohydrate estimate was −43.64% versus −20.81% observed. Keep the estimates at trial level. |
| [Does food form predict digestion?](GASTRIC_FOOD.md) | A model calibrated on shakes and apples increased MRI half-emptying error from 10.78 to 18.55 minutes in four excluded studies. It predicted the wrong direction for soup versus separated solids and water. Fourteen paired observations reconstructed from a public figure describe variation in one trial. A general food-form correction is unsupported. |
| [Do sleep and prior exercise help?](PRIOR_DAY.md) | Across 4,013 eligible free-living meals before matching, sleep midpoint reduced MAE by 0.06 and 0.31 mg/dL in two excluded studies. Prior-day activity changed MAE by −0.058 to +0.109. Questionnaire ratings and Fitbit efficiency only had within-study participant tests. Measured circadian phase requires local melatonin data and has no external accuracy estimate. |

These models remain separate because the endpoint, timing and participant coverage differ. None of the public releases used here links every experimental condition to repeated measurements of gastric emptying, circadian phase and glucose in the same participants.

## Run locally

From the repository root with the Lean toolchain installed, the packaged repeat forecast and synthetic example work without downloading participant records.

```sh
lake build nutriform
nf=.lake/build/bin/nutriform
"$nf" personal repeats predict mean 25 100 105
"$nf" personal experiment analyze examples/paired-meals.tsv
"$nf" personal digestion unblended-vs-soup
"$nf" personal sequence 180 c-v+p v-p-c
```

The three forecast inputs are the earlier response, earlier starting glucose and repeat starting glucose. For the example the earlier mean rise was 25 mg/dL and the forecast is 22.95 mg/dL. The packaged model is refitted on all studies after evaluation. Its pooled 90th percentile of absolute repeat gaps is 22.67 mg/dL. This number is a population reference and cannot supply an individual prediction interval. The linear model can extrapolate outside the observed range.

### Personal A/B measurements

Define two conditions and select a single endpoint in advance. Use `mean`, `peak` or `iauc`. Keep the definition of each condition fixed. Record other changes, such as meal timing, sleep and activity, separately. A plan assigns A and B in random order within each pair of days. Keep the generated plan, since running the command again creates a fresh assignment.

```sh
mkdir -p data/build
"$nf" personal experiment plan 6 mean > data/build/my-plan.tsv
# Replace each NA with an absolute glucose reading in mg/dL.
"$nf" personal experiment analyze data/build/my-plan.tsv
```

The file requires 2–100 complete blocks on strictly increasing day numbers with a common endpoint. It rejects missing readings and incomplete blocks. The analysis reports B minus A, within-condition variation, paired mean and median, separate means by order, an exact two-sided sign test conditional on non-ties (tolerance 10⁻⁸) and a central order-statistic interval for the median. Fewer than six pairs cannot give this finite two-sided 95% interval. Six illustrates the command. No power calculation was performed.

The synthetic example gives a median of −6.81 mg/dL, interval [−12.31, 3.63] and sign-test p = 0.21875. Both directions remain plausible. Interpretation requires independent blocks, stable conditions and no important carryover or outcome-dependent omissions. The command cannot verify adherence to the generated plan. Repeated looks, endpoint selection after inspection and correlated errors can invalidate inference. This tool supports research and does not direct medication or dietary changes.

### Reproduce the study analyses

Use Python with NumPy, pandas 2 or later, requests and Pillow. The [challenge preparer](../scripts/prepare_repeated_meals.py) checks file hashes. The [Lean code](../NutriForm/Validation/RepeatMeals.lean) computes the outcomes, matching, calibration and scoring. The Python tests independently reconstruct all 30 held-out fits. The explorer reads only the aggregate files in `docs/`.

```sh
python3 -B scripts/prepare_repeated_meals.py
python3 -B scripts/prepare_prior_day.py
python3 -B scripts/prepare_gastric_food.py
"$nf" personal repeats
"$nf" personal repeats noise
"$nf" personal repeats peers
"$nf" personal repeats third
"$nf" personal repeats calibrate
"$nf" personal sequence
"$nf" personal digestion
"$nf" personal prior-day
"$nf" personal prior-day scenario fitbit-sleep-efficiency examples/synthetic-prior-day.tsv
python3 -B scripts/repeated_report.py
python3 -B -m unittest discover -s scripts -p 'test_repeated_meals.py'
lake test
```

The [sequence export](challenge-sequence.csv), [gastric export](challenge-digestion.txt) and [prior-day export](challenge-prior-day.csv) include unsuccessful comparisons. The earlier [meal options model](MEAL_OPTIONS.md) remains available for free-living meals.
