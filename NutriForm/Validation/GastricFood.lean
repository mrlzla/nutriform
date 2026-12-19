module
public import Std
meta import Std

/-! Food contrasts in directly imaged gastric content-volume half-time.
The outcome is gastric emptying, with separately reported evidence for transport
across foods and variation among participants. -/
public section
namespace NutriForm.Validation.GastricFood

structure Contrast where
  id : String
  study : String
  reference : String
  treatment : String
  referenceT50 : Rat
  treatmentT50 : Rat
  extraKcal : Rat
  thickenedChange : Int
  intactChange : Int
  deriving Repr

def Contrast.observed (c : Contrast) : Rat := c.treatmentT50 - c.referenceT50

/-- Crossed changes in the 500 mL dairy shakes from NTR4573, and changes in
    form in the 178 kcal apple crossover. -/
def calibration : List Contrast := [
  ⟨"shake-energy-thin", "Camps 2016", "thin dairy shake 100 kcal", "thin dairy shake 500 kcal",
    26.5, 69.5, 400, 0, 0⟩,
  ⟨"shake-energy-thick", "Camps 2016", "thick dairy shake 100 kcal", "thick dairy shake 500 kcal",
    41, 81.9, 400, 0, 0⟩,
  ⟨"shake-thickening-100", "Camps 2016", "thin dairy shake 100 kcal", "thick dairy shake 100 kcal",
    26.5, 41, 0, 1, 0⟩,
  ⟨"shake-thickening-500", "Camps 2016", "thin dairy shake 500 kcal", "thick dairy shake 500 kcal",
    69.5, 81.9, 0, 1, 0⟩,
  ⟨"apple-whole-vs-puree", "Krishnasamy 2020", "apple puree", "whole apple with water",
    41, 65, 0, 0, 1⟩,
  ⟨"apple-whole-vs-juice", "Krishnasamy 2020", "apple juice", "whole apple with water",
    38, 65, 0, 0, 1⟩,
  ⟨"apple-puree-vs-juice", "Krishnasamy 2020", "apple juice", "apple puree",
    38, 41, 0, 0, 0⟩]

structure Fit where
  minutesPerKcal : Rat
  thickeningMinutes : Rat
  intactMinutes : Rat
  deriving Repr, DecidableEq

private def slope (feature : Contrast → Rat) (rows : List Contrast) : Rat :=
  (rows.map fun c => feature c * c.observed).sum /
    (rows.map fun c => feature c * feature c).sum

/-- Each training contrast varies at most one feature. The coefficients are
    least-squares slopes through zero on those contrasts. -/
def fit : Fit :=
  ⟨slope (·.extraKcal) calibration, slope (fun c => c.thickenedChange) calibration,
    slope (fun c => c.intactChange) calibration⟩

def Fit.energyOnly (f : Fit) (c : Contrast) : Rat := f.minutesPerKcal * c.extraKcal

def Fit.predict (f : Fit) (c : Contrast) : Rat :=
  f.energyOnly c + f.thickeningMinutes * c.thickenedChange + f.intactMinutes * c.intactChange

/-- Each of these controlled repeat-meal experiments is excluded from fitting.
    For the milk trial, 20 kJ is converted to kcal using 4.184 kJ/kcal. -/
def holdout : List Contrast := [
  ⟨"oat-flakes-vs-flour", "Mackie 2017", "oat flour porridge", "oat flake porridge",
    74, 84, 0, 0, 1⟩,
  ⟨"unblended-vs-soup", "Marciani 2012", "blended chicken and vegetable soup",
    "same solids with water separately", 92, 77, 0, 0, 1⟩,
  ⟨"uht-vs-pasteurized", "Milan 2024", "pasteurized cow milk", "UHT cow milk",
    89, 102, 20 / 4.184, 0, 0⟩,
  ⟨"formula-vs-breast-milk", "Camps 2021", "breast milk", "infant formula in lactating adults",
    75.9, 81, -5.8, 0, 0⟩]

/-- Arm medians with different available sample counts, used to stress-test
    transport from dairy shakes to nonnutritive thickened water. -/
def medianHoldout : Contrast :=
  ⟨"gum-water-high-vs-low", "Marciani 2000", "low-viscosity locust bean gum drink",
    "high-viscosity locust bean gum drink", 17, 19, 0, 1, 0⟩

structure PairSummary where
  sample : String
  n : Nat
  referenceMean : Rat
  treatmentMean : Rat
  pairedMean : Rat
  pairedSD : Rat
  nPositive : Nat
  noChangeMAE : Rat
  energyMAE : Rat
  deriving Repr

