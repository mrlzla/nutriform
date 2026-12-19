# Personalized daily scale weight

The Lean model forecasts morning scale weight one, three or seven days ahead from completed-day food logs and daily weighings. In cross-study validation, the model beat persistence at three and seven days on the low-carbohydrate versus low-fat trial. Persistence had lower error at every horizon on the ultra-processed versus unprocessed trial. The result supports a conditional gain from personalization under these feeding protocols.

## Data and forecast timing

Both NIH inpatient studies randomized the order of two consecutive 14-day ad libitum diets. `UPF` covers 20 people in the 2019 ultra-processed versus unprocessed trial. `LCLF` covers the 16 people in the public complete baseline roster from the 2021 plant-based low-fat versus animal-based ketogenic trial, whose paper enrolled 20. The 1,008 weighings represent 28 mornings per person. The pinned releases contain one missing LCLF food log on period day 9. [Hall et al. 2019](https://pmc.ncbi.nlm.nih.gov/articles/PMC7946062/), [UPF data](https://osf.io/khqug/), [Hall et al. 2021](https://pubmed.ncbi.nlm.nih.gov/33479499/), [LCLF data](https://osf.io/zdwqb/), [LCLF public-subset description](https://doi.org/10.1016/j.tjnut.2023.12.017).

On morning `d` the filter has the weight through `d` and food through `d−1`. A missing completed-day food log uses the mean of earlier available logs in the same period for the state transition. Forecasts repeat the mean of available completed days in that period. The food consumed on day `d` enters the state transition to morning `d+1` after the morning forecasts are issued. The Lean guard changes the current day’s food and all subsequent observations and checks that the original morning’s forecasts are identical.

Every target follows its origin within the same diet period. The release gives scale change relative to morning 1 of each period. At crossover the model rebases its scale to the next period’s morning 1 and carries the inferred maintenance correction, glycogen, sodium-associated water and fast residual states forward. Diet carryover is a substantial source of variation in the LCLF trial. [Sciarrillo et al. 2024](https://pmc.ncbi.nlm.nih.gov/articles/PMC11473439/).

## Daily state update

The baseline uses observed resting energy expenditure and DXA fat mass. The opening maintenance prior is 1.5 times resting expenditure, with reference carbohydrate at half of maintenance energy and sodium at 3.5 g/day. The day’s energy budget uses 90% of the difference from maintenance minus an individualized maintenance correction. A bounded carbohydrate response drives wet glycogen, with glycogen storage charged to the energy budget. A sodium response drives extracellular water toward a separate target. Fat mass sets the local energy density of the remaining tissue increment using 9,300 kcal/kg fat and 1,100 kcal/kg hydrated lean mass. These references and fixed response rates are modeling assumptions. [Hall et al. 2019, study methods](https://pmc.ncbi.nlm.nih.gov/articles/PMC7946062/), [Hall 2010, energy and fluid model](https://pmc.ncbi.nlm.nih.gov/articles/PMC2838532/).

The morning prediction error updates three quantities for that person. The slow scale component shifts by a fitted fraction of the residual, a faster offset takes the remainder up to a total gain of 0.85, and the effective maintenance requirement shifts in the opposite direction within ±900 kcal/day. The fast offset decays on forecast days. Only morning scale weight serves as an observed outcome. The relative contributions of the latent fluid, energy and scale-offset states are underidentified by a single observed series.

For each fold, the other study alone selects one of 243 combinations of carbohydrate amplitude, sodium amplitude, maintenance gain, slow level gain and fast offset retention. The source objective gives each person and each horizon equal weight. The test participant contributes only their baseline and history available at the time of each forecast. Settings from the source remain fixed throughout that test fold.

## Held-out results

Each value is mean absolute error in kg, averaging within participant first. Origins start on morning 4. The reported counts include forecasts from both crossover periods and share participants and outcome days. The CSV gives paired standard errors computed across participant-level error differences and includes signed bias and the count of people whose average error fell.

| Train → holdout | Horizon | Forecasts | Persistence | Three-day trend | Frozen energy and fluid | Personalized |
|---|---:|---:|---:|---:|---:|---:|
| UPF → LCLF | 1 day | 320 | 0.375 | 0.442 | 0.372 | 0.377 |
| UPF → LCLF | 3 days | 256 | 0.605 | 0.849 | 0.552 | 0.531 |
| UPF → LCLF | 7 days | 128 | 1.024 | 1.731 | 0.941 | 0.832 |
| LCLF → UPF | 1 day | 400 | 0.337 | 0.395 | 0.353 | 0.344 |
| LCLF → UPF | 3 days | 320 | 0.452 | 0.721 | 0.505 | 0.482 |
| LCLF → UPF | 7 days | 160 | 0.647 | 1.499 | 0.902 | 0.778 |

Persistence holds the latest weight. The trend extends its change over the preceding three days. Frozen energy and fluid uses the same fitted food-response coefficients with no weight-innovation update and anchors the mass forecast to the latest observation. The personalized model improved on the frozen comparator in five of six rolling comparisons. The seven-day gains over the frozen comparator were 0.108 kg (paired SE 0.053) for LCLF and 0.125 kg (paired SE 0.065) for UPF. Seven-day forecast weights were high by 0.574 and 0.436 kg on average, respectively.

The morning 7 to morning 14 comparison also reruns the prior [adaptive energy model](../NutriForm/Validation/AdaptiveEnergy.lean) and [fluid composition model](FLUID_COMPOSITION.md). Both prior models use their original parameters, the mean of the six completed food days before morning 7, and the morning 7 measurement as the forecast anchor. The separate first- and second-period rows in the CSV allow inspection of crossover effects.

| Train → holdout | People | Persistence | Prior adaptive energy | Prior fluid composition | Personalized |
|---|---:|---:|---:|---:|---:|
| UPF → LCLF | 16 | 0.923 | 0.836 | 0.756 | 0.636 |
| LCLF → UPF | 20 | 0.688 | 0.796 | 0.753 | 0.792 |

On LCLF, the day 7 to 14 gain over prior fluid composition was 0.121 kg (paired SE 0.085). On UPF, the prior fluid model had 0.040 kg lower error (paired SE 0.043). Both fits selected the upper sodium and maintenance-gain grid values. The evaluation covers short inpatient horizons with measured food logs. Free-living performance, longer horizons and independent validation of latent state estimates remain open.

## Reproduce

From the NutriForm repository with the Lean toolchain active and Python `pandas` and `requests` installed, run the preparation and validation commands. The data join reuses the archive URLs and SHA-256 pins in the existing feeding panel importer. It writes participant-level data to the ignored `data/build/feeding/` directory. All fitting, replay, and scoring are computed by Lean and the command emits only aggregate rows.

```sh
python3 scripts/prepare_personal_mass.py
lake exe nutriform personal mass
```

[PersonalMass.lean](../NutriForm/Validation/PersonalMass.lean) also exposes `advance`, `observe`, and `forecast` for replay from a known or planned daily food schedule.
