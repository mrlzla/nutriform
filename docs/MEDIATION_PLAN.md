# Mediation analysis plan

## Existing evidence

The 94 single-marker paths were already public at `51428f0`. This is a retrospective reanalysis. No results can be promoted to primary after inspection. Include all 94 paths, even those with uncertain timing or poor support. A missing, singular or untestable path stops the screen. Do not select a smaller denominator. Joint fits, ward analyses, clamp windows, subgroup analyses and prediction scores are outside this family and remain descriptive.

At zero residual correlation, test the composite null that the product of the assignment coefficient in the mediator equation and the mediator coefficient in the outcome equation is zero. Use the larger of the two two-sided coefficient p-values ([joint significance test](https://pmc.ncbi.nlm.nih.gov/articles/PMC12459592/)). Use the exact same complete-case design and transformations as the [study registry](../data/curated/studies/mediation-paths.tsv). Use ordinary least-squares t tests with residual degrees of freedom under the linear, independent, homoscedastic Gaussian error model. Also show HC3 standard errors with the same t reference as an approximate sensitivity analysis. Do not treat the product divided by its jackknife SE as normally distributed.

Report Benjamini–Yekutieli adjusted p-values at 5% for all 94 tests. Report Benjamini–Hochberg at 5% for comparison because dependence across shared participants and outcomes may violate its assumptions. [Methods](https://docs.scipy.org/doc/scipy/reference/generated/scipy.stats.false_discovery_control.html). Adjustment cannot repair invalid component tests, unmeasured confounding or post hoc specification. Lead with the tipping correlation, support and missingness diagnostics. Prediction error on excluded trials is separate from inference on an indirect effect.

## Proposed primary family for independent replication

The [three candidates](../data/curated/studies/mediation-replication.tsv) were chosen after seeing existing reports. They represent early energy balance, lipid response and average glucose exposure. This is a repository plan for new data, not a registered trial or a claim of independent confirmation.

Use the first eligible independent randomized parallel trial of carbohydrate restriction versus moderate carbohydrate intake in adults without diabetes, with both time windows, a baseline fasting sample and paired fasting glucose and insulin. Exclude all existing studies, participant overlaps and prior analyses of the new outcomes by this project. Freeze source identity, allocation map, units, visit windows, eligibility and sample-size justification before inspecting outcomes. If these conditions are unmet, report no confirmation.

Use assignment as randomized. Assess day-7 weight change against day-28 log HOMA1-IR change, and day-28 log NEFA change and mean CGM glucose level separately against day-84 log HOMA1-IR change. Use day 22–28 for CGM, requiring at least four valid days, with the valid-day rule frozen before outcomes. Use the same specified baseline covariates and joint tests as above. Report both arms' missing counts and overlap. Require both groups to have at least four complete observations, positive residual degrees of freedom and full rank. That is a computation floor, not adequate statistical power.

Apply Holm family-wise correction at 5% across the three primary tests, assigning p = 1 to unavailable tests. Report all three regardless of direction, with the full sensitivity analysis. Any further prespecified exploratory paths form a separate BY family at 5%. A statistical signal alone cannot identify causal mediation.