/-- Reconstructed from the published paired lines by `scripts/prepare_gastric_food.py`.
    Only aggregate data are embedded. The smaller sample is a post-hoc subgroup. -/
def milkPairs : List PairSummary := [
  ⟨"all complete pairs", 14, 76.06, 81.18, 5.13, 44.85, 10, 34.42, 34.68⟩,
  ⟨"initial gastric volume difference <20 mL", 12, 66.01, 86.07, 20.06, 24.63, 10, 26.08, 26.49⟩]

/-- Averaging contrasts within study first keeps repeated outcomes from one trial
    from increasing its weight. -/
def meanStudyMAE (rows : List Contrast) (prediction : Contrast → Rat) : Rat :=
  let studies := (rows.map Contrast.study).eraseDups
  let studyMAE := studies.map fun study =>
    let inStudy := rows.filter fun c => c.study == study
    (inStudy.map fun c => (c.observed - prediction c).abs).sum / inStudy.length
  studyMAE.sum / studies.length

private def decimal (r : Rat) : String := toString (Float.ofInt r.num / Float.ofNat r.den)

private def printContrast (split : String) (c : Contrast) : IO Unit :=
  IO.println <| String.intercalate "," ([split, c.id, c.study, c.reference, c.treatment] ++
    ([c.referenceT50, c.treatmentT50, c.observed, fit.energyOnly c, fit.predict c,
      (fit.predict c - c.observed).abs].map decimal))

private def printContrastHeader : IO Unit :=
  IO.println "split,id,study,reference,treatment,reference_t50_min,treatment_t50_min,observed_delta_min,energy_only_delta_min,food_model_delta_min,food_model_abs_error_min"

private def printHeldOutSummary : IO Unit := do
  IO.println "metric,studies,zero_change_mae_min,energy_only_mae_min,food_model_mae_min"
  let nStudies := ((holdout.map Contrast.study).eraseDups).length
  IO.println <| String.intercalate "," (["heldout_mean_contrasts", toString nStudies] ++
    ([meanStudyMAE holdout (fun _ => 0), meanStudyMAE holdout fit.energyOnly,
      meanStudyMAE holdout fit.predict].map decimal))

private def printPairSummary : IO Unit := do
  IO.println "sample,n,breast_milk_mean_min,formula_mean_min,paired_delta_mean_min,paired_delta_sd_min,n_formula_slower,zero_change_mae_min,energy_only_mae_min"
  for p in milkPairs do
    IO.println <| String.intercalate "," ([p.sample, toString p.n] ++
      ([p.referenceMean, p.treatmentMean, p.pairedMean, p.pairedSD].map decimal) ++
      [toString p.nPositive, decimal p.noChangeMAE, decimal p.energyMAE])

def run : IO UInt32 := do
  IO.println "term,value"
  IO.println s!"min_per_kcal,{decimal fit.minutesPerKcal}"
  IO.println s!"shake_thickening_min,{decimal fit.thickeningMinutes}"
  IO.println s!"intact_apple_form_min,{decimal fit.intactMinutes}"
  IO.println ""
  printContrastHeader
  for c in calibration do printContrast "calibration_mean" c
  for c in holdout do printContrast "holdout_mean" c
  printContrast "holdout_median" medianHoldout
  IO.println ""
  printHeldOutSummary
  IO.println ""
  printPairSummary
  return 0

/-- Inspect one of the tested food contrasts. These identifiers encode actual
    matched trial portions and preparations. -/
def scenario (args : List String) : IO UInt32 := do
  match args with
  | [] => run
  | [id] =>
    let rows := (calibration.map ("calibration_mean", ·)) ++
      (holdout.map ("holdout_mean", ·)) ++ [("holdout_median", medianHoldout)]
    let some (split, c) := rows.find? (fun (_, c) => c.id == id) | do
      IO.eprintln s!"Unknown digestion comparison '{id}'. Available IDs: {String.intercalate ", " (rows.map fun (_, c) => c.id)}"
      return 2
    printContrastHeader
    printContrast split c
    return 0
  | _ =>
    IO.eprintln "Usage: nutriform personal digestion [comparison-id]"
    return 2

#guard fit == ⟨839 / 8000, 13.45, 25.5⟩
#guard !(calibration.map Contrast.study).any (holdout.map Contrast.study).contains
#guard !(calibration.map Contrast.study).contains medianHoldout.study
#guard meanStudyMAE holdout fit.predict > meanStudyMAE holdout (fun _ => 0)
#guard (holdout.find? (·.id == "unblended-vs-soup")).any (fun c => c.observed < 0 && fit.predict c > 0)
#guard (milkPairs.map PairSummary.n) == [14,12]

end NutriForm.Validation.GastricFood
