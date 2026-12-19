# Prior-day context for a similar meal

This analysis asks whether prior-night sleep and previous-day activity improve a two-hour glucose forecast anchored to the same person's most recent comparable meal. The outcome is mean interstitial glucose from 0 to 120 minutes after a logged meal, minus the mean over the 30 minutes before it, in mg/dL. The baseline uses information available at the candidate meal and the completed earlier glucose response. The public cohorts are free-living. The previous meals can be similar in carbohydrate and timing while differing in recipe, fat, protein, and preparation.

## What the public cohorts measured

| Study | Prior-night sleep | Previous-day activity |
| --- | --- | --- |
| BUT-CGM | Sleep start, end and duration from mixed devices; own 1–5 quality rating on a daily questionnaire | Union of recorded sports intervals within the prior calendar date, with zero when the survey reports no sport and there is no recorded session |
| HUPA-UCM | Fitbit main sleep start, end, sleep duration and device efficiency | Fitbit minutes at 100 or more steps per minute with simultaneous pulse and step observations |
| CGMacros | Unavailable | Fitbit minutes at 3 METs or more with simultaneous pulse and MET observations |

BUT-CGM largely sampled healthy, physically active people. HUPA-UCM sampled people with type 1 diabetes. CGMacros sampled adults without diabetes and with prediabetes or type 2 diabetes. The prior day runs from midnight to midnight on the displayed local timeline. HUPA-UCM and CGMacros require 720 valid overlapping pulse and activity minutes in that day. Brno activity counts recorded sport, while the other two measures can include incidental movement and miss exercise modes that do not cross their device threshold. For Brno, a short activity total under 30 minutes requires accompanying confirmation of sport in the daily questionnaire. Across all three, measured active minutes can undercount actual minutes. [BUT CGM release](https://physionet.org/content/but-cgm/1.0.0/), [HUPA-UCM release](https://data.mendeley.com/datasets/3hbcscwz44/1), [CGMacros release](https://physionet.org/content/cgmacros/1.0.0/), [CGMacros data dictionary](https://physionet.org/files/cgmacros/1.0.0/DataDictionary.pdf).

Main sleep must end on the meal date and before or at the anchor. Sleep continuity is sleep minutes divided by the elapsed start-to-end sleep interval. In BUT-CGM, 861 of 913 eligible meals with overnight measurements had continuity recorded or calculated as exactly 1. This limits the amount of sleep-quality information available from that field. In the separate HUPA-UCM test, `fitbit-sleep-efficiency` uses the Fitbit export's own 0–100 efficiency field. BUT-CGM's `sleep-quality-rating` uses the actual questionnaire response. The public survey gives a date without the time of submission. Its quality-rating folds measure retrospective association, with unknown availability at the meal. Missing values remain missing. [BUT CGM source documentation](https://physionet.org/content/but-cgm/1.0.0/), [HUPA-UCM data paper](https://pmc.ncbi.nlm.nih.gov/articles/PMC11214197/).

The `sleep-midpoint-timing` model adds sine and cosine of meal time relative to the midpoint of the completed overnight sleep episode. Local meal clock time, sleep duration and sleep continuity are already in its baseline. The midpoint is a behavioral timing measure. The `measured-circadian-phase` scenario uses time from a documented dim-light melatonin onset (DLMO). All three releases lack the required melatonin measurements, so their phase fields are empty.

## Controlled human evidence

- Morris et al. used two controlled crossover protocols in 14 adults, with identical test meals within each participant and dim-light melatonin sampling. Two-hour plasma glucose AUC was 12% higher in the biological evening than in the biological morning overall, with 17% on the first test day and 7% on the third. Circadian misalignment increased it by 6% independently. These group-level plasma AUC contrasts describe the lab conditions and supply no coefficient for the local CGM forecast. [Morris et al., 2015](https://pmc.ncbi.nlm.nih.gov/articles/PMC4418873/).
- In a secondary analysis of the PREDICT dietary intervention, higher actigraphic sleep efficiency was associated with lower two-hour post-breakfast incremental glucose AUC across standardized meals in 953 adults. The sleep measurements were observational and the at-home participant records require permission. In a separate within-person experiment in 11 adults, two nights of experimentally fragmented sleep lowered insulin sensitivity measured by IV glucose challenge. [Tsereteli et al., 2021](https://doi.org/10.1007/s00125-021-05608-y), [Stamatakis and Punjabi, 2010](https://pubmed.ncbi.nlm.nih.gov/19542260/).
- In randomized order, 11 sedentary young adults did 45 minutes of moderate exercise around 17 hours before a standardized mixed meal, around 30 minutes before it, or completed the no-exercise condition. The previous-day condition showed no statistically significant change in glucose AUC from control. In a separate study of ten strength-trained men, resistance exercise 14 hours before a carbohydrate-rich meal reduced the peak and first-hour incremental AUC, with no significant change in the full two-hour incremental AUC. The exercise protocol, population and endpoint matter when interpreting those group results. [Short et al., 2012](https://pmc.ncbi.nlm.nih.gov/articles/PMC3362122/), [Andersen and Høstmark, 2007](https://pubmed.ncbi.nlm.nih.gov/17530971/).

## Rolling comparisons and study holdouts

Python reuses the established CGM window coverage checks and restricts the analysis to anchors with more than 0 and up to 250 g of logged carbohydrate and no adjacent logged meal within the preceding or following two hours. Within each recording, Lean finds the most recent prior meal with the same participant, complete exposure and outcome, and a different calendar date within 14 days. The two meals must be within 90 minutes by cyclic clock time, 15 g carbohydrate, 25 mg/dL pre-meal mean glucose and 15 mg/dL pre-meal trend. The earlier post-meal window must have ended before the new anchor. The following two-hour isolation rule is an eligibility check on evaluation outcomes. Future diary events supply no model inputs.

The participant's last comparable response is a simple forecast. The calibrated baseline predicts the deviation from that forecast using differences in pre-meal glucose, glucose trend, carbohydrate and cyclic clock time. It also uses the last comparable response to allow shrinkage toward the training mean. All sleep baselines include the sleep-duration difference. The timing baseline also includes the difference in continuity. The candidate then adds the chosen context difference, using `log(1 + minutes/30)` for activity. Each pair of models uses the same eligible observations and the same fixed ridge penalty of 1 after normalization to mean-one weights. Studies receive equal total training weight, and participants receive equal total weight within each study. Each holdout's MAE equally weights participants. The CSV's paired standard error comes from differences in participant MAE.

For activity, continuity and sleep timing, each fold omits the entire study in the holdout from fitting. The native Fitbit efficiency and subjective rating are available in one study each. They use three disjoint participant folds with the earlier completed meals of held-out participants available as rolling references. The folds use the public studies for coefficient fitting and compare the two models against the same person-specific history. Available features and all validation scores are observational. For HUPA-UCM, observed glucose also reflects insulin delivery. These models do not adjust for dosing choices.

## Reproduce the aggregate validation

From the repository root with the Lean toolchain active:

```sh
python3 -B scripts/prepare_prior_day.py
lake exe nutriform personal prior-day
```

The preparer downloads the pinned HUPA-UCM and CGMacros archives and the BUT CGM files on first use, then reuses available sensor-panel caches. The intermediate records go to ignored `data/build/sensor-panel/prior-day.tsv`. The default command writes aggregate CSV. The preparation retains 4,013 isolated meals before reference matching, 1,044 from BUT-CGM, 1,183 from CGMacros and 1,786 from HUPA-UCM.

## Held-out results

| Context | Holdout | People | Pairs | Earlier meal MAE | Calibrated baseline MAE | With context MAE | Change ± SE |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| sleep-continuity | BUT-CGM | 47 | 231 | 10.29 | 13.40 | 13.40 | -0.006 ± 0.408 |
| sleep-continuity | HUPA-UCM | 19 | 605 | 35.06 | 28.66 | 29.01 | +0.347 ± 0.340 |
| sleep-midpoint-timing | BUT-CGM | 47 | 231 | 10.29 | 13.40 | 13.34 | -0.056 ± 0.279 |
| sleep-midpoint-timing | HUPA-UCM | 19 | 605 | 35.06 | 29.01 | 28.70 | -0.307 ± 0.288 |
| fitbit-sleep-efficiency | HUPA-UCM 1/3 | 7 | 165 | 30.09 | 25.79 | 26.47 | +0.683 ± 0.694 |
| fitbit-sleep-efficiency | HUPA-UCM 2/3 | 6 | 46 | 37.43 | 30.71 | 30.57 | -0.138 ± 0.843 |
| fitbit-sleep-efficiency | HUPA-UCM 3/3 | 6 | 394 | 38.48 | 29.62 | 29.16 | -0.461 ± 0.861 |
| sleep-quality-rating | BUT-CGM 1/3 | 15 | 74 | 9.08 | 8.13 | 8.27 | +0.147 ± 0.106 |
| sleep-quality-rating | BUT-CGM 2/3 | 15 | 55 | 10.98 | 8.93 | 9.39 | +0.464 ± 0.233 |
| sleep-quality-rating | BUT-CGM 3/3 | 15 | 58 | 11.65 | 8.93 | 8.96 | +0.031 ± 0.026 |
| previous-day-activity | BUT-CGM | 50 | 201 | 10.97 | 13.49 | 13.43 | -0.058 ± 0.116 |
| previous-day-activity | CGMacros | 33 | 335 | 21.55 | 19.49 | 19.49 | +0.001 ± 0.021 |
| previous-day-activity | HUPA-UCM | 18 | 741 | 36.64 | 31.51 | 31.62 | +0.109 ± 0.071 |

All errors and paired changes are in mg/dL. Sleep midpoint added 0.06 and 0.31 mg/dL of improvement over the calibrated baseline, with the larger gain about one participant-level standard error. BUT-CGM had lower error from simply reusing the earlier comparable response in the whole-study folds. Fitbit sleep efficiency had mixed results on new participants, and the subjective quality rating increased error in all three BUT-CGM participant folds. Previous-day activity changed whole-study MAE by −0.058 to +0.109 mg/dL. These results provide little evidence that any of the context adjustments consistently improve individual meal forecasts.

## Estimate a candidate with your own earlier observation

Use the following TSV layout with tabs between fields. The example uses simulated inputs and the HUPA-UCM calibration for Fitbit efficiency.

```tsv
study	person	session	elapsed	clock	pre	trend	carbs	observed	sleep_hours	continuity	sleep_midpoint_minutes_ago	fitbit_efficiency	sleep_rating	active_prior_day_minutes	dim_light_melatonin_onset_minutes_ago
HUPA-UCM	1	1	480	480	110	2	42	25	7.5	0.94	270	93	NA	23	NA
HUPA-UCM	1	1	1920	480	115	4	44	NA	6.5	0.86	230	85	NA	36	NA
```

```sh
lake exe nutriform personal prior-day scenario fitbit-sleep-efficiency examples/synthetic-prior-day.tsv
```

Use one common local timeline, with `elapsed` counted in minutes from a local midnight, and `clock` as minutes after the meal date's midnight. `pre` is the latest 30-minute mean CGM level in mg/dL, and `trend` is its difference from the preceding 30-minute mean. `carbs` is in grams. For previous meals, `observed` is the two-hour mean change from `pre`. For the single candidate, enter `NA`. If several earlier rows qualify, the command uses the most recent comparable row. Use `NA` for unavailable measurements. For the public-calibrated commands, `study` selects a reference cohort and determines which public calibration was used. `person` and `session` only link the candidate to its earlier rows. These IDs can be arbitrary positive integers shared by the supplied rows.

Choose `sleep-continuity`, `sleep-midpoint-timing`, `fitbit-sleep-efficiency`, `sleep-quality-rating`, or `previous-day-activity` with exposures measured in the corresponding units above. The command prints the earlier meal's change, the calibrated baseline, the context-adjusted change and the latter converted to a two-hour mean glucose level using the candidate's `pre`. In the single-study case, the scenario is for a new person and fits the entire public study with the matching instrument. The held-out participant folds report the internal validation of that setting.

For `measured-circadian-phase`, enter `dim_light_melatonin_onset_minutes_ago` as elapsed minutes from the actual measured onset to each meal, from 0 up to 1,440. Supply at least 12 qualifying earlier paired comparisons in the same recording, from your own completed meal observations. This local fit uses the supplied history and can run without the public archive. Its clock-time-adjusted coefficient uses differences in the sine and cosine of the observed DLMO-relative times. The public validation offers no estimate of its accuracy.
