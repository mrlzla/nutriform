# Six extensions to the food-processing model

See [personal longitudinal forecasts](PERSONAL.md) for multi-parameter updates, replay examples and comparisons against the earlier models.

The [participant-level validation report](FEEDING_PANEL.md) tests personal measurements and prediction intervals across separate feeding and exercise trials.

**The clearest improvement was in weight and expenditure given a measured or assigned intake change.** Fat-mass prediction worsened in controlled feeding. The model still cannot reliably infer long-term changes in body composition from a processing category alone.

[Study comparisons](adaptation-scores.csv) · [Calibration and test rows](adaptation-rows.csv) · [Alternative mitochondrial forecasts](adaptation-comparators.csv) · [Lean integration](../NutriForm/Validation/AdaptiveProcessing.lean) · [Independent arithmetic checks](../scripts/test_adaptation.py)

The engine fits and scores in Lean. The local explorer reads aggregate CSV files. There are 34 additional comparisons with 107 held-out rows. The same people can contribute several measurements, time points and comparator tests. Each comparison gives each excluded study equal weight, averaging absolute errors within a study first. Splits are specific to the endpoint. For example, Wibom supplied training data for ATP production and test data for the separately fitted loss of training gains. Some arms and model variants were selected after reading the results. The design is retrospective.

## What transferred

