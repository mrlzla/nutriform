# Incident type 2 diabetes

For the [paired peak-plus-AUC experiment](LONGITUDINAL.md), the excluded walking study had no new diabetes-range two-hour readings. The estimates below come from separate cohorts with incident diagnoses and a one-hour glucose marker.

Glucose at one hour during an oral glucose tolerance test (OGTT) predicted
7–8-year incidence in two prospective cohorts. The published analyses do not
establish whether a measured glucose peak adds predictive information at the
same glucose exposure AUC.

## San Antonio calibration and Botnia validation

Both studies measured glucose at 0, 30, 60 and 120 minutes during the baseline
75 g OGTT and assessed new type 2 diabetes at repeat testing after 7–8 years.
The benchmark uses participants with normal glucose tolerance at baseline and
fits empirical event probabilities in the original San Antonio study's two
groups around its published 155 mg/dL cutoff. The constant comparator uses
the overall San Antonio risk of 65/1,301 (5.00%). Both forecasts are frozen
before scoring. The threshold is defined by a timed plasma measurement. A
sampled or continuous maximum, or a peak above the premeal baseline, is a
different exposure. [San Antonio Heart Study](https://pmc.ncbi.nlm.nih.gov/articles/PMC2494641/)
· [Botnia Study](https://pmc.ncbi.nlm.nih.gov/articles/PMC2628694/)

| 1-h glucose stratum | San Antonio events / participants | Frozen risk | Botnia events / participants | Botnia risk |
| --- | ---: | ---: | ---: | ---: |
| Below 155 mg/dL | 32 / 1,084 | 2.95% | 12 / 934 | 1.28% |
| Above 155 mg/dL | 33 / 217 | 15.21% | 15 / 176 | 8.52% |
| All normal-tolerance participants | 65 / 1,301 | 5.00% pooled | 27 / 1,110 | 2.43% |

San Antonio event counts come from Figure 1. Denominators use Table 1's
normal-tolerance total of 1,301 and 217 participants above threshold, yielding
1,084 in the remaining group. This convention reconciles inconsistent counts
and percentages within the publication. Botnia counts are from Figure 1A.
The benchmark uses the published groups, so exact tie handling at 155 mg/dL
cannot be reconstructed from their aggregate results. [San Antonio Table 1 and Figure 1](https://pmc.ncbi.nlm.nih.gov/articles/PMC2494641/)
· [Botnia Figure 1A](https://pmc.ncbi.nlm.nih.gov/articles/PMC2628694/)

On Botnia, the threshold forecast averaged 4.90% against 2.43% observed and
overpredicted in both strata. Its Brier score was 0.02398, compared with
0.02439 for the frozen pooled forecast, a descriptive improvement of 0.00041
(1.7% relative). The Brier score is the mean squared error for individual
binary outcomes and is computable exactly from the two fixed forecasts and
the aggregate event counts. This retrospective benchmark uses 27 held-out
events and provides no confidence interval for the score difference. It
shows transport of the risk ordering and weaker transport of absolute risk.
The two samples differ in recruitment and population, and the subgroup
results apply to people with normal glucose tolerance at baseline.

## What the published AUC comparisons show

In the full Botnia cohort (2,442 participants, 124 incident cases), the
reported AUROC was 0.795 for 1-h plasma glucose and 0.770 for the 0–120 minute
incremental glucose AUC. The former and latter are two separate predictor
inputs. AUROC measures how well each input ranks subsequent cases and
noncases. Glucose iAUC measures cumulative glucose excursion during the
challenge. Botnia published comparisons of fasting-based models with and
without one-hour glucose, but it did not report adding peak or one-hour
glucose to a model already containing glucose iAUC. The group counts for
the held-out transfer contain no glucose iAUC, so the transfer cannot
measure incremental performance over glucose exposure. [Botnia Table 2](https://pmc.ncbi.nlm.nih.gov/articles/PMC2628694/)

The PREVIEW post-hoc analysis used a direct sampled maximum from glucose at
0, 30, 60, 90 and 120 minutes. It modeled prediabetes remission after a
weight-loss and lifestyle intervention, a distinct outcome from new type 2
diabetes. For 1-year remission among 1,187 participants, the adjusted risk
ratio per 1 mmol/L higher maximum was 0.94 (95% CI 0.87–1.01). Maximum
glucose excursion gave 0.94 (0.88–1.00, nominal P = 0.064). Adding maximum
glucose to the conventional model gave an internally validated ΔAUROC of
0.002 (95% CI −0.006 to 0.003, P = 0.489). PREVIEW adjusted for fasting and
2-h glucose, HbA1c and baseline covariates, and evaluated 2-h glucose AUC and
maximum glucose as individual additions. It published neither a joint
peak-plus-AUC fit nor an excluded-study validation for these estimates.
[Zhu et al., PREVIEW, Tables 3 and 4](https://link.springer.com/article/10.1186/s12933-026-03186-0)
