# Continuous glucose around logged meals

See [personal meal comparisons](MEAL_OPTIONS.md) for recipe inputs, timing, physical activity, sleep, processing and the paired ranking test.

See [personal longitudinal forecasts](PERSONAL.md) for multi-parameter updates, replay examples and comparisons against the earlier models.

This panel uses public longitudinal CGM records to estimate how much meal carbohydrate, recent movement, prior sleep, and delivered bolus insulin help describe the two-hour glucose response to a logged meal. Each meal is compared with a meal-free logged window from the same participant. The whole-study folds test whether each available combination of measurements transfers to a different cohort.

## Cohorts and measurements

| Source | Released participants | Glucose | Meals | Movement | Sleep | Bolus |
| --- | ---: | --- | --- | --- | --- | --- |
| CGMacros 1.0.0 | 45 | Dexcom G6 Pro | Logged carbohydrate grams | Fitbit MET estimates | — | — |
| BUT CGM 1.0.0 | 60 | Interstitial CGM | Logged carbohydrate grams | Logged activity intervals | Nightly summaries | — |
| HUPA-UCM 1 | 25 | Published 5-minute CGM series | Logged carbohydrate servings × 10 g | Raw Fitbit steps | Raw Fitbit night summaries | Delivered units |
| AZT1D 1 | 25 | CGM-specific column | Pump-logged carbohydrate grams | — | — | Total delivered bolus units |

