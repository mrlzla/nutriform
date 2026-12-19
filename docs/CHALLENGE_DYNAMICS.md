# C-peptide dynamics during oral challenges

A delayed glucose-level drive plus a positive glucose-rate drive gave a 120-minute C-peptide MAE of **247.85 pmol/L** in a time holdout across 49 mixed-meal tests. Each fit used that participant’s 30- and 60-minute C-peptide and the prediction used measured glucose through 120 minutes. With source-cohort gains and fasting C-peptide alone, the dynamic model transferred poorly between the mixed meal and the 75 g oral glucose tolerance test. The tests quantify glucose-conditional β-cell response under fixed C-peptide kinetics. Clamp and insulin-suppression measurements address insulin action separately.

## Data and holdouts

| Study | Challenge | Available at 0, 30 and 120 min | Used in pooled fits |
| --- | --- | ---: | ---: |
| Hall 2018, Stanford | 75 g oral glucose | 40 of 57 S5 roster participants | 40 |
| Hengist 2024, Bath | Baseline mixed meal, 54% carbohydrate, 31% fat, 15% protein | 49 of 60 participants | 49 |

Hall’s S5 roster is joined to same-participant, same-date venous `OGTT` and `Measured_C` from S8. Files `s014` and `s017` contain the roster and measurement tables respectively. The target uses measured C-peptide values. Bath tests used a meal providing 30% of each participant’s resting metabolic energy requirement and arterialized blood sampling. The preparation uses the baseline visit before the dietary interventions. Glucose is in mmol/L, converting Hall mg/dL by dividing by 18.0156. C-peptide is in pmol/L, converting Bath pg/mL by multiplying by 1000/3020.3. Missing assays are excluded from the applicable complete-case group. [Hall study and supplements](https://doi.org/10.1371/journal.pbio.2005143), [Bath study](https://doi.org/10.1016/j.xcrm.2024.101667), [Bath participant workbook](https://doi.org/10.15125/BATH-01366), [C-peptide molecular mass](https://pubchem.ncbi.nlm.nih.gov/compound/Human-c-peptide)

In each external fold, one complete cohort supplies both fitted gains and the other supplies all test people and post-challenge assay outcomes. Both cohorts use the common glucose schedule 0, 30 and 120 minutes. A separate fixed-gain test adds Bath glucose at 15, 45, 60 and 90 minutes while comparing the same people's 30- and 120-minute outcomes. The dense test also assesses measured Bath C-peptide at 60 minutes, a time absent from the Hall training outcomes. A time holdout within Bath estimates individual gains from C-peptide at 30 and 60 minutes and hides the 120-minute C-peptide. In all cases C-peptide at minute 0 anchors the baseline and glucose through the target time acts as a measured input.

## Glucose-driven model

Let $g=[G-G_b]_+$ and $v=[dG/dt]_+$ for glucose interpolated linearly between observed points. The delayed level drive satisfies $dL/dt=(g-L)/20$ with $L(0)=0$. Incremental secretion per accessible volume is $u=k_L L+k_R v$. For input $u$, the accessible C-peptide increment is the convolution with the two-compartment impulse response

$$
K(t)=0.76\,2^{-t/4.95}+0.24\,2^{-t/32.2}.
$$

The 20-minute response time is fixed by design. The two half-lives and decay fraction are fixed adult reference values drawn from a published application of population C-peptide kinetics. The analysis varies both decay rates together by ±25% and recomputes the fits. Lean integrates the unit drives with 0.25-minute midpoint steps and exact constant-input decay updates. Nonnegative least squares fits the level gain $k_L$ in pmol per mmol per minute and the rate gain $k_R$ in pmol per mmol. A level-only model fixes $k_R$ to zero. The two empirical comparators add either the training cohort’s average increment at each observed minute or a fitted nonnegative multiple of concurrent positive glucose excursion to fasting C-peptide. A fasting comparator adds zero. [Two-compartment kinetics](https://doi.org/10.2337/diab.41.3.368), [Reference half-lives](https://www.jci.org/articles/view/117817), [Level and rate secretion model](https://pmc.ncbi.nlm.nih.gov/articles/PMC5454250/)

## External transfer

Mean absolute errors pool the 30- and 120-minute concentrations in pmol/L. Bias is prediction minus observation for the two-gain model.

| Train → holdout | People | Fasting | Source-time mean | Concurrent glucose | Filtered level | Filtered level and rate | Bias |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Hall → Bath | 49 | 531.44 | 1193.00 | 568.71 | 557.24 | 637.50 | +497.22 |
| Bath → Hall | 40 | 1683.99 | 1173.83 | 1187.41 | 1212.63 | 1109.28 | −1079.72 |

At standard kinetics, the level and rate gains were 53.10 and 636.51 in Hall and 17.32 and 477.47 in Bath. The two design-column cosines were 0.369 and 0.395. Leave-one-person-out refits gave level gain ranges of 51.66–59.49 and 16.19–18.90 respectively. These ranges describe fit sensitivity to deletion and carry no confidence-level interpretation. The gain differences persisted across tested kinetic rates. Using denser measured glucose at Bath reduced the transferred two-gain MAE from 637.50 to 613.59 pmol/L at 30 and 120 minutes. At the additional 60-minute Bath endpoint, the transferred two-gain MAE was 706.18 pmol/L compared with 485.68 for concurrent glucose. The transfer error combines differences in challenge, population, blood sampling conditions and assays.

## Held-out 120-minute mixed-meal measurement

The full model uses two early post-meal C-peptide measurements to fit two nonnegative gains per person. The level-only comparator uses the same early data. The empirical persistence comparator carries the observed 60-minute C-peptide forward. Values are in pmol/L.

| Model | People | MAE | RMSE | Bias |
| --- | ---: | ---: | ---: | ---: |
| Fasting | 49 | 475.06 | 585.08 | −475.06 |
| Carry 60-minute value | 49 | 294.35 | 388.92 | +174.29 |
| Individual filtered level | 49 | 301.42 | 375.00 | +207.44 |
| Individual filtered level and rate | 49 | 247.85 | 361.93 | +101.08 |

The full model’s MAE ranged from 235.58 to 264.31 over the fixed decay-rate perturbations. At the reference kinetics the level gain hit zero for two people and the rate gain hit zero for seven. The two early outcomes give little redundancy for estimating two person-specific gains. Threshold effects, nutrient and incretin effects beyond the measured glucose trajectory, renal clearance and distribution volume remain unresolved by these samples. The endpoint test uses measured glucose through 120 minutes, so its errors apply to an unseen peptide measurement conditional on assayed glucose. Testing a forecast from meal time would require a separate glucose forecast. The cohort gains and time-holdout estimates are assay-response parameters. Individual insulin sensitivity, tissue-specific insulin action, and absolute whole-body secretion rates require additional measurements or assumptions.

## Reproduction

Run from the NutriForm repository root with the usual Lean environment active. The preparation requires Python with `pandas`, `openpyxl`, and `requests`. Downloaded source data are SHA-256 verified and cached below `data/build/`. The versioned outputs contain aggregate results.

```sh
python3 -B scripts/prepare_challenge_dynamics.py
lake build NutriForm.Validation.ChallengeDynamics
cat >/tmp/RunChallengeDynamics.lean <<'LEAN'
import NutriForm.Validation.ChallengeDynamics

def main : IO UInt32 := NutriForm.Validation.ChallengeDynamics.run
LEAN
lake env lean --run /tmp/RunChallengeDynamics.lean
```

[External scores](challenge-dynamics-scores.csv), [pooled gains and deletion sensitivity](challenge-dynamics-fits.csv), [mixed-meal time holdout](challenge-dynamics-time-holdout.csv)
