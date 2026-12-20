# Evidence reliability analysis plan

This retrospective test uses the [existing fixed split](CLAIMS.md) at `f5aafa7`. Estimates and past scores are public. This plan records choices before computing the new benchmark. It is not a prospective replication.

## Questions and evidence

Inventory all 53 claim records. Preserve source, design, cohort, outcome, interval availability and family. Repeated reports from one cohort do not count as independent replications. A review, observational result, alternate endpoint or paper-level discrepancy cannot be silently promoted to an experimental calibration datum. Missing information stays unknown. No source receives a probability of scientific misconduct.

The 11 comparisons contain 13 calibration cohorts and 14 excluded cohorts. Freeze those assignments. Study rotations are a secondary check reusing the same 27 observations. Report mean absolute error per family in its own units, plus counts of strict improvements against no change, the raw source average and the existing cautious method. Also compare against the zero-contamination version of the new method to separate the log transform from robustness. No pooling of unlike units. Do not select defaults on these scores.

## Training and stress scenarios

Use differences around zero and natural log ratios around zero. Give the latent common effect a zero-centred normal prior. Give each source a normal residual of the same scale, or five times that scale with probability p. Sum over membership assignments. Report posterior mean on the working scale, its SD and wide-component membership. Exponentiate the fitted log effect for ratio comparisons. These summaries depend on a working model. The sparse records do not identify a study-error rate or separate sampling error from heterogeneity.

Use reference scales of 0.25 log units, 10 percentage points, 10 mg/dL (0.259 mmol/L) and 2 kg. These are round stress-test settings, independent of the excluded observations. Repeat at half and double scale. They are not study-specific standard errors. At p = 0, 5%, 10%, 15% and 20%:

* Fit to unchanged training observations and predict each excluded cohort. Score rotations separately.
* On the fixed split also stress the calibration inputs, keeping excluded observations unchanged. Independently reverse each training contrast with probability p, or in a separate experiment add a positive or negative displacement of five reference scales with total probability p. Average test loss over all assignments, using the same contaminated inputs for each method. The injected displacement stays fixed when changing the assumed fitting scale.
* After scoring, examine direction alone across all cohorts in each family. Enumerate independent comparator reversals at each p. A tie is a loss of strict majority. Also report removal of one cohort and the smallest adversarial flip count that breaks the original majority.

## Interpreting survival

For this report a narrow endpoint direction **passes** at a given p only when the original fixed forecast and every excluded point estimate agree in direction, deleting any one cohort preserves the strict majority, and at least 90% of reversal probability retains that majority. This is a chosen sensitivity threshold. Show raw probabilities alongside it. The threshold is neither a confidence level nor a clinical decision rule. Report disagreement and lack of comparable data explicitly. Directional stability cannot establish a causal mechanism, precise effect, treatment benefit, universal diet choice or safety. No broad answer inherits a label from a surrogate endpoint.
