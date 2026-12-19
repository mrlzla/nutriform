# Plaque, ApoB exposure, dairy and heated oils

**The new tests support a short-term difference between hard cheese and butter. They give little support for its exact dose dependence.** The plaque and ApoB-duration models lost to simpler predictors. The two oil chemistry assays gave opposite results. These endpoint-specific experiments stay separate from the food-composition optimizer.

See [why outcomes vary at similar measured ApoB](VASCULAR_RISK.md) for the NHANES analysis, five candidate explanations and independent blood-pressure trial comparisons.

The [serial coronary imaging analysis](SERIAL_PLAQUE.md) tests baseline and on-treatment ApoB alongside LDL-C, including plaque burden, fibrous cap thickness and lipid content.

See the [six arterial mechanisms and participant-level tests](ARTERY.md) for additional public imaging cohorts, lesion-level validation and tests of transfer across studies.

## Studies excluded from calibration

Each score is a mean absolute error. Lower is better. Each study has equal weight after averaging its observations. Repeated rows can share studies and endpoints. The analyses were developed retrospectively from published group results. They have no prospective blinding or participant-level validation.

| Prediction | Calibration → excluded studies | Baseline | Model | Unit |
|---|---|---:|---:|---|
| Coronary segment plaque change, achieved LDL-C × years | REVERSAL, SATURN, GLAGOV → PACMAN-AMI and HUYGENS | 0.4450 | 0.6080 | PAV points |
| Coronary event association, ApoB difference × years | 4S, LIPID, AFCAPS/TexCAPS, HPS → CARDS, SPARCL, JUPITER | 0.1552 | 0.2336 | HR |
| Plaque change, achieved ApoB difference × years | GLAGOV → PACMAN-AMI | 0.2295 | 0.5391 | PAV points |
| Hard cheese minus butter, vs zero contrast | Biong, Nestel → Brassard, Feeney | 0.2850 | 0.1727 | mmol/L LDL-C |
| Same contrast, vs fitted constant | Same participants as preceding row | 0.1750 | 0.1727 | mmol/L LDL-C |
| Dairy calcium and fecal fat | Bendsen → Soerensen | 1.5500 | 3.0250 | g/day |
| Sunflower oil total polar compounds | Ali and a temperature factor from Chen → Aşkın & Kaya, Holgado | 9.5640 | 11.1828 | percentage points |
| Sunflower oil p-anisidine value | Ali → Aşkın & Kaya | 24.9314 | 20.7030 | assay units |

The [plaque model](PLAQUE.md) estimates changes in the percentage of a coronary segment occupied by atheroma using trial-level contrasts. Its baseline is the training median. The [ApoB model](APOB.md) integrates serial concentrations. Both ApoB transfer tests compare adding duration against a concentration-difference-only baseline. The trial exposure integrals are approximations. The direct longitudinal evidence from CARDIA covers the same 22-year interval for everyone. Neither result evaluates lifetime ApoB risk in an independent cohort.

The [dairy model](DAIRY_MATRIX.md) represents specific cheese and butter interventions. The calcium test evaluates an apparent fat-loss pathway separately. Applying both adjustments to one LDL estimate would count an unverified mechanism twice. The [oil model](OXIDATION.md) measures degradation in frying experiments. It cannot determine a safe reuse interval or the risk of a heart attack. Other information on refining, the oil cultivar and the evidence about saturated fats is in the [oil guide](OILS.md).

## Run the experiments

```sh
lake build
lake test
bin=.lake/build/bin/nutriform
$bin diet validate vascular
$bin diet apob 20=100 25=80 40=60
$bin diet plaque 1 74.4 23.6
$bin diet plaque path 40 1 1=80 0.5=60
$bin diet dairy 40
$bin diet calcium 1200 80 3.9
$bin diet heat 4 15.4 3=180 4=185=0.25
$bin diet anisidine 5.11 54.30 7
mkdir -p data/build
$bin diet validate csv > data/build/diet-validation.csv
$bin diet validate rows > data/build/diet-arms.csv
python3 -B scripts/vascular_report.py
```

| Command | Input conventions |
|---|---|
| `apob` | Year or age = measured ApoB mg/dL. Uneven gaps are allowed. |
| `plaque` | Years, comparator and active LDL-C mg/dL. Output is the difference in plaque change. |
| `plaque path` | Starting PAV percent, stipulated background loss in points/year, then duration in years = LDL-C mg/dL. These are periods, unlike the ApoB measurement dates. |
| `dairy` | Grams of matched dairy fat per day, 0–50. The CLI shows the corresponding weight of two USDA foods. |
| `calcium` | Additional dairy calcium in mg/day, total fat and reference fecal fat in g/day. |
| `heat` | Fresh total polar compounds in weight percent, measured linoleic percentage of fatty acids, then hot hours = °C with optional = fraction of fresh oil after each period. |
| `anisidine` | Initial assay value, linoleic percentage of fatty acids and hot hours near 185 °C. |

Open `data/build/vascular.html` to compare models, filter by endpoint group and expand the data behind each forecast. The display script packages Lean results and does not fit parameters.

The full registry contains 24 comparisons and 154 records, including 75 rows for these eight tests. The 38 test rows in these eight comparisons come from 10 distinct excluded studies. The numerical models, cumulative exposures and scores run in Lean. The validation splits use stable study labels within each endpoint. Drug trials, dietary exchanges and chemical assays have separate outputs. No measured path links these interventions all the way from oil oxidation or dairy fat to circulating ApoB, arterial plaque and clinical events.
