# Glucose, fat type and energy surplus

See also the [combined sugar and food-processing tests](TRANSFER.md) for fructose, HFCS, orange juice, repeated exercise, sleep debt and recovery. The earlier commands below retain their original scope.

For time-varying metabolism, see [Feeding and recovery over time](DYNAMICS.md). That model accepts daily diet and expenditure inputs, updates stores every six hours and retains state across diet changes.

**Two models can reproduce the same three liver-fat changes and still disagree on whether pure glucose increases liver lipid.** NutriForm proves this by constructing both models in Lean. The agreement concerns a small set of group estimates. Neither fit is ready to predict a person's metabolic response.

## Reproduce the comparison

```sh
lake build
bin=.lake/build/bin/nutriform
$bin ir fit
$bin ir fit 20
$bin ir transfer 600
$bin ir feed 14 600 0
$bin ir feed 14 600 600
$bin ir mix 7 100 50 10 20
```

| Command after `ir` | Inputs and interpretation |
|---|---|
| `fit [ERROR]` | Replay the three overfeeding targets and test an equal liver response across the two fat arms. ERROR is a hypothetical maximum discrepancy in percentage points per arm. |
| `transfer KCAL` | Compare pure glucose substitution at maintenance with the same glucose packet fully retained for 14 days. KCAL is a scenario input. |
| `feed DAYS PACKET_KCAL NET_SURPLUS` | Compare glucose, saturated fat, unsaturated fat and mixed sugars. Both energy arguments are in kcal/day. `feed` alone uses 14 days, 600 kcal/day and 600 kcal/day net. |
| `mix DAYS NET_SURPLUS GLUCOSE_G SFA_G UFA_G [MIXED_SUGARS_G]` | Supply daily grams for a mixture. The example above provides 470 kcal/day with a net surplus of 100 kcal/day. |

A packet is the portion of a background diet that changes. At zero net surplus it displaces the same energy elsewhere in the diet. At full surplus the model assumes the entire packet contributes to stored energy. The intermediate case splits these possibilities. The composition of displaced food and any change in expenditure are unspecified. These experiments can separate inputs **within the model**. They cannot establish an isolated nutrient effect in people.

## What was measured and what was fitted