| Mechanism | Test on excluded data | Interpretation |
|---|---|---|
| [Adaptive energy expenditure](ADAPTIVE_ENERGY.md) | Weight error 2.78 → 1.95 kg across three studies. Expenditure error 165 → 134 kcal/day across two studies. Fat error 0.46 → 1.49 kg. | Changing resting and activity expenditure improved scale weight but did poorly on how weight was partitioned. |
| [Appetite hormones](APPETITE_DYNAMICS.md) | Fasting hormone error 32.96 → 27.47 percentage points. Acute hormone error after whey 21.56 → 14.04 points. | Only one of three longitudinal studies improved. Ghrelin drove the fasting result. The separate post-meal studies were acute. |
| [Protein and satiety](APPETITE_DYNAMICS.md#protein-composition-and-digestion) | A change in the fraction of calories from protein improved intake error from 9.03 to 7.38 points in two 12-day trials. Whey versus casein worsened next-meal and six-to-twelve-week intake predictions. | The fitted response to protein share was sensitive to the calibration arm. Recent amino-acid appearance did not predict which protein reduced intake. |
| [Mitochondrial adaptation](MITO_ADAPTATION.md) | Clamp-measured fuel switching improved from 19.50 to 12.50 points. Retained ATP gains after detraining improved from 52.35 to 32.52 points. | The new duration curve lost to linear scaling for respiratory capacity and a fixed training effect for ATP production. Stable coupling slightly beat the model. This evidence concerns exercise. |
| [Advanced glycation end products](GLYCATION_FEEDBACK.md#excluded-feeding-study) | A simple CML-scaled diet contrast missed the second trial’s clamp result by 8.32 mg/kg/min, versus 0.25 for zero change. CEL and MG-H1 scaling also failed. | Keep assayed food exposure separate from insulin sensitivity. Heating above 100 °C lies outside the sealed-beef model. |
| [Inflammatory feedback](GLYCATION_FEEDBACK.md#repeated-inflammation-and-insulin-measurements) | Two lagged coefficients transferred with error 0.095 versus 0.150 for zero. A common slope tied the two-direction model. | Evidence for earlier CRP predicting later insulin resistance was stronger than for the reverse. Single-marker visceral fat and intestinal permeability rules failed their tests. |

### How much did measuring intake matter?

[Hall](https://pmc.ncbi.nlm.nih.gov/articles/PMC7946062/) supplies the previous linear response and the 508 kcal/day fixed intake contrast. The adaptive model uses [Levine](https://doi.org/10.1126/science.283.5399.212) and [CALERIE phase 1](https://pmc.ncbi.nlm.nih.gov/articles/PMC3287353/) for its own expenditure and mass parameters. Neither [Hamano](https://doi.org/10.1111/dom.15922) nor [UPDATE](https://www.nature.com/articles/s41591-025-03842-0/tables/2) supplied fitted parameters.

| Forecast of UPF minus comparison-diet weight change | Hamano, seven days | UPDATE, 56 days | Mean absolute error |
|---|---:|---:|---:|
| Measured difference | +1.10 kg | +0.96 kg | |
| Zero difference | 0 | 0 | 1.03 kg |
| Hall, fixed intake | +0.90 | +7.20 | 3.22 kg |
| Adaptive, fixed intake | +0.49 | +2.84 | 1.24 kg |
| Hall, study intake | +1.44 | +4.64 | 2.01 kg |
| Adaptive, study intake | +0.79 | +1.83 | 0.59 kg |

Under fixed intake, the new rule improved UPDATE and worsened Hamano. Zero difference remained closer on average. For fat mass, fixed-intake error fell from 1.29 to 0.65 kg, compared with 1.04 kg for zero. With reported intake, fat error fell from 0.68 to 0.39 kg. The body composition estimates used different measurement methods. The model interprets intake contrasts as perturbations from maintenance, although both UPDATE diets led to weight loss. [Sensitivity to maintenance and intake](ADAPTIVE_ENERGY.md#transfer-to-upf-trials)

Keeping the [Tay CRP slope](PROCESSING_HEALTH.md#diet-trials-and-blood-markers) fixed and changing only the weight forecast gave a useful check. UPDATE reported +0.42 mg/L (95% CI −0.88 to +1.72). With fixed intake the CRP error fell from 0.349 to 0.116 mg/L. With diary intake the error rose from 0.076 to 0.224 mg/L. The earlier close result depended partly on cancellation of errors. The test covered one cohort, and the interval includes no difference. Both CRP comparisons use the same calibration studies for their weight component as the corresponding rows above.

### Which hormones helped?

The reference for each hormone was an unchanged fasting concentration. Each estimate uses achieved weight loss at the visit. This tests the association conditional on that observation. The forecasts have no independent information about who will lose weight.

| Fasting hormone | No-change error | Model error | Excluded cohorts |
|---|---:|---:|---:|
| GLP-1 | 3.19 | 3.73 | 1 |
| PYY | 5.82 | 19.54 | 1 |
| CCK | 26.67 | 38.31 | 1 |
| Ghrelin | 38.73 | 13.57 | 2 |
| Leptin | 19.65 | 47.84 | 1 |

Errors are percentage points of relative concentration change. The study-weighted pooled value gives different weights from a simple average of this table. The acute whey model includes calibrated pulses for GLP-1, CCK and ghrelin. Acute PYY requires a supplied response, and leptin is modeled on the slower timescale. These data do not establish a causal conversion from hormone levels to hunger or kcal. [Hormone studies and assumptions](APPETITE_DYNAMICS.md)

## Reproduction and example scenarios

```sh
lake build
lake test
.lake/build/bin/nutriform diet validate adaptation
.lake/build/bin/nutriform diet validate adaptation csv > docs/adaptation-scores.csv
.lake/build/bin/nutriform diet validate adaptation rows > docs/adaptation-rows.csv
.lake/build/bin/nutriform diet validate adaptation comparators > docs/adaptation-comparators.csv
python3 -B -m unittest discover -s scripts -p 'test_adaptation.py'
python3 -B scripts/upf_report.py
```

Open `data/build/upf.html`. The earlier health and acute feeding results remain available. All scenarios below are research examples.

```sh
.lake/build/bin/nutriform diet upf pathway 14 700 1.5 1.4 harder solid 110 60
.lake/build/bin/nutriform diet adapt energy 56 508
.lake/build/bin/nutriform diet adapt protein 12 2000 25
.lake/build/bin/nutriform diet adapt appetite 5 30 60
.lake/build/bin/nutriform diet adapt mitochondria 42 21
.lake/build/bin/nutriform diet adapt heat 80 20
.lake/build/bin/nutriform diet adapt surface cml 100 0.2 0.2 10 0.6 2
.lake/build/bin/nutriform diet adapt feedback 1 0
```

The first command compares the original and adaptive models on a single altered meal each day. The next two take days and either a signed intake change from maintenance or reference daily intake and a new protein calorie percentage relative to 15%. The appetite inputs are percentage weight loss, whey protein grams and elapsed minutes. Exercise inputs are days training and days off. The last three commands use temperature and laboratory heating time, a measured surface/interior mixture and standardized log scores respectively. See [assay units](GLYCATION_FEEDBACK.md).

Each mechanism is available independently. Combining protein leverage with a whey-related change in meal size could count the same response twice. Likewise, a cumulative calorie surplus cannot supply a measured mitochondrial response or gut permeability score. The engine therefore does not automatically add the separate projections to the meal scenario.
