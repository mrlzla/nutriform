# Insulin resistance under controlled energy and insulin inputs

See [physiological parameter identification](PHYSIOLOGY.md) for the separate oral test, insulin suppression, tracer and C-peptide fits. The energy-storage illustration below retains its original assumptions.

See also the [combined sugar and food-processing tests](TRANSFER.md) for fructose, HFCS, orange juice, repeated exercise, sleep debt and recovery. The earlier commands below retain their original scope.

For time-varying metabolism, see [Feeding and recovery over time](DYNAMICS.md). That model accepts daily diet and expenditure inputs, updates stores every six hours and retains state across diet changes.

**Can the same energy surplus yield different glucose responses?** NutriForm compares three explicit hypotheses about stored energy. It separately models how insulin suppresses hepatic glucose production (HGP) and stimulates peripheral glucose disposal. The model also asks which measurements can distinguish those mechanisms.

The equations are a simplified research model for testing conditional arguments. They use human dose-response landmarks alongside synthetic parameters. They have no clinical calibration for predicting an individual's sensitivity, disease risk or treatment.

## Run the experiment

From the repository root, run `lake build` and `lake exe nutriform ir`. After building, the following commands use the local executable directly.

```sh
bin=.lake/build/bin/nutriform
$bin ir run 6 2500 2000 2000 400 40
$bin ir run 6 2500 2000 4000 600 40
```

Both experiments have six days of 2,500 kcal intake and 2,000 kcal expenditure per day, followed by a fixed-glucose probe at 40 µU/mL of insulin. The first permits 2,000 kcal of additional adipose storage with a daily limit of 400 kcal. The second raises those limits to 4,000 kcal and 600 kcal/day.

| Assumed driver of resistance | First scenario HGP | Disposal | Required infusion | Second scenario required infusion |
|---|---:|---:|---:|---:|
| Neither pool | 0.62 | 4.29 | 3.67 | 3.67 |
| Only energy outside the modeled adipose pool | 1.31 | 2.81 | 1.50 | 3.67 |
| All stored energy | 1.66 | 1.74 | 0.09 | 0.09 |

These are synthetic glucose fluxes in mg/kg/min, rounded after computation. In both scenarios, 3,000 kcal accumulate. In the first, 1,000 kcal remain outside the modeled adipose pool. In the second, the entire increment fits. Only the overflow hypothesis changes its prediction when storage limits change at fixed total energy. This provides a way to distinguish the hypotheses in the model. It does not show which mechanism dominates in people.

```mermaid
flowchart TD
    E["Intake minus expenditure"] --> B["Partition stored energy"]
    A["Adipose capacity and daily throughput"] --> B
    S["Optional storage-period insulin and adipose K50"] --> A
    B --> F["Adipose increment"]
    B --> O["Other stored energy"]
    F --> D["Choose zero, other, or total as the driver"]
    O --> D
    D --> H["Hepatic K50"]
    D --> P["Peripheral K50"]
    I["Imposed clamp insulin"] --> G["Hepatic glucose production"]
    I --> U["Glucose disposal"]
    H --> G
    P --> U
    G --> R["Required infusion = disposal − production"]
    U --> R
```

## Energy partition and adipose storage

[Storage.lean](../NutriForm/Insulin/Storage.lean) works in increments relative to a reference state. A is adipose energy and O is the remaining tracked energy. Both are nonnegative. Capacity C is an upper bound on A. The daily net deposition limit L is distinct from capacity. For a block of n days with constant intake and expenditure,

$$
E=n(\mathrm{intake}-\mathrm{expenditure}),\qquad
D=\min(E,nL,C-A)\quad\text{when }E\ge0.
$$

Then $A'=A+D$ and $O'=O+E-D$. For a deficit, the model draws on O first and then A. This order is stipulated. A deficit exceeding the available increments is rejected. CLI runs start at zero increment, so a standalone deficit needs a nonzero starting state or an earlier surplus in the Lean API.

`run` accepts successive blocks. Here six surplus days followed by three deficit days leave 1,500 kcal in A and zero in O.

```lean
import NutriForm
open NutriForm.Insulin

example : run ⟨2000,400⟩ empty [(⟨2500,2000⟩,6), (⟨1500,2000⟩,3)] =
    some ⟨1500,0⟩ := by decide +kernel
```