In a randomized three-week study of 38 participants with overweight, the test foods supplied 1,000 additional kcal/day. The trial compared foods rich in saturated fat, foods rich in unsaturated fat and simple sugars. It did not include a pure-glucose arm. [Luukkonen et al., Study Design, Results and Figure 2](https://pmc.ncbi.nlm.nih.gov/articles/PMC7082640/)

| Arm | Modeled packet | Reported relative liver triglyceride change | Release fit | Split fit | Equal liver model |
|---|---|---:|---:|---:|---:|
| Saturated-fat-rich | 76% saturated, 24% unsaturated fat | +55% | +55% | +55% | +35% |
| Unsaturated-fat-rich | 21% saturated, 79% unsaturated fat | +15% | +15% | +15% | +35% |
| Simple sugars | Mixed-sugar input | +33% | +33% | +33% | +35% |

The first two rows idealize the supplements using the published fatty-acid proportions. Foods such as cheese and nuts contain other constituents. The trial measured intrahepatic triglyceride content by magnetic resonance spectroscopy. The fit assumes a fixed reference liver size, proportionality between the measured relative change and the modeled lipid energy change, equal starting stores and complete retention of the prescribed extra energy. These are strong assumptions. Matching all three target means is an in-sample calculation.

- **Release** routes the entire difference between the two fat arms through changes in adipose fatty-acid release. Both dietary fats have the same direct hepatic retention coefficient.
- **Split** routes half that difference through release and half through different direct retention coefficients. The split is a chosen sensitivity parameter. The data do not determine it.
- **Equal liver** retains 1% of the net surplus in liver irrespective of composition. The remaining compartments still respond to composition. Under equal energy retention and starting conditions, *any* common liver prediction requires at least 20 percentage points of allowed discrepancy in each fat arm to cover both 55 and 15. The midpoint is 35. This is a deterministic sensitivity result, not a significance test.

The calibration uses a second observation. During hyperinsulinemia, glycerol appearance changed from 2.08 to 2.31 in the saturated-rich group and from 2.59 to 2.14 µmol/kg/min in the unsaturated-rich group. Basal glycerol appearance showed no significant change. NutriForm fits the **difference in proportional changes under insulin**. It assumes this contrast can inform daily mobilization. It does not fit the absolute glycerol fluxes. Both fitted models share the same lipolysis contrast and differ in how much released energy the liver retains. The reported 98% increase in a tracer measure of de novo lipogenesis in the sugar arm is distinct from the daily retained lipid energy used here. [Luukkonen et al., Lipolysis and De Novo Lipogenesis](https://pmc.ncbi.nlm.nih.gov/articles/PMC7082640/)

## A test outside the calibration data

Johnston et al. studied 32 centrally overweight men. The two-week isocaloric glucose and fructose periods showed stable liver triglyceride concentrations. In the hypercaloric period, the glucose group showed a mean absolute liver triglyceride increase of 2.05 percentage points. The between-sugar comparison was not statistically significant. [Johnston et al., Design and Results](https://pubmed.ncbi.nlm.nih.gov/23872500/)

The following are **simulated relative changes**. The glucose amounts are illustrative. We did not measure net energy retention for the trial participants. Comparing the direction avoids equating absolute concentration points with relative changes in stored energy.

| Daily glucose packet | Assumed net surplus | Release | Split |
|---|---:|---:|---:|
| 600 kcal | 0 kcal | −33.10% | −16.55% |
| 600 kcal | 600 kcal | −9.91% | +1.96% |
| 1,000 kcal | 1,000 kcal | +1.15% | +12.09% |

Both fits produce large maintenance drops in the first scenario. This conflicts qualitatively with the study's description of stability. At the second scenario only the split fit reproduces the direction of the reported hypercaloric change. At the third both do. The mismatch is a reason to challenge the extrapolation of insulin-suppressed release to daily storage, the assumed replacement diet and the absence of compensating changes in lipid export. Selecting whichever scenario matches a study would not validate it.

A separate eight-week overfeeding trial found a greater liver-fat increase with palm-oil muffins than with sunflower-oil muffins. That directional comparison is consistent with the training contrast. Its mixed muffins, dose adjustment, participants and duration differ. The liver-fat response alone does not determine the insulin-resistance response. [LIPOGAIN-2](https://pubmed.ncbi.nlm.nih.gov/31369090/)

## Executable mechanism

```mermaid
flowchart TD
    G["Glucose and mixed sugars"] --> S["β-cell secretion"]
    S --> I["Effective insulin after clearance"]
    I --> R["Adipose lipolysis"]
    F["Saturated and unsaturated fat"] --> R
    G --> D["Retained DNL and spared fat oxidation"]
    F --> P["Dietary fat retained"]
    E["Net surplus"] --> D
    E --> P
    P --> L["Liver and muscle lipid balance"]
    D --> L
    R --> L
    L --> A["Adipose balance by conservation"]
    L --> K["Separate tissue K50 shifts"]
    K --> C["Hepatic output and disposal at fixed clamp insulin"]
```

### Pancreatic secretion and lipolysis

[Feeding.lean](../NutriForm/Insulin/Feeding.lean) treats the feeding period as a constant daily block. Let G, S, U and M be daily grams of glucose, saturated fat, unsaturated fat and mixed sugars. Test energy is $P=4(G+M)+9(S+U)$. For the default secretion model,

$$
g=G+M/2,\quad B=10.6+21.2\frac{g}{125+g},\quad I=B/0.1.
$$

B is an effective insulin appearance rate per distribution volume (pmol/L/min). I is the steady concentration in pmol/L. The model uses a daily intake stimulus, synthetic half-response and constant clearance. It has no pulsatile secretion or glucose feedback. Human studies support dose-dependent secretion and also show that clearance varies with dose. [Oral and intravenous glucose study](https://pubmed.ncbi.nlm.nih.gov/3279811/)

For a tilt parameter t and fat imbalance $z=9(S-U)/P$, mobilization is

$$
R=200(1+tz)\frac{106}{106+I}.
$$

The 106 pmol/L half-suppression landmark comes from a human insulin-infusion study. The 200 kcal/day scale is synthetic. The tilt is the difference of the two measured relative glycerol changes divided by the difference in z between training arms. A value of R equal to 100 is the model's reference release. [Regulation of free fatty acid metabolism by insulin](https://pubmed.ncbi.nlm.nih.gov/1476178/)

### Net partition and conservation

For daily surplus E between 0 and P, multiply packet energy components by $E/P$. Retained saturated and unsaturated energies are $9S E/P$ and $9U E/P$. The glucose and mixed sugar contributions are split into retained energy from de novo lipogenesis (DNL) and background fat spared from oxidation. The stipulated retained DNL fractions are 5% and 10%, respectively. This assumes unchanged glycogen and sufficient background fat to displace. At zero surplus, net retained DNL is zero by construction. Gross biological synthesis can still occur.

The four streams sum to E. A weighted share of each enters liver, plus a weighted share of $R-100$. Muscle receives 1% of the two retained dietary fat streams and spared fat, plus 2% of $R-100$. The adipose change is E minus the liver and muscle changes. Thus released fatty acids redistribute stored energy without creating energy. The liver and muscle pools track latent lipid energy, with no empirical estimate of their initial sizes. The reference values are 80,000, 600 and 1,000 kcal for adipose, liver and muscle. Negative end stores invalidate a run. The model does not extrapolate deficits or account for turnover of other tissues.

The [older capacity model](INSULIN.md) and this partition model are alternative energy ledgers. Adding them would double-count the same surplus. This model reuses the established fixed-glucose clamp equations, with a separate K50 for each tissue multiplied by one plus half its fractional lipid change. That last relationship is synthetic. The daily insulin signal in pmol/L and the imposed clamp concentration of 40 µU/mL are separate quantities. None of the three liver-fat endpoints calibrates the K50 shifts or the muscle equations.

### Fitting the alternative pathways

[Calibration.lean](../NutriForm/Insulin/Calibration.lean) converts each relative target to daily liver energy change using the reference pool and duration. It solves the line through the two fat-rich points in z. Its intercept sets the common retention coefficient, its slope is split between direct uptake and mobilization, and the sugar endpoint determines the remaining DNL coefficient. The fitter rejects infeasible routing fractions. The two fits are examples from a family. Exact rational arithmetic preserves the displayed targets without implying the empirical inputs are exact.

[FeedingProofs.lean](../NutriForm/Insulin/FeedingProofs.lean) checks the following results.

| Theorem | Guarantee |
|---|---|
| `matched_energy`, `partition_exact`, `feed_balance` | Equal packet calories, non-duplicated substrate energy, valid pools, full energy balance and bounded clamp fluxes. |
| `secretion_mono`, `suppress_release` | The secretion response is nondecreasing. At fixed maximum release, more insulin weakly suppresses lipolysis. |
| `calibration_replay`, `glycerol_contrast` | Both fits reproduce the three transcribed means and use the measured contrast in proportional glycerol changes. |
| `common_threshold` | A common fat-arm prediction requires at least 20 points of symmetric discrepancy. |
| `no_unique_transfer`, `glucose_sign_not_identified` | The training targets determine neither the maintenance response to the saturated-rich mixture nor the sign under 600 kcal/day of fully retained glucose. |
| `glucose_cutoff_iff` | The full-retention glucose sign change follows analytically from each model's parameters. |

For a pure glucose packet of $x>0$ kcal/day fully retained, define $b=(19r_{\rm spared}+r_{\rm DNL})/20$ and let q be the hepatic share of released energy. The modeled daily liver change is

$$
x\left(b-\frac{100q}{500+2x}\right).
$$

For positive b its sign switches at $(100q/b-500)/2$. The CLI displays this boundary to make sensitivity visible. These are properties of the proposed equations. **They are not safe intake limits or dietary recommendations.**

To distinguish the fits in people, collect matched-energy and maintenance data with actual intake and expenditure, isotope-resolved fatty-acid delivery to liver, lipid export, DNL, tissue lipid measurements and simultaneous tracer clamps. Pure glucose and simple-sugar mixtures need separate interventions.
