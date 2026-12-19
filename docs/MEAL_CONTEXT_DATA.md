# Meal context data

Run `python3 scripts/prepare_meal_context.py` from the repository root after building `data/build/sensor-panel/personal.tsv` with `python3 scripts/prepare_personal_glucose.py`. The context builder reuses the same pinned source cache under `data/build/sensor-panel/source/` and reproduces the eligible meal timeline. It verifies all 13 original fields against `personal.tsv` in order before publishing `data/build/sensor-panel/context.tsv`. Both TSVs and the source cache are local ignored files.

## Added columns

| Column | Unit | Definition |
| --- | --- | --- |
| `protein` | g | CGMacros `Protein` or BUT-CGM `Protein` at the exact meal timestamp in the same source recording. |
| `fat` | g | CGMacros `Fat` or BUT-CGM `Fats` at the same event. |
| `fiber` | g | CGMacros `Fiber` at the same event. |
| `exercise_minutes` | min | Duration or qualifying minute samples during the hour immediately preceding the logged meal timestamp. Sources and thresholds are below. |
| `gap_minutes` | min | Elapsed time since the immediately preceding logged event in the same recording, from the raw meal sequence used for the timeline. |

Missing fields use `NA`. Observed zeros are retained. The timestamp join checks the complete carbohydrate event map against the original reader in each CGMacros and BUT-CGM recording, including rows that fall outside the eligible analysis panel.

## Nutrition and meal timestamps

- **CGMacros 1.0.0.** The source puts meal nutrients on the meal-start record. The pinned panel uses every nonblank `Meal Type` and the audit counted 1,706 such records across 45 files, including 343 snacks across case and label variants. Raw macronutrient fields were populated only on labeled rows. There were no duplicate meal timestamps within participant files. The archive had one blank fiber value, 23 fiber values above the data dictionary's 176 g upper limit, and one fat value above it. The builder marks the affected fields `NA` for missing, nonfinite, negative, or above-range readings. The `Amount Consumed` field includes values above 100 and the dictionary describes the macronutrient fields as consumed amounts, so the builder uses the reported grams directly. Among positive-carb meals, 40 had reported calories and the approximate `4 × (carbs + protein) + 9 × fat` energy estimate differ by more than a factor of two. Six retained fiber values exceed the paired carbohydrate values. The archive does not specify total versus net carbohydrate per record, and these checks indicate serving, unit, or reporting uncertainty. [PhysioNet CGMacros](https://physionet.org/content/cgmacros/1.0.0/), [data dictionary](https://www.physionet.org/files/cgmacros/1.0.0/DataDictionary_CGMacros-00X.csv), [data descriptor](https://pmc.ncbi.nlm.nih.gov/articles/PMC12462512/)
- **BUT-CGM 1.0.0.** The authors already aggregate food items in 10-minute windows and sum nutrients for each event. The 64 cached meal files contained 4,286 rows with descriptions and no duplicate timestamps within recordings. The archived protein and fat values were finite and nonnegative. Among positive-carb events, 115 had reported calories and the same approximate energy estimate differ by more than a factor of two. Treat these values as dietary log estimates. Fiber is unavailable in the meal export. [PhysioNet BUT-CGM](https://physionet.org/content/but-cgm/1.0.0/)
- **HUPA-UCM and AZT1D.** The timeline uses their carbohydrate-entry timestamps. Protein, fat, and fiber are unavailable. [HUPA-UCM release](https://data.mendeley.com/datasets/3hbcscwz44/1), [AZT1D release](https://data.mendeley.com/datasets/gk9m674wcx/1)

The gap includes preceding entries that failed the CGM or meal eligibility checks, and can cross midnight within a recording. The first logged entry in each recording has an unknown gap, even if an earlier recording exists for the same participant. A gap measures time since a logged event. Incomplete logging means it can exceed the elapsed time since actual food intake. The current eligibility rule makes every observed gap at least 120 minutes.

## Activity windows

- **CGMacros.** Count the archive's displayed `METs` values of at least 30, corresponding to at least 3.0 METs, at timestamps `meal − 60` through `meal − 1` minute. All 60 positions require a positive finite MET reading. Eleven participant files provide `Intensity` categories in place of `METs`; their values have no verified conversion to the 3.0 MET threshold and produce `NA`. [CGMacros data dictionary](https://www.physionet.org/files/cgmacros/1.0.0/DataDictionary_CGMacros-00X.csv)
- **HUPA-UCM.** Count raw Fitbit minute records with at least 100 steps over the same 60 timestamps. All positions require finite nonnegative step counts. The count describes brisk movement on the Fitbit step series and can miss exercise with few steps. [HUPA-UCM release](https://data.mendeley.com/datasets/3hbcscwz44/1)
- **BUT-CGM.** Calculate the union length of smartwatch activity intervals clipped to `[meal − 60 minutes, meal)`. An activity starting at the meal contributes zero, and an ongoing activity contributes only its pre-meal portion. The target captures minutes of logged activity. Zero in a usable recording means no interval intersects that hour. Missing or empty activity logs produce `NA`. The source notes that logging can miss activities. [PhysioNet BUT-CGM](https://physionet.org/content/but-cgm/1.0.0/)
- **AZT1D.** The dataset's AID device mode is a device setting and these data provide no comparable count of minutes of physical activity, so `exercise_minutes` is `NA`. [AZT1D release](https://data.mendeley.com/datasets/gk9m674wcx/1)

The minute-series features require all 60 observed samples to give an exact count. The original binary `activity` field can be available with as few as 54 valid samples and retains its original values. The exercise measures reflect three distinct operational definitions, with no shared intensity calibration across studies.

## Coverage in the pinned panel

Counts are meal rows with observed values. Zero values count as observed.

| Study | Rows | Protein | Fat | Fiber | Exercise minutes | Gap minutes |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| AZT1D | 2,596 | 0 | 0 | 0 | 0 | 2,574 |
| BUT-CGM | 1,960 | 1,960 | 1,960 | 0 | 1,934 | 1,933 |
| CGMacros | 1,360 | 1,360 | 1,359 | 1,340 | 1,057 | 1,320 |
| HUPA-UCM | 2,176 | 0 | 0 | 0 | 2,176 | 2,161 |
| **Total** | **8,092** | **3,320** | **3,319** | **1,340** | **5,167** | **7,988** |

Fiber is only available in CGMacros. Evaluation with all five columns observed therefore uses a single study. Coverage and error metrics for individual features should carry their own denominators.
