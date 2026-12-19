module
public import NutriForm.Validation.Adipose
public import NutriForm.Validation.Cholesterol
public import NutriForm.Validation.Protein
public import NutriForm.Validation.Ketones
public import NutriForm.Validation.DoseResponse
public import NutriForm.Validation.OrangeInteraction
public import NutriForm.Validation.ApoB
public import NutriForm.Validation.Plaque
public import NutriForm.Validation.DairyMatrix
public import NutriForm.Validation.DairyBalance
public import NutriForm.Validation.Oxidation

/-! All comparisons use the same paired, study-weighted scorer. No outcome
is combined with another outcome or converted to a generic health score. -/
@[expose] public section
namespace NutriForm.Validation.Registry
open Benchmark

/-- A more demanding ablation than a constant high-carb BHB. Assign the
nearest measured Hall diet in carbohydrate energy share. -/
def twoLevel : Suite :=
  let midpoint := (Insulin.Ketones.hallLowCarbFraction + Insulin.Ketones.hallHighCarbFraction)/2
  let change := fun (r : Row) (fraction : Rat) =>
    let c := if fraction ≤ midpoint then Insulin.Ketones.hallLowCarbFraction
             else Insulin.Ketones.hallHighCarbFraction
    {r with baseline := Insulin.Ketones.bhbAt (15/100) c}
  {Ketones.suite with
    name := "Ketones vs nearest diet"
    baselineName := "Nearest Hall carbohydrate anchor"
    train := List.zipWith change Ketones.suite.train
      [Insulin.Ketones.hallHighCarbFraction,Insulin.Ketones.hallLowCarbFraction]
    test := List.zipWith change Ketones.suite.test [755/1000,99/1000,44/100,4/100]
    assumptions := "Same BHB cohorts and bounds. Both comparators see the two measured training arms."}

open HFCSInteraction in
def acuteRow (study arm : String) (g f y : Rat) : Row :=
  let center := DoseResponse.predict g f
  let alternatives := ([0,1/2,1] : List Rat).map fun w => DoseResponse.predictWith w true g f
  ⟨study,arm,y,(fitAdditiveLeastSquares yau).predict g f,center,
    alternatives.foldl min center,alternatives.foldl max center⟩

open HFCSInteraction in
def hfcs : Suite :=
  ⟨"HFCS","First-hour signed glucose iAUC","mmol·min/L","Four-arm additive LS","Nonlinear + mixture",
   [acuteRow "Yau" "water" 0 0 yau.water,acuteRow "Yau" "glucose" pureDose 0 yau.glucose,
    acuteRow "Yau" "fructose" 0 pureDose yau.fructose,
    acuteRow "Yau" "mixture" mixedDose mixedDose yau.freeMixture],
   DoseResponse.holdouts.map (fun h => acuteRow h.label "HFCS" h.glucoseGrams h.fructoseGrams h.observed),
   "Yau anchors with Rumessen and Meyer-Gerspach shapes. Refit mixture at 0, 0.5 and 1 glucose shape blend. Test curves digitized."⟩

open OrangeInteraction in
def juice : Option Suite := do
  let deltas : List Rat := [-1/10,0,1/10]
  let scenarios ← (deltas.flatMap fun x => deltas.map (x,·)).mapM fun (a,b) => refit a b
  let row := fun (r : PeakPair) =>
    let center := predict interaction r
    let alternatives := scenarios.map fun (_,b) => predict b r
    let id := if r.cohort == .garciaConesa then "Garcia-Conesa" else r.label
    Row.mk id r.label r.observed (predict additive r) center
      (alternatives.foldl min center) (alternatives.foldl max center)
  return ⟨"Orange juice","Juice minus matched control glucose peak","mg/dL","Main effects","Hesperidin × dose",
    training.map row, holdout.map row,
    "Refit after shifting each estimated Kerimi contrast by 0 or ±0.1 mmol/L. Baseline fixed. Two test contrasts share a control."⟩

def vascular : Option (List Suite) := do
  guard (DairyMatrix.suites.length == 2)
  let all := Plaque.suites ++ (← ApoB.suites) ++ DairyMatrix.suites ++
    [DairyBalance.suite] ++ Oxidation.suites
  guard (all.all Suite.valid)
  return all

def suites (_ : Unit) : Option (List Suite) := do
  let all := Protein.suites ++ Adipose.suites ++ Cholesterol.suites ++ Ketones.suites ++
    [twoLevel,hfcs,← juice] ++ (← vascular)
  guard (all.all Suite.valid)
  let ids := all.map fun s => (s.name,s.endpoint)
  guard (ids.eraseDups.length == ids.length)
  return all

def conclusion (s : Suite) (scores : Scores) : String :=
  if s.test.all (fun r => r.low == r.high) then
    if scores.model < scores.baseline then "lower (point only)"
    else if scores.baseline < scores.model then "higher (point only)"
    else "tied (point only)"
  else scores.conclusion

end NutriForm.Validation.Registry
