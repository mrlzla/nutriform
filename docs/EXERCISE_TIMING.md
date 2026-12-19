# Post-meal walking and two-hour CGM mean

`nutriform personal exercise` reports how well published trial effects transfer to another trial. The best-performing model scaled the estimated change with the inactive mean CGM glucose. It had a leave-one-study-out mean absolute error of **4.84 mg/dL** across two study folds and three walking-versus-inactive contrasts. Including the tested terms for start time and duration increased this error. The study means provide limited evidence for an acute walking scenario and insufficient evidence to rank schedules or estimate a person's individual treatment effect.

## Run a scenario

```sh
lake exe nutriform personal exercise
lake exe nutriform personal exercise 120 30 20
```

The second command takes a matched no-walk mean of **120 mg/dL**, a start **30 minutes after the first bite**, and one **20-minute walk**. It returns **111.77 mg/dL** for the estimated two-hour mean, a change of **−8.23 mg/dL**. The domain is a single light-to-moderate walk of 20–30 minutes, starting within 0–40 minutes of the first bite, and a matched reference between 101.43 and 160.34 mg/dL. That reference is the mean of your CGM readings during the first two hours after an otherwise comparable meal without the walk. It can come from repeated comparable meals. Peak glucose, fasting readings, plasma and finger-stick glucose, and incremental AUC are different endpoints. The scenario transfers a fitted 6.86% average reduction throughout its input range. Start time and duration define the supported range and yield the same estimate within it.

## Evidence input

| Study and comparison | Participants | Start (min) | Duration (min) | Comparator CGM mean (mmol/L) | Walk CGM mean (mmol/L) |
| --- | ---: | ---: | ---: | ---: | ---: |
| Solomon, inactive versus walking immediately after the drink | 16 | ≈5 | 30 | 5.63 | 5.16 |
| Solomon, inactive versus walking 30 minutes after the drink | Same 16 | ≈35 | 30 | 5.63 | 5.61 |
| Li, inactive versus walking 30 minutes after first bite | 29 | 30 | 20 | 8.90 | 8.20 |
| Li, walking at 30 versus 60 minutes after dinner | 15 | 30 → 60 | 30 | 7.80 | 7.60 |

- Solomon et al. studied self-paced brisk walking after a 500-kcal meal-replacement drink. The walking cohort contained 16 adults. The paper describes a ten-minute time allowance to finish the drink, so 5 and 35 minutes are midpoints of the start-time ranges from first sip. The endpoint is the paper's two-hour mean. Figure 3b was read from the full-size 1772 × 1357 image. On the vertical scale, 4.0 and 7.5 mmol/L align at rows 1248.5 and 964. Control, immediate and delayed bar strokes center at rows 1116, 1154.5 and 1118. Linear mapping and rounding to 0.01 mmol/L give the three displayed inputs. [Solomon et al., methods and Figure 3b](https://link.springer.com/article/10.1007/s00424-019-02300-4)
- The first Li et al. crossover studied 20 minutes of treadmill walking at 40% of heart rate reserve after a standardized dinner in adults with type 2 diabetes who used diet or oral medication. Table 3 supplies the two-hour CGM means. [Li et al., Medical Science Monitor, Table 3](https://pmc.ncbi.nlm.nih.gov/articles/PMC6190726/)
- The second Li et al. crossover compared the same 30-minute treadmill dose at two start times in adults with type 2 diabetes. The published means are 7.8 and 7.6 mmol/L (paired test p = 0.54). The two Li reports share authors and institution, so the timing check is predicted with only the Solomon study available for fitting. [Li et al., Journal of Southern Medical University, Table 4](https://www.j-smu.com/fileup/1673-4254/HTML/2018101165.html)

## Study-level prediction checks

The response is the active arm mean minus its matched inactive arm mean, multiplied by 18.0156 to convert mmol/L to mg/dL. Each candidate fits one coefficient through the origin by least squares on the training contrasts. The zero-effect candidate has no fitted coefficient. Within a study each arm contributes equally, and each study contributes equally across arms. Each fold removes all contrasts from its held-out study before fitting the candidate. The headline error averages the absolute errors within each held-out study, then averages the two studies. The full CSV gives the observed and predicted difference for every held-out contrast.

| Candidate | Feature multiplied by the fitted coefficient | Study-weighted MAE (mg/dL) |
| --- | --- | ---: |
| No effect | 0 | 8.51 |
| Fixed change | 1 | 8.20 |
| Reference-scaled | Inactive mean | **4.84** |
| Duration | Duration / 30 | 12.09 |
| Start and duration | Duration / 30 × window fraction | 13.13 |
| Reference and duration | Inactive mean × duration / 30 | 7.76 |
| Reference, start and duration | Inactive mean × duration / 30 × window fraction | 8.42 |

The window fraction is `max(0, 1 − start / 120)`. It tests a simple decline in effect for later starts using the time left in the measurement window. The separate timing check compares the predictions for +60 and +30 minutes for the same bout. The observed difference was **−3.60 mg/dL**, the flat model predicted **0.00 mg/dL**, and the models with the window fraction predicted **+1.47** and **+2.04 mg/dL**. The reference-scaled timing model uses the earlier active mean as the shared reference scale for the two predictions because the timing study had two active arms. The +60-minute row checks extrapolation and sits outside the delivered scenario range. [Li et al., timing trial](https://www.j-smu.com/fileup/1673-4254/HTML/2018101165.html)

The same two exercise-versus-inactive folds were used to compare candidates and select the scenario model. The selected model's error is therefore exploratory. Study population, breakfast or dinner, food texture, and glucose reference differ together in the two fitted studies. The apparent benefit of using the reference level may reflect these differences. Individual uncertainty and confidence in using timing to optimize walking would require repeated paired personal trials or more independent study data. Continuous walking throughout a workday and repeated interval walks after multiple meals have different exposure patterns from the single walks here. [SED-ACT trial](https://doi.org/10.1111/dom.15732), [Andersen et al., gestational diabetes crossover](https://doi.org/10.1016/j.ajogmf.2021.100440)