[StorageProofs.lean](../NutriForm/Insulin/StorageProofs.lean) proves conservation across every accepted schedule, $A'+O'=A+O+\sum E$, capacity compliance and nonnegativity. `overflow_iff` proves that O grows under nonnegative E exactly when E exceeds either available space or total throughput.

**O is a bookkeeping residual.** It could include glycogen or other stores. The model does not equate it with measured liver fat, muscle lipid or a circulating fatty acid concentration. The connection to insulin resistance is a hypothesis that can be switched off. In an eight-week overfeeding study, sensitivity fell and intrahepatic lipid increased, but baseline adipocyte size did not predict ectopic accumulation as a simple capacity interpretation might suggest. [Johannsen et al.](https://pubmed.ncbi.nlm.nih.gov/25011943/)

### Insulin-dependent adipose throughput

The optional `buffer` experiment replaces a directly supplied L with

$$
L=L_{\max}\frac{I_A}{I_A+K_A}.
$$

$I_A$ is an effective insulin exposure during storage in µU/mL. Higher $K_A$ means a weaker response at the same exposure. This saturating expression is a modeling choice motivated by human observations of insulin-stimulated adipose retention. It combines multiple pathways into one net storage term. [Human adipose fatty-acid flux study](https://pubmed.ncbi.nlm.nih.gov/8166251/)

```sh
# Days, intake, expenditure, capacity, ceiling, adipose K50, storage insulin, clamp insulin
$bin ir buffer 6 2500 2000 4000 800 30 30 40
$bin ir buffer 6 2500 2000 4000 800 90 30 40
```

Raising adipose K50 from 30 to 90 reduces the effective limit from 400 to 200 kcal/day. The outside pool rises from 600 to 1,800 kcal. `buffer_resistance` and `storage_limit_order` prove the direction of these effects at fixed exposure, starting stores and surplus. The clamp insulin is a separate input.

## From energy to liver and peripheral insulin responses

[Response.lean](../NutriForm/Insulin/Response.lean) uses two half-response concentrations, $K_H$ and $K_P$. Larger values represent reduced sensitivity. For either tissue $j$,

$$
 K_j=K_{j,0}(1+g_j X/1000),
 \qquad X\in\{0,O,A+O\}.
$$

Each nonnegative gain $g_j$ specifies the fractional change per 1,000 kcal of driver. Zero gain disables that tissue's response to stored energy. The control keeps the baseline sensitivities even if energy accumulates. The model is memoryless given the stores. A fall in X immediately removes the corresponding shift.

```sh
# Days, intake, expenditure, capacity, daily limit, clamp insulin, liver gain, peripheral gain
$bin ir run 6 2500 2000 2000 400 40 1 0
$bin ir run 6 2500 2000 2000 400 40 0 1
# Direct clamp with hepatic K50, peripheral K50 and insulin
$bin ir clamp 29 55 40
```

Under fixed glucose and imposed insulin I, the response equations are

$$
H=H_{\max}\max(0,1-I/(2K_H)),\qquad
R_d=R_0+R_{\mathrm{reserve}}\frac{I^2}{I^2+K_P^2}.
$$

H is hepatic glucose production. $R_d$ is modeled whole-body disposal with an insulin-independent component and a peripheral stimulated component. The model omits renal glucose production, oral appearance and urinary losses during the probe. It does not infer a skeletal-muscle-specific flux directly from whole-body measurements. The glucose pool changes at rate $GIR+H-R_d$. Holding it constant requires $GIR=R_d-H$. A negative result indicates that simple nonnegative glucose infusion cannot balance the modeled pool.

| Input | Default | Basis |
|---|---:|---|
| Hepatic and peripheral half-response | 29 and 55 µU/mL | Reported half-maximal landmarks in 15 healthy volunteers. [Rizza et al.](https://pubmed.ncbi.nlm.nih.gov/7018254/) |
| Maximum production, basal disposal, stimulated reserve | 2, 1, 9.5 mg/kg/min | Illustrative. The disposal ceiling of 10.5 falls within the published 10–11 range. The split and curve shapes are assumed. |
| Hepatic and peripheral gains | 1 and 0.5 | Synthetic fractional shifts per 1,000 kcal. No conversion to a human resistance estimate is established. |
| Capacity and throughput in demo | 2,000 kcal and 400 kcal/day | Synthetic. Intended to make both constraints visible. |

The clipped hepatic line predicts full suppression at 58 µU/mL with the reference value, close to the roughly 60 µU/mL reported in the study used to choose the landmark. That comparison is not independent validation. The peripheral activation uses a Hill exponent of two. This model takes inspiration from [published tissue-specific models](https://pmc.ncbi.nlm.nih.gov/articles/PMC4949305/) but does not reproduce their full differential equations.

[ResponseProofs.lean](../NutriForm/Insulin/ResponseProofs.lean) proves the half-response interpretation, output bounds, steady-state condition and direction of change under an increasing resistance signal. `simulate_invariants` connects admissible energy schedules to valid half-response values and glucose fluxes. The glucose probe reads out the slower energy state. Its fluxes are not added a second time to energy intake.

## What a clamp can identify

Run `lake exe nutriform ir paired`. The two constructed examples share insulin 40 µU/mL and a common flux scale of 2, 1 and 5 mg/kg/min. The smaller stimulated reserve is specific to this example.

| Case | Hepatic K50 | Peripheral K50 | HGP | Disposal | Required infusion |
|---|---:|---:|---:|---:|---:|
| Higher hepatic K50 | 80 | 40 | 1.5 | 3.5 | 2 |
| Higher peripheral K50 | 20 | 80 | 0 | 2 | 2 |

`infusion_not_identifying` rules out any function that always recovers both half-responses from a single infusion rate. The same infusion balances two different internal flux pairs. Measuring production independently, for example with a tracer, separates these cases. `tracer_identifies` proves uniqueness of both parameters given exact production and infusion at positive insulin, **provided production is still positive and the scales are known**. With complete hepatic suppression, `saturation_masks_liver_effect` shows why even a tracer may fail to identify $K_H$. A lower insulin step could restore information.

## Human data as a check on assumptions

[Brøns et al., Table 2, Figure 2 and Results](https://pmc.ncbi.nlm.nih.gov/articles/PMC2697306/) studied 26 young men in a randomized crossover. Five days of a high-fat diet supplying 50% excess calories were compared with control. The authors reported a 26% increase in fasting HGP. Mean fasting insulin was 31.4 vs 43.4 pmol/L (p = 0.07). During insulin stimulation, whole-body disposal was 12.23 vs 11.78 mg/kg **fat-free mass**/min (p = 0.41). The absence of a significant difference in disposal does not establish equality.

The `study` check uses a deliberately strong bridge. Treat the displayed fasting group means as representative single responses, keep maximal hepatic production fixed, and assume the same normalized suppression curve applies despite changes in fasting glucose and other regulators. Then higher production requires

$$
  K_{H,\mathrm{overfed}}/K_{H,\mathrm{control}}
  > 43.4/31.4=217/157.
$$

That is a **conditional requirement of the model**. It is not a measured 38% change in human sensitivity. In particular, applying a nonlinear function to a group mean can differ from averaging individual responses. The ratio uses identical units on both sides. The fasting means in pmol/L are never inserted into the synthetic clamp in µU/mL. This comparison cannot isolate fat composition from energy surplus.

```sh
$bin ir study
$bin ir study 25 6
$bin ir study 26 6
$bin ir study 25 6.01
```

The first bound is absolute discrepancy in the HGP increase, in percentage points. The second bounds each fasting insulin mean separately in pmol/L. The observed directions are guaranteed together exactly when the first bound is below 26 and the second is at most 6, for nonnegative bounds. Under those conditions, a fixed hepatic response conflicts with the observations given the bridge. At a 26-point error zero HGP increase is possible. Beyond 6 pmol/L per mean, insulin could have decreased. These budgets are hypothetical and are not confidence intervals. [Executable experiments](../NutriForm/Insulin/Experiments.lean) · [Identification and sensitivity proofs](../NutriForm/Insulin/ExperimentsProofs.lean)

## Composition-specific extension

[The feeding model](FEEDING.md) replaces the two storage pools above with explicit adipose, liver and muscle lipid balances. It includes a pancreatic secretion response and insulin-suppressed adipose lipolysis. Run `ir fit` for two competing fits and `ir transfer 600` to see why their agreement on mixed sugars does not identify a pure-glucose response.

## Scope of use

The controlled inputs make competing hypotheses inspectable. The original capacity model does not generate insulin secretion, fasting glucose, feedback from adipose lipolysis, tissue-specific ectopic deposition or a disease trajectory. It cannot answer whether glucose or dietary fat alone causes insulin resistance. To assess that question empirically, compare matched-energy substitutions with measured storage, independently measured production and disposal, multiple insulin levels and held-out participants. Fit the gains and validate the shape assumptions before using predictions outside the synthetic examples.
