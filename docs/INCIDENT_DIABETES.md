# Incident diabetes across two public longitudinal studies

The analysis fits models on baseline features in one U.S. study and applies the fitted coefficients unchanged to participants in the other. The primary comparison uses calendar ages 40–44 in both studies. An additional fit uses all eligible NHEFS participants aged 35–74 before predicting the same NLSY79 target sample. The outcome is a subsequent self-reported clinician diagnosis. NLSY79 also explicitly includes high blood sugar in the same question. The analysis tests transfer of a simple prognostic score for those recorded outcomes.

## Studies and follow-up

- **NHANES I Epidemiologic Follow-Up Study (NHEFS).** The public roster contains 14,407 people originally examined in 1971–75. Baseline for this analysis is the 1982–84 follow-up interview. It supplies participant-reported weight and a negative baseline response to the question about a doctor diagnosing diabetes. Height comes from the earlier NHANES I anthropometry examination. Participants must have taken the subject questionnaire at baseline and the 1992–93 interview. First diagnosis year comes from the earliest eligible dated affirmative report at a direct 1986, 1987 or 1992–93 interview. The interim waves matter because the last interview can skip the diagnosis-year question for people who had already reported diabetes. A final explicitly negative or borderline response serves as a noncase only when earlier records contain no affirmative history. Final discrepancy codes and unresolved affirmative histories are excluded. [CDC NHEFS data and documentation](https://wwwn.cdc.gov/nchs/nhanes/nhefs/), [1982–84 interview codebook](https://wwwn.cdc.gov/nchs/data/nhefs/1982intv.pdf), [1992 interview codebook](https://wwwn.cdc.gov/nchs/data/nhefs/1992intv.pdf), [NHANES I anthropometry and files](https://wwwn.cdc.gov/nchs/nhanes/nhanes1/)
- **National Longitudinal Survey of Youth 1979 (NLSY79).** The public release contains 12,686 original respondents. The first 40+ health module, collected in survey waves 1998–2006, supplies diabetes status at baseline. The 50+ module, collected in 2008–18, supplies diabetes or high-blood-sugar status and year first diagnosed. BMI uses weight reported in the age-40 module's source wave and the latest usable self-reported height from 1981, 1982 or 1985. The public fields supply sex and birth year. Calendar ages use the age-40 module's source wave year, which can differ from the actual interview year near the wave boundary. [BLS NLS Investigator](https://www.nlsinfo.org/investigator/pages/search), [BLS NLS public-use data](https://www.nlsinfo.org/content/getting-started/accessing-data)

The 7-year analysis counts diagnoses with a recorded year 1–7 calendar years after baseline. The 5-year sensitivity counts years 1–5 in the same participants. Exact elapsed time is unavailable in this harmonization. Eligibility requires direct or participant follow-up in a year after the 7-year window, plus a resolved endpoint. A first diagnosis dated at or before baseline or an affirmative report with an unresolved date is excluded. No clinical glucose measurements enter either model.

| Sample | Baseline eligible | No eligible final interview | Diagnosis dated at or before baseline | Unresolved onset | Incomplete or implausible anthropometry | Final participants | Cases by year 5 / 7 |
|---|---:|---:|---:|---:|---:|---:|---:|
| NHEFS, ages 35–74 | 7,346 | 1,365 | 52 | 19 | 74 | 5,836 | 123 / 174 |
| NLSY79, ages 39–49 | 7,993 | 938 | 103 | 33 | 230 | 6,689 | 183 / 307 |

Age 40–44 restriction leaves **978** NHEFS participants with **17 / 27** cases and **6,675** NLSY79 participants with **183 / 306** cases through year 5 / 7. Both roster counts refer to individual people. Each analytical row represents one participant.

## Models and validation

The Lean computation fits ridge logistic regression with a free intercept and fixed unit penalty on slopes. It compares source-cohort event prevalence, linear age and recorded sex, the addition of BMI, and the addition of a continuous change of slope at BMI 30. Candidate terms use ten-year age and five-unit BMI scaling. All models use identical, complete target rows. The primary and sensitivity analyses refit only in the source cohort, with no target calibration or cross-cohort hyperparameter search. Five-fold internal predictions use a stable source-ID hash with each participant assigned to one test fold. The intercept-only model's within-cohort scores can differ by fold because the training prevalence changes.

AUC measures ranking, mean predicted probability measures calibration in the large when compared with the observed percentage, and lower Brier score indicates more accurate probability predictions. The reported paired interval for BMI minus demographics uses a normal approximation on the fixed predictions in the target sample. It conditions on the fitted source coefficients and uses an independent-person approximation. It omits survey clustering, selection and source-training variability, so it is descriptive.

## Results

At seven years, adding BMI increased transfer AUC from **0.495 to 0.748** for NHEFS → NLSY79 and from **0.520 to 0.791** for NLSY79 → NHEFS. The models transferred ranking better than absolute risk. Mean predictions with BMI were **3.24%** against **4.58%** observed in NLSY79 and **3.97%** against **2.76%** observed in NHEFS. The reverse-direction target had 27 cases. Its paired Brier interval includes zero.

| Training → independent test | Years | Observed risk | ROC AUC, age + sex | ROC AUC, add BMI | Mean prediction, add BMI | Brier × 1,000, add BMI | Paired Brier change × 1,000 (95% interval) |
|---|---:|---:|---:|---:|---:|---:|---:|
| NHEFS 40–44 → NLSY79 40–44 | 7 | 4.58% | 0.495 | 0.748 | 3.24% | 42.693 | −1.479 (−2.243, −0.714) |
| NLSY79 40–44 → NHEFS 40–44 | 7 | 2.76% | 0.520 | 0.791 | 3.97% | 27.240 | −0.321 (−1.506, 0.864) |
| NHEFS 35–74 → NLSY79 40–44 | 7 | 4.58% | 0.498 | 0.752 | 3.19% | 42.916 | −1.383 (−2.389, −0.378) |
| NHEFS 40–44 → NLSY79 40–44 | 5 | 2.74% | 0.444 | 0.740 | 2.10% | 26.287 | −0.555 (−1.235, 0.124) |
| NLSY79 40–44 → NHEFS 40–44 | 5 | 1.74% | 0.456 | 0.821 | 2.31% | 17.109 | −0.234 (−0.868, 0.400) |
| NHEFS 35–74 → NLSY79 40–44 | 5 | 2.74% | 0.497 | 0.759 | 2.13% | 26.521 | −0.335 (−1.174, 0.504) |

Using the source prevalence as a constant produced seven-year Brier scores × 1,000 of **44.074** for NHEFS 40–44 → NLSY79, **27.178** for NLSY79 → NHEFS, and **43.998** for NHEFS 35–74 → NLSY79. The BMI model beats the constant in both NHEFS → NLSY79 fits. The reverse transfer earns an AUC of 0.791 and has a slightly higher Brier score than the constant. The BMI hinge improves Brier scores in all six transfer evaluations, with changes in ranking that vary by study and horizon. At seven years its AUCs are **0.736**, **0.799**, and **0.751** in table order.

Within-study five-fold seven-year AUC was **0.788** in NHEFS aged 35–74 and **0.749** in NLSY79 aged 40–44 with BMI. Age and sex alone yielded **0.582** and **0.547**. These internal estimates use the complete eligible age range specified for each study.

## Scope

These cohorts differ in birth years, calendar period, diagnostic practices and question wording. Only NHEFS uses measured earlier height. Both use reported baseline weight. Baseline and follow-up statuses are questionnaire-based and do not consistently distinguish diabetes type. Early deaths, loss to follow-up, and other participants with unresolved labels are outside the evaluation population. The reported probabilities describe complete, observed-follow-up samples and are unweighted. This design does not estimate an effect of changing BMI or diet.

Two larger open-metadata Dryad deposits from China and Tehran require authenticated downloads. The NAGALA participant-data deposit was retracted on November 15, 2026 after the collecting institution reassessed unrestricted access against participant consent. These deposits contribute no rows or reported results here. [Rich Healthcare Dryad deposit](https://doi.org/10.5061/dryad.ft8750v), [Tehran Lipid and Glucose Study Dryad deposit](https://doi.org/10.5061/dryad.2517b), [NAGALA Dryad retraction](https://doi.org/10.5061/dryad.8q0p192)

## Reproduction

Open [NLS Investigator](https://www.nlsinfo.org/investigator/pages/search) as a guest. Choose **NLSY79 (1979–2024)**. Save the reference numbers below in a plain text file ending in `.NLSY79`, then upload it on **Choose Tagsets**. Download the **Basic** ZIP, which includes the CSV. Save it as `data/build/incident-diabetes/source/nlsy79.zip` inside the repository or pass a different ZIP path via `--nlsy`. [BLS instructions for uploading tagsets](https://nlsinfo.org/content/access-data-investigator/investigator-user-guide/choose-tagsets)

```text
H0000200
H0004900
H0013201
H0017600
H0017701
R0000100
R0000500
R0214800
R0481600
R0779800
R1773900
R6344500
R6888100
R7598500
R8298300
T0897300
```

```bash
python3 scripts/prepare_incident_diabetes.py
lake exe nutriform incident-diabetes
```

The preparation script downloads the original CDC files, validates the expected row counts, joins by sequence number, constructs calendar-age baselines and onset-year offsets, and writes the local analytical TSV without respondent identifiers. Both source releases and analytical rows stay under the ignored `data/build/incident-diabetes/` directory.
