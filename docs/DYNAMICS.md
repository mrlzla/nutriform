# Feeding and recovery over time

See also the [combined sugar and food-processing tests](TRANSFER.md) for fructose, HFCS, orange juice, repeated exercise, sleep debt and recovery. The earlier commands below retain their original scope.

The [dynamic engine](../NutriForm/Insulin/Dynamics.lean) updates glucose, glycogen, three lipid stores, circulating VLDL lipid, insulin and a fuel-use target every six hours. Changes in one interval affect subsequent intervals. The [Lean proofs](../NutriForm/Insulin/DynamicsProofs.lean) check energy conservation, storage bounds, feedback direction and a steady reference state.

**[Retrospective calibration and validation](VALIDATION.md)** now covers the marginal liver-delivery coefficients and VLDL clearance. The selected settings failed to improve leave-one-study-out accuracy. `ir dynamic trace 14 400 500/9 500/9 2000 fitted` runs the experimental fit. The results below retain the original settings.

**The default model is synthetic.** The step duration, gains, capacities and routing fractions below are illustrative. No individual trajectory, clinical threshold or ranking of foods is established. The [earlier fixed-flow fits](FEEDING.md) remain available for comparison. Their calibration does not carry over to these equations.

## Run the experiments

From the repository root, build once and run the executable.

```sh
lake build
bin=.lake/build/bin/nutriform
$bin ir dynamic
$bin ir dynamic trace 14 400 500/9 500/9 2000 14
$bin ir dynamic trace 14 400 500/9 500/9 2000 14 fixed-target
$bin ir dynamic csv 14 400 500/9 500/9 2000 14 > trace.csv
```

`trace` and `csv` take the same arguments in order.

| Argument | Meaning |
|---|---|
| Feeding days | Positive integer |
| Carbohydrate, saturated fat, unsaturated fat | Three nonnegative intakes in g/day. Carbohydrate is modeled as glucose equivalents. |
| Demand | Carbohydrate plus fat energy expenditure in kcal/day. Protein intake and oxidation are outside this model. |
| Recovery days | Optional nonnegative integer, default zero. The reference diet resumes without resetting the state. |
| Mode | Optional one-mechanism comparison, default `full`. |

The trace above adds 600 kcal/day of carbohydrate to the reference diet. After 14 days the model contains 8,400 additional kcal. The next 14 days have zero net energy change. Stores continue to redistribute while the total stays constant. Recovery means a return to the reference **inputs**. It does not impose a return to initial weight.

The CSV includes day zero, end-of-day stores and insulin, and daily totals of oxidation, mobilization, export, clearance, glycogen release and de novo lipogenesis (DNL). Displayed values are rounded to two decimals. The text trace prints the exact balance residual. An infeasible sequence exits nonzero. Discard partial output from a failed run.

### Explore the trajectories

Run `python3 scripts/dynamics_report.py` after building, then open `data/build/dynamics.html`. The optional offline chart compares six diets over 14 feeding days and 14 recovery days. The script reads CSV from Lean. Neither Python nor the browser simulates physiology.

| Mode | Change from `full` | What remains active |
|---|---|---|
| `fitted` | Use the Luukkonen-only grid fit. | Other mechanisms remain at reference settings. |
| `fixed-insulin` | Disable glucose-dependent secretion gain | Basal secretion maintains the reference insulin signal. |
| `fixed-target` | Freeze the slow oxidation target at the initial value | Glycogen and insulin still influence fuel use. |
| `no-export` | Set hepatic export limit to zero | Previously circulating lipid can still clear. |
| `low-capacity` | Reduce the glycogen ceiling to its initial level | Glycogen can still be depleted and replenished. |

These switches probe the equations. They are not medical interventions. A changed setting can also disturb the reference equilibrium.

## What changes during one step

```mermaid
flowchart LR
  G["Exchangeable glucose"] --> B["Pancreatic secretion"]
  B --> I["Insulin and clearance"]
  I --> U["Glucose uptake"]
  I --> H["Glycogen release"]
  H --> G
  G --> U
  U --> Y["Glycogen and oxidation"]
  Y --> H
  Y -->|overflow| L["Liver lipid"]
  I --> A["Adipose mobilization"]
  A --> L
  A --> M["Muscle lipid"]
  L --> V["VLDL pool"]
  V -->|clearance| A
  L --> K["Tissue sensitivity next step"]
  M --> K
  K --> U
  K --> H
```

