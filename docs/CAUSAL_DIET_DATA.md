# Framingham State Food Study holdout

The Framingham State Food Study randomized 164 adults with BMI ≥25 after a
weight-loss run-in to 20%, 40%, or 60% of energy from carbohydrate for 20 weeks.
The parallel arms had 57, 53, and 54 participants, respectively. Protein was
held at 20% of energy and fat supplied 60%, 40%, and 20%. The test-phase contrast
is assignment to the full diets, including the accompanying changes in total
and saturated fat. This cohort is independent of the NIH and Bath diet trials.
[Primary BMJ report](https://doi.org/10.1136/bmj.k4583),
[trial registry](https://clinicaltrials.gov/study/NCT02068885),
[ancillary lipoprotein report](https://doi.org/10.1093/ajcn/nqab287).

The protocol adjusted the amount of energy provided during the test
phase to maintain body weight within 2 kg of the post-run-in reference. Weight
change therefore measures the result of diet assignment under this maintenance
protocol. Recorded intake during treatment can reflect the energy adjustments,
so conditioning on intake would change the interpretation of the randomized
contrast. Endpoint records can be missing and complete-case estimates may be
sensitive to differential attrition. [Primary BMJ report](https://doi.org/10.1136/bmj.k4583),
[energy requirement report](https://jn.nutrition.org/article/S0022-3166%2822%2902276-3/fulltext).

## Reproduce the input

From the repository root, run `python scripts/prepare_causal_diet.py` with
`pandas` and `requests` available. The script downloads the original sources
and verifies their SHA-256 digests. It writes one row per randomized participant
to `data/build/causal-diet/framingham.tsv` and prints only counts. Source files
and participant rows stay under the ignored build directory.

- The BMJ participant roster supplies the randomization flag, assignment and
  pre-run-in OGTT and HOMA measurements.
  [Roster SAS data](https://osf.io/download/gzua2/),
  [roster dictionary](https://osf.io/download/4wh6x/).
- The BMJ visit table supplies body weight, triglycerides, HDL cholesterol,
  leptin, 1,5-anhydroglucitol (1,5-AG), recorded energy consumed, doubly labeled
  water total energy expenditure and resting energy expenditure.
  [Visit SAS data](https://osf.io/download/rbgvm/),
  [visit dictionary](https://osf.io/download/cs98h/).
- The ancillary AJCN release supplies the lipoprotein insulin resistance
  (LP-IR) score on a 0–100 scale. Its 147 participants are a subset of the
  BMJ roster from the same randomization. Reuse of the dataset contributes
  additional outcomes from the same study.
  [Ancillary CSV](https://osf.io/download/n6vw2/),
  [ancillary dictionary](https://osf.io/download/vre39/),
  [parent OSF project](https://osf.io/rvbuy/).

Participant IDs are matched by exact source ID, with each visit unique and
the assignment checked across files. The output substitutes sequential
participant keys. `arm` is the randomized assignment, and `carb_pct` is the
dietary target percentage of energy from carbohydrate.

The field prefixes identify the sampling windows.

| Prefix | Visit |
| --- | --- |
| `bsl` | Before weight-loss run-in |
| `pwl` | After run-in and before randomization, weeks −2 to 0 |
| `mid` | Midpoint of assigned diet, weeks 8–10 |
| `end` | End of assigned diet, weeks 18–20 |

The sources give fasting glucose, fasting insulin, 30-minute insulin and
HOMA-IR at `bsl` only. The longitudinal 1,5-AG and LP-IR columns are distinct
biomarkers with their own scales. LP-IR was released at BSL, PWL, and END.

| Available PWL–END pairs | Participants |
| --- | ---: |
| Weight, triglycerides, HDL, leptin, 1,5-AG, recorded intake, and resting energy expenditure, each | 148 |
| LP-IR | 147 |
| Total energy expenditure | 146 |

The randomized arm sizes are preserved even when outcomes are missing.
Unreleased or unobserved values are represented by `NA`.

## KETO-MINOX fasting amino acids

KETO-MINOX independently randomized 80 women with overweight or class I obesity
to a ketogenic or standard diet in Olsztyn, Poland. Both diets supplied about
1,750 kcal per day for eight weeks. The fat, protein, and carbohydrate targets
were 70%, 20%, and 10% in the ketogenic arm and 20%, 30%, and 50% in the standard
arm. The contrast includes the difference in protein targets. Serum was
collected after overnight fasting. The amino acid report included 66
participants and used a protocol adherence threshold of at least 80% for its
analysis. [Amino acid trial report](https://doi.org/10.3390/nu18020300),
[study protocol](https://doi.org/10.1371/journal.pone.0285283),
[trial registry](https://clinicaltrials.gov/study/NCT05652972).

The same extraction command uses `openpyxl` to read the public serum-only
archive and writes `data/build/causal-diet/keto-means.tsv`. The archive identifies
each observation's randomized arm and visit but supplies no participant keys
for linking visits. The available rows at baseline (T0) comprise 32 ketogenic
and 34 standard observations, and week eight (T2) comprises 32 and 33. These are
arm-by-visit summaries of available assays. They do not estimate individual
changes or include every randomized participant. [RepOD dataset](https://doi.org/10.18150/BYT0PA),
[serum ZIP](https://repod.icm.edu.pl/api/access/datafile/88946?format=original),
[dataset README](https://repod.icm.edu.pl/api/access/datafile/88963?format=original).

The output gives count, arithmetic mean and sample SD of fasting leucine,
isoleucine, valine and total branched-chain amino acids by arm and visit. Total
BCAA sums the three paired analytes within one serum observation before
summarizing the arm. Values in the release are measured in nmol/mL, equal
numerically to µmol/L. The mean shifts across visits describe the observed
distributions. Without participant links, within-person covariance and change
variance are unavailable.