CGMacros covers people without diabetes and with prediabetes or type 2 diabetes. The parser reads the carbohydrate estimate directly from the released meal table. The release identifies activity with the MET field in most participant files, with movement availability left missing when that field is absent. [Das et al., CGMacros 1.0.0](https://physionet.org/content/cgmacros/1.0.0/), [data dictionary](https://physionet.org/files/cgmacros/1.0.0/DataDictionary.pdf).

BUT CGM covers predominantly physically active adults. The parser keeps repeated recordings under the same participant and matches each meal within its recording. The glucose values are converted from mmol/L to mg/dL. [Šaclová et al., BUT CGM 1.0.0](https://physionet.org/content/but-cgm/1.0.0/).

HUPA-UCM covers people with type 1 diabetes using pumps and injections. Its authors interpolate the published glucose series to a five-minute grid and zero-fill missing carbohydrate and bolus events. The analysis uses those published fields together with the original Fitbit steps and sleep summaries. [Hidalgo et al., HUPA-UCM 1](https://data.mendeley.com/datasets/3hbcscwz44/1), [data paper](https://pmc.ncbi.nlm.nih.gov/articles/PMC11214197/).

AZT1D covers people with type 1 diabetes using automated insulin delivery. One participant file has a combined CGM/BGM column and is excluded from glucose analysis. Pump modes can reflect pump settings, so this panel uses no movement or sleep measure from AZT1D. [Khamesian et al., AZT1D 1](https://data.mendeley.com/datasets/gk9m674wcx/1), [data paper](https://arxiv.org/abs/2506.14789).

## Matching and calibration

The outcome is the mean CGM level in the two hours after the anchor minus the mean in the preceding 30 minutes. The meal contrast subtracts the same change measured around a comparison anchor. Each of the two pre-anchor 30-minute blocks and the 120-minute follow-up requires at least 75% of the nominal CGM samples and no gap longer than two sampling intervals. Dense exports are summarized in sampling-interval bins when needed.

An eligible meal has no other logged meal from 120 minutes before through just under 120 minutes after its anchor. A comparison uses the exact local clock time on a different day in the same recording and within seven days of the meal. The participant must have a meal logged outside the comparison window on that day. There can be no logged meal during the comparison window. Candidate baseline levels must be within 25 mg/dL and their preceding 30-minute changes within 15 mg/dL. The match minimizes the sum of those two absolute discrepancies divided by their tolerances, breaking ties by time between dates and then earlier timestamp. Comparison anchors within three hours of a previously selected comparison are ineligible.

The movement covariate is the difference of two indicators for at least 10 active minutes in the hour before each anchor. CGMacros uses at least 3 METs, BUT CGM uses logged sports interval overlap, and HUPA-UCM uses a cadence of at least 100 steps per minute. Minute-level sources require at least 54 observed movement minutes. Sleep is the difference in hours of that morning’s recorded sleep, with a wake time no later than the anchor. Insulin is the difference in bolus units logged from 60 minutes before through the anchor. Unavailable paired measurements stay missing.

Lean fits a ridge regression with an unpenalized intercept and fixed penalty of 1 after normalization to mean-one weights. Participants receive equal total weight within each study and studies equal total weight in training. Each enriched model and its baseline use identical complete pairs. The carbohydrate baseline contains the two pre-anchor glucose differences. Baselines for the other channels also include carbohydrate grams. A zero-contrast forecast provides a fixed reference for MAE.

Cohorts with at least 20 eligible complete pairs from five participants enter a whole-study rotation. The complete held-out study is omitted from coefficient fitting. The model using all four channels has eligible complete pairs in HUPA-UCM only. Its three validation folds use disjoint participants within that cohort.

## Reproduce

Run these commands from the repository root with the Lean toolchain active.

```sh
python3 -B scripts/prepare_sensor_panel.py
lake exe nutriform sensor-panel
```

Preparation uses Python 3.11+ and `curl`. First use downloads about 1.4 GB. Source archives, the prepared paired observations, and any local analysis output belong under ignored `data/build/sensor-panel/`. The AZT1D outer archive contains a separate ZIP, so local storage for the cached files can reach about 2.2 GB.

## Held-out results

The matching rules retained **1,445 pairs from 143 participants**. Availability counts refer to pairs with both time windows measured for the channel.

| Cohort | Participants | Pairs | Carbohydrate | Movement | Sleep | Bolus |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| CGMacros | 43 | 226 | 226 | 168 | 0 | 0 |
| BUT CGM | 56 | 300 | 300 | 290 | 189 | 0 |
| HUPA-UCM | 21 | 498 | 498 | 498 | 277 | 498 |
| AZT1D | 23 | 421 | 421 | 0 | 0 | 421 |

Across all matched pairs, the participant-weighted mean contrast was 19.80 mg/dL in CGMacros, 10.97 in BUT CGM, 13.32 in HUPA-UCM, and 16.74 in AZT1D. With the constituent cohorts held out in turn, the additional carbohydrate, movement, and sleep predictors changed MAE by less than 0.5 mg/dL in most folds. Bolus substantially degraded HUPA-UCM transfer from AZT1D under the unfiltered carbohydrate inputs. The full-channel model improved MAE in two of three HUPA-UCM participant folds and worsened it by 7.99 mg/dL in the remaining fold.

| Added feature | Holdout | Participants | Pairs | Zero MAE | Baseline MAE | Enriched MAE | Enriched bias |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Carbohydrate | CGMacros | 43 | 226 | 25.36 | 19.96 | 19.89 | -5.74 |
| Carbohydrate | BUT-CGM | 56 | 300 | 15.91 | 13.29 | 13.15 | 5.68 |
| Carbohydrate | HUPA-UCM | 21 | 498 | 32.91 | 29.02 | 35.49 | 13.65 |
| Carbohydrate | AZT1D | 23 | 421 | 33.37 | 28.81 | 28.83 | -4.66 |
| Activity | CGMacros | 32 | 168 | 26.58 | 19.66 | 19.76 | -9.63 |
| Activity | BUT-CGM | 55 | 290 | 15.91 | 13.06 | 13.06 | 5.18 |
| Activity | HUPA-UCM | 21 | 498 | 32.91 | 36.29 | 36.29 | 13.42 |
| Sleep | BUT-CGM | 53 | 189 | 15.54 | 12.10 | 12.05 | -5.90 |
| Sleep | HUPA-UCM | 20 | 277 | 34.19 | 31.52 | 31.05 | 10.35 |
| Insulin | HUPA-UCM | 21 | 498 | 32.91 | 40.43 | 54.09 | 37.45 |
| Insulin | AZT1D | 23 | 421 | 33.37 | 29.00 | 28.97 | -6.44 |
| All channels | HUPA-UCM participants 1/3 | 7 | 195 | 41.09 | 39.37 | 47.36 | -31.26 |
| All channels | HUPA-UCM participants 2/3 | 7 | 64 | 28.58 | 36.10 | 35.09 | 6.46 |
| All channels | HUPA-UCM participants 3/3 | 6 | 18 | 32.67 | 34.19 | 33.19 | 10.64 |

### Sensitivity to large logged carbohydrate values

Seven matched HUPA-UCM meals and one BUT CGM meal report more than 250 g of carbohydrate. The highest HUPA-UCM value converts to 1,300 g using the published serving convention. The primary models use those values as released. A sensitivity fit excludes the eight pairs from both training and scoring and keeps the remaining participants in their original folds.

For HUPA-UCM as the whole-study holdout, the carbohydrate model’s MAE changed from 28.90 to 29.49 mg/dL relative to its baseline after exclusion. The bolus model’s MAE changed from 30.19 to 32.07 mg/dL relative to the carbohydrate baseline. For the AZT1D holdout the bolus MAE changed from 28.98 to 29.04 mg/dL. The full-channel model improved on its baseline in one of the three internal HUPA-UCM folds under this sensitivity fit.

## Interpretation

These are observational meal contrasts with controls for participant, time of day, and the recent CGM level and trend. Meal logs can miss food, and the movement devices, sleep summaries, treatment regimens, and participant populations differ across studies. Bolus timing and dose respond to food and to the participant’s glucose, so the bolus coefficient combines treatment selection with physiology. The results characterize performance on the available logged data. They support neither causal estimates of a context feature nor clinical dosing decisions.
