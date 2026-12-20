# Do lipid changes predict later clamp sensitivity after surgery?

Adding fasting nonesterified fatty acid (NEFA) and insulin changes reduced held-out clamp M error for the 12-to-24-week interval and increased it for 24 to 52 weeks. The adjusted association of NEFA change with later clamp M reversed direction across those intervals. Muscle lipid forecasts also changed direction in a much smaller sample.

## Held-out forecasts

Gancheva et al. measured whole-body insulin sensitivity by hyperinsulinemic–euglycemic clamp before metabolic surgery and 2, 12, 24 and 52 weeks afterward. Figure 1 source data supplied 102 three-visit windows across 40 participants with three positive M values. The fasting marker panel used serum NEFA and insulin. The muscle panel used membrane DAG 18:1/18:1 and lipid-droplet ceramide 18:0. The main analysis omitted windows with either earlier M at or below 0.01, which removed one baseline value of 0.001 from the first window. The available-case samples include different people across intervals. [Primary study and source data](https://doi.org/10.1038/s41467-019-12081-0) · [Coverage by interval](mediation-clamp-coverage.csv)

The models predict the log ratio of clamp M at the final and middle visits. The reference regression uses log M at the middle visit and the preceding change in log M. Each augmented model adds one or both preceding log marker changes. The fitted ratio is exponentiated and multiplied by M at the middle visit. Predictor centering and population standard deviation scaling use training participants only. The ridge slope penalty is 0.1 on the mean squared error scale, with a free intercept. Persistence carries the middle M forward. All models in a comparison use matched people and visits.

Each forecast excludes the target participant. The transfer test trains on the preceding three-visit window, whose outcome visit coincides with the marker cutoff in the test window. The same-window holdout fits on the other participants at the test horizon and provides a within-window comparison. This updates predictor measurements in later windows, unlike the [earlier week-2 forecast](SURGERY_IR.md), which used the same early history at all horizons.

| Panel | Marker change, weeks | Outcome week | Training outcome week | Test people | Persistence MAE | Prior M MAE | Prior M plus both markers MAE |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Blood | 2 to 12 | 24 | 12 | 31 | 1.234 | 1.136 | 1.091 |
| Blood | 12 to 24 | 52 | 24 | 34 | 1.560 | 1.130 | 1.220 |
| Muscle | 2 to 12 | 24 | 12 | 6 | 1.648 | 2.259 | 1.442 |
| Muscle | 12 to 24 | 52 | 24 | 8 | 2.011 | 1.253 | 3.948 |

MAE is measured on the workbook's clamp M scale. The blood panel's primary transfer changes were −0.045 and +0.090 relative to prior M. Keeping the near-zero baseline value changes these to +0.258 and +0.090. Within-window holdout at week 52 gave a paired MAE change of −0.050 for blood and +0.740 for muscle. The forecast results include error on the log scale, single-marker models and the sensitivity retaining the near-zero clamp. [All matched forecast results](mediation-clamp.csv)

## Lagged associations

The within-window regressions estimated the adjusted association of each earlier marker change with the subsequent log clamp ratio, conditional on the other marker in its panel and the two prior M terms. Coefficients are on the original log-change scale. The table shows the fitted slope and its range across refits deleting one participant at a time. These ranges describe influence rather than sampling uncertainty. Changes to clamp history and the markers occur during the same earlier interval, so their order within that interval is unresolved. [All slopes and deletion ranges](mediation-clamp-associations.csv)

| Measurement | 0 to 2 weeks → 12 | 2 to 12 weeks → 24 | 12 to 24 weeks → 52 |
| --- | ---: | ---: | ---: |
| NEFA | −0.060 [−0.112, +0.013] | −0.096 [−0.195, −0.038] | +0.100 [+0.074, +0.157] |
| Insulin | +0.030 [−0.006, +0.092] | +0.031 [−0.016, +0.090] | −0.135 [−0.187, −0.068] |
| Muscle membrane DAG | +0.248 [+0.215, +0.294] | +0.538 [+0.111, +0.813] | −0.328 [−0.544, −0.065] |
| Muscle lipid-droplet ceramide | −0.208 [−0.250, −0.179] | +0.340 [−0.556, +0.598] | +0.273 [+0.207, +0.537] |

For the blood panel, the final window gives opposite directional slopes from the preceding window for both markers. The muscle estimates describe six to eight complete participants per interval. Later windows differ in duration and phase of recovery. The transfer test evaluates whether a coefficient learned in an earlier phase predicts a later phase under these differences.

These participant holdouts assess temporal prediction within one surgical cohort. An indirect effect of surgery through a marker requires a surgery comparison and assumptions about common causes of the marker and later sensitivity. The Figure 1 panel includes no longitudinal untreated comparator or linked weight trajectory, medication changes or direct liver fat series. Earlier clamp M helps anchor predictions but cannot resolve those constraints. Fasting NEFA concentration also depends on clearance and uptake, so the NEFA slope does not identify a lipolytic flux effect.

## Search for a liver fat mediator measured before insulin resistance

| Study | Timing relevant to mediation | Availability checked |
| --- | --- | --- |
| HELENA, NCT02449148 | Randomized intermittent restriction, continuous restriction and control. MRI liver fat at baseline, week 12 and week 50. HOMA-IR at baseline and weeks 12, 24 and 50. The week-12 MRI precedes the week-24 or week-50 outcome. | The clinical paper publishes arm summaries. The companion study points to a public metabolite repository and requires a data transfer agreement for other data. A linked MRI and HOMA-IR panel was unavailable to this analysis. [Trial](https://doi.org/10.1093/ajcn/nqy196) · [Data access](https://doi.org/10.1186/s13073-022-01030-0) |
| Lim et al. (Counterpoint) | Baseline and weeks 1, 4 and 8 with MRI liver and pancreas fat and hepatic and peripheral clamp measurements in 11 dieting adults with type 2 diabetes. The comparison group supplies reference measurements. | The article provides group summaries for the serial measurements. A downloadable linked participant panel was not located. [Study](https://doi.org/10.1007/s00125-011-2204-7) |
| Magkos et al. | Weight loss versus maintenance was randomized. A subgroup progressed through 5%, 11% and 16% weight loss with intrahepatic triglyceride and tissue-specific clamp measurements. | The published tables and figures report changes by group or milestone. A linked participant panel spanning the progressive stages was not located. [Study and supplement](https://doi.org/10.1016/j.cmet.2016.02.005) |
| DiRECT mechanistic substudy | Liver and pancreatic fat by MRI at baseline, after initial weight loss and at 12 months. The mechanistic report focuses on beta-cell secretion and diabetes remission. | The available report provides group-level summaries for these outcomes. [Mechanistic report](https://doi.org/10.1016/j.cmet.2018.07.003) |

The preceding search supplements the [audit of diet trials and their tissue measurements](CAUSAL_LIPIDS.md). HELENA provides the timing for a randomized diet → earlier liver fat → later fasting resistance analysis, subject to access to matched records and a prespecified approach to confounders affected by diet, including weight loss. Such an analysis would still use a fasting resistance index as its outcome. The surgery analysis uses a direct insulin sensitivity measurement as its outcome.

## Reproduction

Run `python -B scripts/prepare_mediation_clamp.py` from the repository root with openpyxl installed. Add `--offline` to reuse the verified source workbook. `NutriForm.Validation.MediationClamp.run` reads the ignored visit data from `data/build/mediation-clamp/` and writes the three aggregate CSVs.
