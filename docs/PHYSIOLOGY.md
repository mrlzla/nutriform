# Can we estimate insulin resistance from an oral glucose test?

See [causal mediation and study exclusions](MEDIATION.md) for early measurements, later outcomes and sensitivity to mediator–outcome confounding.

See [randomized intervention models](CAUSAL.md) for effects of assigned diets, crossover order, trial exclusions and limitations of mediation analysis.

See [longitudinal intervention tests](INTERVENTIONS.md) for prospective timing, repeated measurements and comparisons on excluded studies.

[Download the offline explorer](https://raw.githubusercontent.com/mrlzla/nutriform/main/docs/physiology.html) · [Suppression-test scores](suppression-transfer.csv) · [Tracer measurements](TRACER_IR.md) · [Clamp results](CLAMP_TRANSFER.md) · [C-peptide](CHALLENGE_DYNAMICS.md)

**Fasting insulin information plus the shape of the glucose response helped estimate an independently measured insulin-resistance marker in two small study samples.** The best-supported use is comparing methods. The errors were too large to diagnose an individual. These tests describe physiological responses at particular visits. The cause of insulin resistance, including the relative roles of glucose, fructose and dietary fat, remains unresolved.

## What transferred?

| Question | Validation | Main finding |
| --- | --- | --- |
| Can an oral test predict steady-state plasma glucose (SSPG) during an insulin suppression test? | Fit on Hall, score Metwally and reverse, with 28 and 27 paired records | Mean absolute error fell from 55.64 to 46.02 mg/dL with a fasting insulin index and fitted recovery. |
| Does fasting HOMA1-IR predict how much glucose a clamp needs? | 121 Kobe and 11 Copenhagen visits | HOMA increased error over predicting the training mean in both directions. The Copenhagen linkage is exploratory. |
| Does insulin dose predict suppression of endogenous glucose production? | Four tracer studies, 87 people, 111 stages | A capped line scored 16.19 percentage points versus 16.91 using low and high dose groups. |
| Does a personal daytime disposal curve transfer to a night visit? | 24 Oxford pairs | Personalizing the half-response improved low-dose MAE by 0.35 and worsened high-dose MAE by 2.67 µmol/kg lean mass/min. Eight estimates hit a grid boundary. |
| Can early C-peptide assays predict a withheld value? | 49 Bath mixed-meal tests | Conditional on the measured glucose trajectory, the 120-minute error fell from 294.35 to 247.85 pmol/L. Transfer between Bath and Hall had large biases. |

The tests reuse some study participants across endpoints. Counts should not be added. Each external fit excludes the whole scored study, including all its available participants. Oxford day versus night and Bath early versus late are separate within-person tests. The analyses were developed retrospectively with public results available.

## Whole-study test against SSPG

Higher SSPG at comparable steady insulin indicates lower insulin-mediated glucose disposal under the suppression protocol. SSPG uses a separate test from the 75 g oral glucose tolerance test (OGTT). Fasting glucose, HOMA and the oral recovery fit use no suppression outcomes at prediction time. The studies differ in recruitment and infusion protocol, so a change in calibration between them can reflect either.

| Input | Hall 2018 | Metwally 2025 |
| --- | --- | --- |
| Eligible venous 0, 30 and 120 min plus measured SSPG | 38 | 44 |
| Paired OGTT fasting insulin information | 28 same-day insulin assays | 27 published HOMA1-IR indices |
| Insulin and glucose infusion rates per m² per minute | 25 mU and 240 mg | 32 mU and 267 mg in the reported measurement protocol |
| SSPG averaging window | 150–180 min | 210–240 min |

- **Hall.** We required membership in the 57-person S5 clinical roster, verified the 42 numeric SSPG results against S8 and used only the date with the complete three-point glucose test. The main paired comparison uses the minute-zero `Insulin_uuml` measurement on that date. A separate sensitivity uses the clinical fasting glucose and insulin fields. In 24 of 28 paired records we could parse both test dates. Their median absolute gap was 257 days, with a maximum of 1,156 days. The suppressed and oral measurements need not describe the same state. [Methods](https://journals.plos.org/plosbiology/article?id=10.1371/journal.pbio.2005143) · [S5](https://doi.org/10.1371/journal.pbio.2005143.s014) · [S8](https://doi.org/10.1371/journal.pbio.2005143.s017) · [Preparation](../scripts/prepare_hall_ir.py)
- **Metwally.** We used the authors' filtered release. Its initial and validation groups remain together in the study exclusion. Only the initial group supplies HOMA. Neither file supplies raw insulin or C-peptide time series. The two Stanford protocols were separately recruited. Anonymous public identifiers do not let us rule out every possible overlap across studies. [Study](https://www.nature.com/articles/s41551-024-01311-6) · [Preparation, visit selection and units](STANFORD_IR.md)

### Paired results

All methods in this table use the same test people within each column. Values are mean absolute errors in mg/dL of SSPG. The summary weights the two studies equally. Glucose exposure is the trapezoidal area divided by 120 minutes, or `(G0 + 4 G30 + 3 G120)/8`.

| Inputs | Test Hall, n = 28 | Test Metwally, n = 27 | Equal-study MAE |
| --- | ---: | ---: | ---: |
| Training-study mean only | 56.43 | 65.74 | 61.09 |
| Fasting glucose | 62.00 | 63.67 | 62.83 |
| Fasting glucose and exposure | 55.36 | 55.91 | 55.64 |
| Three glucose readings, linear model | 59.57 | 56.12 | 57.84 |
| Fasting glucose, exposure and recovery | 53.76 | 53.28 | 53.52 |
| HOMA1-IR alone | 52.95 | 56.66 | 54.80 |
| HOMA1-IR, fasting glucose and exposure | 50.58 | 49.54 | 50.06 |
| Same inputs plus apparent recovery | 47.01 | 45.02 | 46.02 |

The incremental gain from recovery after including HOMA was **3.56 ± 4.45** and **4.52 ± 4.06** mg/dL (gain ± paired participant SE). These are small compared with the uncertainty. The nominal 80% intervals covered 85.7% in Hall and 77.8% in Metwally, with average widths of 155 and 147 mg/dL. Treat the improvement as exploratory.

### What changes the result?

- **All available glucose curves.** Among 38 and 44 people the exposure model scored 59.22 and 60.74 mg/dL. Adding recovery gave 56.63 and 57.89. Using the full glucose sample to judge an insulin increment would change the comparison group.
- **Assumed appearance rate.** At 0.010, 0.025 and 0.050 per minute the combined paired model scored 51.78, 46.02 and 46.25 mg/dL across studies. At the slowest setting, adding recovery worsened the overall error relative to 50.06. These are fixed sensitivity settings.
- **Visit timing.** Requiring a known gap of at most 180 days in Hall left only nine paired people. The combined model scored 40.99 in Hall and 51.23 in Metwally. This very small training sample makes the reverse estimate unstable. No equivalent date restriction was possible in the Metwally release.
- **Which fasting sample?** Using the clinical fasting pair in Hall expands it to 35 people. The combined model scored 52.25 and 53.11. This comparison varies both the sample and the assay. A second [Stanford portal sensitivity check](CGMDB_IR.md) trained on those 35 Hall records and evaluated 38 portal participants. Fasting glucose alone scored 63.08, fasting insulin 53.10, HOMA 53.32 and HOMA with two-hour glucose 50.07. The portal shares trial provenance with Metwally and supplies no independent third validation. [Portal scores](suppression-fasting.csv)

## How parameters are identified

**Oral challenge.** For fasting glucose `G0`, the [pulse model](../NutriForm/Insulin/OralRecovery.lean) assumes

```text
G(t) = G0 + A × (exp(−k t) − exp(−q t)) / (q − k)
```

At `q = k` the factor is `t exp(−k t)`. Fix appearance `q` at 0.025/min for the reference run. Fit apparent recovery `k` on 0–0.1/min in steps of 0.0005. At each step least squares fits a nonnegative amplitude `A` to the 30- and 120-minute excursions. The [exact identity](../NutriForm/Insulin/IdentificationProofs.lean) shows why swapping the two rates leaves the curve unchanged. This design cannot separate absorption and clearance without additional assumptions. Undershoots are also outside this pulse model. At the reference setting 25 of the 82 fits were on a boundary, and we retained them in scoring.

We withheld 60- and 90-minute venous glucose from fitting in both Metwally groups. At 60 minutes the reference model reduced interpolation MAE from 30.89 to 26.34 in the initial group and from 22.39 to 20.06 in the validation group. At 90 minutes the reductions were 19.67 to 17.22 and 20.53 to 17.74 mg/dL. These checks use a later 120-minute reading and measure interpolation accuracy. [Kinetics and sensitivity results](suppression-kinetics.csv)

**Suppression outcome.** [Lean calibration](../NutriForm/Validation/SuppressionTransfer.lean) fits SSPG by least squares with an unpenalized intercept and a ridge of 0.000001 on other coefficients. For the combined model, the remaining columns are natural log HOMA1-IR, `(G0 − 100)/20`, `(mean glucose − 120)/40` and `k/0.025`. The three-glucose model adds `(G30 − G120)/40` to fasting and exposure. HOMA1-IR uses fasting glucose in mg/dL times insulin in µU/mL divided by 405 or the published value. The [70 comparisons](suppression-transfer.csv) give coefficients in feature order, delete-one-source-participant jackknife SEs and paired held-out gains against the named comparator. Bias is predicted minus measured. The 80% radius is the nearest-rank 80th percentile of absolute leave-one-out training errors. The interval score adds ten times the distance outside the bounds to interval width. No individual coverage guarantee follows.

**Flux balance.** At steady state the glucose infusion balances disposal minus endogenous production in the [original model](INSULIN.md). Increasing production and disposal equally preserves the same net infusion. The [formal proofs](../NutriForm/Insulin/IdentificationProofs.lean) show that a production measurement resolves this ambiguity under the modeled balance. The descriptive clearance in the kinetics file is `100 × glucose infusion / SSPG` in mL/m²/min. The transfer CSV also reports the sensitivity of multiplying predictions by the ratio of target to source glucose infusion rates. This cannot correct for different insulin levels, urinary losses, incomplete suppression or altered physiology.

## Run locally

The packaged estimator requires a **venous 75 g OGTT**, with glucose in mg/dL at minutes 0, 30 and 120. The optional fourth value is insulin in µU/mL from the same fasting draw. The following inputs are synthetic.

```sh
lake build nutriform
nf=.lake/build/bin/nutriform
"$nf" ir physiology estimate 95 150 125
"$nf" ir physiology estimate 95 150 125 9
```

The second example gives estimates near 138 mg/dL under both fits, with respective nominal 80% intervals of about 65–212 and 60–215 mg/dL. The command displays extrapolation and grid warnings. It reads [aggregate coefficients](../data/curated/studies/suppression.tsv) locally. Ordinary meal CGM values do not match these inputs. The estimator has no validated role in diagnosis, treatment or dosing.

## Reproduce the research

With the repository's Lean environment, Python 3, NumPy, pandas, requests, openpyxl, SciPy, curl and uv available, run the following from the repository root. The preparers verify source hashes and cache participant records under ignored `data/build/`. The two export commands refresh aggregate CSVs under `data/build/reports/`. Other commands print tables or fitted coefficients.

```sh
python3 -B scripts/prepare_hall_ir.py
python3 -B scripts/prepare_stanford_ir.py
python3 -B scripts/prepare_cgmdb_ir.py
python3 -B scripts/prepare_tracer_ir.py
python3 -B scripts/prepare_challenge_dynamics.py
uv run scripts/prepare_clamp_ir.py
lake build
lake test
nf=.lake/build/bin/nutriform
for task in kinetics suppression fasting tracer disposal calibrate export-clamp export-peptide; do
  "$nf" ir physiology "$task"
done
python3 -B -m unittest discover -s scripts -p 'test_physiology.py'
python3 -B scripts/physiology_report.py
```
