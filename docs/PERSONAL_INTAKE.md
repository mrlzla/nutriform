# Can daily forecasts learn an individual's energy intake?

Updating an individual forecast with earlier intake reduced day-ahead calorie error relative to a frozen population model in both NIH feeding trials. It also improved on the mean of a person's earlier intake across both periods. The mean of their earlier intake **within the current diet period** was more accurate in both archives. Hunger and fullness ratings produced little improvement on days when they were available before the forecast.

## Ward experiments

The held-out unit is a whole public trial archive. The processing trial compared ultra-processed and unprocessed diets in 20 adults and provides 560 observed ward days. The ketogenic versus low-fat trial's released roster used here includes 16 adults and 447 observed intake days. Each participant switched diets after day 14. The lack of a washout and the reported diet order effects matter when a prediction uses earlier observations from the other diet. Study identifiers are distinct across archives. [Hall et al. 2019](https://pmc.ncbi.nlm.nih.gov/articles/PMC7946062/) · [Processing trial data](https://osf.io/khqug/) · [Hall et al. 2021](https://www.nature.com/articles/s41591-020-01209-1) · [Macronutrient trial data](https://osf.io/zdwqb/) · [Diet order analysis](https://pmc.ncbi.nlm.nih.gov/articles/PMC11473439/)

The preparation script uses the existing checksum-pinned archive reader. It checks the source roster and reconstructs the calendar from study day and date. It matches rating records by participant, exact date and diet, averaging repeated hunger and fullness assessments dated the same day. One undated rating record in the processing archive is omitted. One missing intake observation in the macronutrient trial remains missing, and its dated rating is still available on later days. The prepared files contain trial-local participant numbers and stay in the ignored build cache. [Preparation script](../scripts/prepare_personal_intake.py)

## Forecast timing

Forecasts target total ad libitum intake for a ward day in kcal/day. Entry resting energy expenditure anchors the population prediction. The individual intercept estimates a person's repeatable intake deviation under these ward conditions. A maintenance expenditure estimate would require energy expenditure and changes in body energy stores.

The frozen population models use fixed ridge penalties and person-balanced weights. The entry model uses resting energy expenditure, period and day within period. The food model adds the previous day's intake minus 1.5 times entry resting expenditure, protein and carbohydrate energy shares, fiber per 1,000 kcal, and energy density computed as kcal divided by mass after excluding the archive's recorded `EDWater`. The rating model adds hunger and fullness from the latest rating date in the previous three days within the current period. The food and rating terms have availability indicators. The predictor uses the previous menu as experienced by the participant through recorded consumption. It uses no realized composition from the day being forecast.

The personal model starts from the frozen source coefficients. After each held-out participant's intake is recorded, it adds that day's lagged features and residual to a ridge regression specific to that participant. The ridge penalties are 5 for the intercept and 20 for lagged-feature coefficients on the documented feature scale. A simpler offset model updates the intercept alone. The calendar and personal state advance chronologically. At the diet switch, the model clears the within-period running mean and the lagged diet and rating inputs. The learned personal coefficients carry over. The running-person mean uses all earlier measured days. The within-period mean uses earlier measured days in the current diet period and falls back to the running-person mean at the switch. With zero intake history both means use the frozen entry model. [Lean implementation and timing guards](../NutriForm/Validation/PersonalIntake.lean)

## Whole-study exclusions

All models in each row forecast the same days. MAEs average across days within a participant, then across participants. The primary rows include days with at least one earlier observed intake. The source population fit uses both diet periods in the opposite archive, including for the first-period-only sensitivity analysis.

| Excluded trial and evaluation window | People / days | Frozen with ratings | Running person | Running period | Online offset | Online food | Online food and ratings |
|---|---:|---:|---:|---:|---:|---:|---:|
| Ketogenic vs low-fat, updated | 16 / 431 | 524.43 | 423.00 | **313.84** | 414.17 | 365.46 | 367.55 |
| Ultra-processed vs unprocessed, updated | 20 / 540 | 389.36 | 410.58 | **333.50** | 376.65 | 368.02 | 368.38 |
| Ketogenic vs low-fat, first period after day 1 | 16 / 208 | 421.51 | **305.27** | **305.27** | 324.69 | 319.14 | 321.21 |
| Ultra-processed vs unprocessed, first period after day 1 | 20 / 260 | 365.67 | **315.93** | **315.93** | 354.56 | 349.30 | 350.14 |

Across both periods the online model with ratings improved on the frozen model by 156.88 kcal/day (paired SE 31.66) in the ketogenic vs low-fat trial and 20.98 (SE 6.84) in the processing trial. It improved on the running-person mean for 11 of 16 people and 12 of 20 people respectively. Average gains versus that mean were 55.45 (SE 26.16) and 42.20 (SE 23.70). During the first period, the running-person mean and running-period mean coincide and outperform the online models. The standard errors describe within-fold variation in participant loss differences. They condition on the source trial fits.

On the 120 macronutrient-trial days with recent prior ratings, adding ratings to the online food model changed MAE from 306.08 to 304.14 kcal/day. On the 154 matching processing-trial days it changed from 393.43 to 395.15. The paired SEs were 4.40 and 2.44 respectively. The two short trials provide sparse rating histories, primarily late in each diet period, and limited evidence for person-specific appetite effects.

## Reproduce

From the repository root with Lean, pandas and requests available, run the following.

```sh
python3 -B scripts/prepare_personal_intake.py
lake build NutriForm.Validation.PersonalIntake
lake exe nutriform personal intake > data/build/feeding/personal-intake.csv
```

The CSV includes participant and day counts, the frozen entry and frozen food models, paired standard errors, and sensitivity rows for the switch day and availability of earlier rating history. It contains aggregate scores only.
