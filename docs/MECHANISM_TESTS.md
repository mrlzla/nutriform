# Which mechanisms improved predictions on excluded studies?

**The omega interaction improved EPA predictions against an additive model in six of eight plasma phospholipid studies. A simpler dietary ratio did better on average.** The interaction worsened DHA error. At 20% simulated training error it was less likely than the additive model to give lower average EPA error. These results leave the default forecasts unchanged.

[Download the offline explorer](https://raw.githubusercontent.com/mrlzla/nutriform/main/docs/mechanism.html) · [Analysis protocol](MECHANISM_PLAN.md) · [166 predictions](mechanism-results.csv) · [Forecast stress tests](mechanism-stress.csv) · [Observed directions](mechanism-directions.csv) · [Omega refits](omega-refits.csv)

## Six extensions

The 166 rows cover 39 model comparisons and 43 distinct held-out study labels. Multiple models reuse the same cohorts. Some labels are laboratory oil assays. The count is not a count of clinical replications. Each test excludes the entire named study from parameter fitting for that prediction. Many use achieved nutrient, body composition or biomarker changes. They test conditional estimates, not predictions made before an intervention starts.

| Extension | Held-out evidence | Result and limit |
|---|---|---|
| [Adipose storage and lipid toxicity](LIPID_CAPACITY.md) | Five study-arm changes in total and visceral fat, three tissue outcomes where available, plus three biopsy cohorts | Redistribution improved 4 of 8 study and tissue comparisons. Adding DAG and ceramide measurements worsened aggregate log error from 0.122 to 0.125 and individual MISTY error from 0.183 to 0.223. No cohort identifies a personal fat storage limit and the entire downstream pathway. |
| [LDL-C versus ApoB](PARTICLE_TRANSPORT.md) | Four statin trials used for fitting, three held out | Log event error was 0.200 for LDL-C, 0.215 for ApoB, 0.287 with composition residuals and 0.309 for ApoB gap × years. Measuring actual cumulative exposure remains different from assuming a constant gap. |
| [Sodium, potassium and blood pressure](SALT_RESPONSE.md) | Seven whole-trial exclusions, 11 contrasts | Adding potassium reduced mean absolute systolic pressure error from 1.85 to 1.73 mmHg. It improved four studies and missed the direction in Berry. Sweat losses, renal balance and sensitivity multipliers are scenario calculations. |
| [Oil processing](OIL_PROCESSING.md) | Four comparisons of industrial and laboratory assays | Extraction tied the baseline. Refining reduced error from 45.24 to 41.33 percentage points of crude tocopherols. Heat reduced error from 45.42 to 35.87 points of fresh tocopherols, while overpredicting losses with oil replenishment. Light exposure had the wrong sign on the one storage holdout. No disease risk was fitted from chemistry. |
| [Omega-6 and omega-3](OMEGA_RESPONSE.md) | Eight omitted plasma phospholipid studies, two red-cell transfers, a separate plasma trial and additional precursor/mediator tests | The interaction reduced EPA log error from 0.242 to 0.226 but raised DHA error from 0.137 to 0.150. The ALA/LA ratio scored 0.212 for EPA. At fixed ALA, the held-out high-LA trial gave an EPA ratio of 0.70 versus 0.652 predicted. There is no identified optimal intake ratio. |
| [Clinical intervention tests](PARTICLE_TRANSPORT.md) | Seven excluded nonstatin trials, including four with systolic pressure | Adding pressure improved on ApoB alone in all four but still missed the adverse direction in ILLUMINATE. In this subset no change had lower error than the combined model. No causal mediation or individual risk follows. |

## Three different sensitivity questions

### 1. Does a study direction persist?

The following descriptive screens use one vote per study. A tie is a loss of majority. Support must persist when any one study is removed and retain a strict majority with at least 90% probability under independent reversals. These rows use observed signs and do not require a separate forecasting win. They are distinct from the [56-cohort comparison](EXPANDED.md), which used a different panel and an additional holdout-agreement requirement.

| Observed question | Supporting / total | 5% | 10% | 15% | 20% |
|---|---:|---:|---:|---:|---:|
| Higher LA, lower EPA at comparable ALA | 3/3 | **99.28%** | **97.20%** | **93.93%** | 89.60% |
| Higher ALA, higher EPA in plasma phospholipids | 6/8 | **97.02%** | **90.46%** | 82.63% | 74.71% |
| Higher ALA, higher DHA in plasma phospholipids | 3/8 | 1.95% | 6.15% | 10.97% | 15.74% |
| Sodium and systolic pressure move together | 6/6 | **99.78%** | **98.42%** | **95.27%** | **90.11%** |
| Statin holdouts with lower ApoB and fewer events | 3/3 | **99.28%** | **97.20%** | **93.93%** | 89.60% |
| Nonstatin holdouts with lower ApoB and fewer events | 4/6 | 83.13% | 71.20% | 62.64% | 56.32% |
| Refining reduces tocopherol concentration | 2/2 | **90.25%** | 81% | 72.25% | 64% |
| Heating reduces tocopherol concentration | 2/2 | **90.25%** | 81% | 72.25% | 64% |

The DHA row had no initial majority for an increase. Reversals can occasionally create one. Sodium uses the six trials with a sodium intervention or substitute, excluding potassium-only contrasts. Several changed both electrolytes, so this cannot isolate the sodium effect. The nonstatin row excludes dalcetrapib, with negligible ApoB change. Ratios near one count as signs even when their uncertainty includes one. The oil rows test measured tocopherol content only. Assay-specific response variation, study overlap, dependence within a research program and reporting bias limit interpretation. These are exploratory checks without multiplicity adjustment.

### 2. Would the better forecast still win if a test result were reversed?

The [Lean comparison](../NutriForm/Validation/MechanismChecks.lean) averages absolute errors across repeated contrasts within each study before comparing models. It reverses all held-out outcomes in one study together, keeping predictions fixed. Log ratios and differences change sign. A percent change inverts its underlying ratio, so −50% becomes +100%. A win counts as **directional** only if the extended model would lose on the reversed outcome. The rule requires a strict majority of directional wins after any one omission, at least 90% probability of that majority under reversals, lower mean error both originally and under the scenario, and lower original error than predicting no change. A single validation study cannot pass.

**No model comparison passes at any tested error rate, including 0%.** Until 21 December 2026 the rule counted every win and labelled six comparisons as passing at 5%. The table shows why they no longer do. The extended red-cell models beat their baselines even with the outcome sign flipped, because they predict smaller changes. Those wins carry no information about direction. The change was made after seeing the results and only tightens the rule.

| Comparison | Studies | Wins | Directional wins | Extended error | No-change error |
|---|---:|---:|---:|---:|---:|
| `omega-epa-PL` | 8 | 6 | 4 | 0.226 | 0.488 |
| `omega-epa-RBC` | 2 | 2 | 0 | 0.215 | 0.404 |
| `omega-epa-RBC-LA` | 2 | 2 | 0 | 0.285 | 0.404 |
| `cetp-pressure` | 4 | 4 | 2 | 0.115 | 0.092 |
| `cetp-combined` | 4 | 4 | 3 | 0.115 | 0.092 |
| `lipid-capacity-adipose` | 2 | 2 | 1 | 0.604 | 0.413 |

The omega models still predict EPA changes much better than no change. The unresolved question is whether the interaction improves on the simpler model. For CETP drugs and adipose tissue, predicting no change was more accurate than either model.

Suffixes in the ledger identify the two models. The bare EPA and DHA outcomes compare additive versus interaction. The `-LA` rows compare ALA alone versus additive. The `-competition` rows compare the dietary ratio versus a saturable conversion hypothesis. PL, RBC and plasma refer to different measurements. For the other families, see the linked reports above. A negative log ratio indicates a decrease. No errors are pooled across different outcomes or units.

### 3. What if calibration data are wrong?

The [independent omega audit](../scripts/mechanism_audit.py) refits the models across all 256 whole-study error assignments while leaving the test observations unchanged. At 5%, 10%, 15% and 20% the chance of lower average EPA error from the interaction versus the additive model is 78.51%, 63.14%, 52.70% and 46.14%. None reaches 90%. The [detailed report](OMEGA_RESPONSE.md) explains the different denominators. Calibration-error refitting here covers the omega PL models, while the other model families have the held-out reversal test. The assumed rates are stress settings. They do not measure error prevalence in the literature.

## Reproduce

On the build server, from the repository root:

```sh
lake build
lake test
nf=.lake/build/bin/nutriform
"$nf" claims reliability mechanisms > data/build/mechanism-results.csv
"$nf" claims reliability mechanism-stress > data/build/mechanism-stress.csv
python3 -B scripts/mechanism_audit.py
python3 -B scripts/mechanism_report.py
PYTHONPATH=scripts python3 -B -m unittest test_mechanism_checks
```

Opt-in replay from pinned publications uses `python3 -B scripts/replay_omega_sources.py` and `python3 -B scripts/audit_lipid_capacity.py --ledger docs/mechanism-results.csv`. Add `--offline` with the cached inputs. [Tests](../scripts/test_mechanism_checks.py) cover cohort exclusions, exact reversal enumeration, independent omega, particle, pressure, sodium and oil checks, and reproduction of the explorer. These are numerical tests. The new fitted forecasts do not have formal whole-model error bounds.