All stocks and transfers below are kcal or kcal per six-hour step unless specified. The CLI divides daily energy among four equal steps using 4 kcal/g carbohydrate and 9 kcal/g fat. The Lean API also accepts arbitrary sequences of `Input` values, for example alternating meals and fasting. This is a coarse time scale. It does not resolve postprandial peaks.

### 1. Pancreatic feedback

The initial exchangeable glucose pool is 40 kcal. With pool G, the pancreas produces an effective appearance rate

$$
B=\operatorname{clip}_{[0,31.8]}\left(10.6\left[1+2(G-40)/40\right]\right).
$$

The next insulin signal is the mean of the previous signal and $B/0.1$. B is in pmol/L/min, clearance is in inverse minutes, and effective insulin I is in pmol/L. The averaging rule is an assumed lag. G represents energy, not a blood concentration. The input to secretion is the preceding glucose state. Dietary carbohydrate first enters the glucose ledger and can change secretion at the next step. For biological context see [Mari et al., glucose control of secretion](https://pubmed.ncbi.nlm.nih.gov/11272182/) and [Dalla Man et al., meal simulation](https://pubmed.ncbi.nlm.nih.gov/17926672/).

The existing `tissueK` function maps current liver and muscle lipid to half-response values. Their ratios to reference values scale the response to I. The separate end-of-run clamp is evaluated at 40 µU/mL. Its glucose flows never enter the feeding ledger.

### 2. Glycogen release, uptake and storage

Let C be dietary carbohydrate energy, Y the combined glycogen pool and $K_H,K_P$ the existing tissue half-response parameters. The insulin-sensitive release target is $50h/(h+I)$, where $h=106K_H/29$. Actual release R cannot exceed Y. The model uses a single exchangeable carbohydrate reserve, so it cannot resolve liver versus muscle glycogen or distinguish glycogenolysis from all sources of glucose production. There is no separate gluconeogenesis pathway.

With effective peripheral action $J=55I/K_P$, uptake U targets $275+0.9(C-250)+(G-40)+(J-106)/4$, bounded between zero and available glucose. The next exchangeable glucose amount is $G+C+R-U$. After carbohydrate oxidation, glycogen retains up to its 2,000 kcal capacity. Energy above that cap enters liver lipid through DNL. This idealized conversion assigns conversion costs to the external demand budget. It does not model molecular stoichiometry or imply that biological DNL occurs only at saturation. [Acheson et al., carbohydrate overfeeding and glycogen](https://pubmed.ncbi.nlm.nih.gov/3165600/)

### 3. Compensatory substrate oxidation

The slow carbohydrate target moves one quarter of the distance toward current intake each step. The controller adds a glycogen correction $(Y-1200)/8$ and an insulin correction $(J-106)/4$. Carbohydrate oxidation is bounded by zero, available carbohydrate and total demand Q. Fat oxidation is the exact remainder. The model can switch fuels at constant demand. It does not estimate adaptive changes in total expenditure. Human overfeeding studies observed changes in both fuel use and expenditure. [Horton et al.](https://pubmed.ncbi.nlm.nih.gov/7598063/)

### 4. Lipid turnover and hepatic export

Reference adipose, liver and muscle stores are 80,000, 600 and 1,000 kcal. VLDL starts at 50 kcal. The following transfers happen each step.

- Liver exports one twenty-fourth of its opening lipid, capped at 40 kcal and available lipid. Half the opening circulating VLDL pool clears into the shared lipid supply. Newly exported lipid cannot clear in the same step. The saturating export rule is motivated by human tracer data. [Fabbrini et al.](https://pubmed.ncbi.nlm.nih.gov/18242210/)
- The initial adipose release signal is $200(106)/(106+I)$, bounded by the available adipose store. Liver receives 8% of saturated fat, 4% of unsaturated fat and 15% of this release. Muscle receives 6% of dietary fat and 10% of the release. These different fat coefficients are **input assumptions**. A separation between the two fat scenarios cannot independently verify them.
- Liver and muscle oxidation targets are the opening tissue lipid times total fat oxidation divided by 30,000 and 10,000 respectively. Each draw is limited to available tissue lipid and remaining oxidation demand. The residual oxidation comes from the shared supply.
- Adipose mobilization can rise above its first insulin-dependent target to cover remaining demand. All unallocated supply returns to adipose. If available adipose lipid cannot cover the required mobilization, the step fails. Internal release and VLDL export never count as new dietary energy. [Human tracer evidence on sources of liver and VLDL lipid](https://pubmed.ncbi.nlm.nih.gov/15864352/)

### Context-dependent scenarios

The usual dynamic protocol has neutral hepatic and peripheral multipliers, zero contraction demand, and the original fat-delivery slopes. The [movement, sleep and drink scenarios](VALIDATION.md) use the same ledger under different explicit assumptions. A contraction target raises the carbohydrate oxidation target within total expenditure and adds one fifth of that target to glucose uptake. For the fitted mode, the hepatic delivery rule is centered on reference intake so that changing the slopes leaves the reference equilibrium intact.

## What the simulation shows

`ir dynamic` starts each diet from the same reference state and reports end stores and average daily flows over 14 days. The 2,000 kcal/day reference supplies equal energy from carbohydrate and fat, with fat split equally between the two classes. Substitution replaces a 600 kcal portion of that background mix with 600 kcal of glucose. The three addition scenarios keep the reference diet and add 600 kcal/day.

| Scenario | Carbohydrate oxidation | Fat oxidation | Liver lipid change |
|---|---:|---:|---:|
| Reference | 1,000.00 | 1,000.00 | 0.00% |
| Glucose substitution | 1,301.17 | 698.83 | −12.87% |
| Glucose added | 1,601.06 | 398.94 | +2.22% |
| Saturated fat added | 999.41 | 1,000.59 | +35.98% |
| Unsaturated fat added | 999.19 | 1,000.81 | +17.46% |

The rates are in kcal/day. In the added-glucose scenario the model first stores carbohydrate, then increases oxidation. By day 14 the full model has 1,176.88 kcal of glycogen. Freezing the slow target gives 2,000 kcal and 167.97 kcal of DNL on that day. Both trajectories store the same total energy.

**The maintenance mismatch remains.** The earlier [constant-flow analysis](FEEDING.md) yielded −33.10% and −16.55% in the illustrative maintenance test. The dynamic substitution yields −12.87%. This is still a sizable modeled decline despite the [Johnston study](https://pubmed.ncbi.nlm.nih.gov/23872500/) reporting stable liver triglycerides under isocaloric feeding. The background diet, replacement rule and rate laws differ across models. A smaller numerical shift does not establish improved predictive accuracy. None of these scenarios is a matched patient-level reconstruction.

## Checked properties

| Lean result | Meaning |
|---|---|
| `reference_step`, `reference_steady` | The reference state persists for any number of steps while turnover continues. |
| `grid_error` | Individual signals quantized to 0.001 incur at most 0.0005 local rounding error. This gives no global accuracy claim. |
| `feedback_mono`, `secretion_mono` | More opening glucose cannot lower insulin or secretion with other inputs held fixed. |
| `export_limits`, `export_mono`, `vldl_balance` | Export is bounded and nondecreasing. It cancels when accounting for liver and circulating lipid together. |
| `carb_limits`, `dnl_iff` | Glycogen stays within capacity and the modeled DNL term turns on exactly when carbohydrate remaining after oxidation exceeds that capacity. |
| `oxidation_balance`, `step_balance`, `run_balance` | Each accepted step and complete accepted schedule account for the full energy budget. |

The invariant sums all three tissue lipid stores, VLDL lipid, glycogen and exchangeable glucose. For any successful schedule,

$$
E_{\rm final}-E_{\rm initial}=\sum_t(C_t+F_t-Q_t), \qquad
\sum_t(\text{carb oxidation}_t+\text{fat oxidation}_t)=\sum_t Q_t.
$$

F is dietary fat energy. The simulation quantizes selected control signals to keep rational denominators manageable and books each realized transfer at exactly the same amount on both sides. Insulin and the fuel-use target carry no energy in the ledger.
