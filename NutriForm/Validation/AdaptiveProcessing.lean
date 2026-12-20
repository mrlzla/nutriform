module
public import NutriForm.Validation.AdaptiveEnergy
public import NutriForm.Validation.AppetiteDynamics
public import NutriForm.Validation.MitoAdaptation
public import NutriForm.Validation.DietaryGlycation
public import NutriForm.Validation.InflammatoryFeedback
public import NutriForm.Validation.ProcessingHealth

/-! Side-by-side forecasts. Avoid double-counting the energy effects of a
    whey bolus and the overall dietary protein share, or inferring clinical
    outcomes from ingredients in the absence of a calibrated link. -/
@[expose] public section
namespace NutriForm.Validation.AdaptiveProcessing
open Benchmark ProcessingBody

/-- Decompose the fasting score. The pooled test alone hides sign reversals. -/
def fastingByHormone (h : AppetiteDynamics.Hormone) : Suite :=
  let orig := AppetiteDynamics.hormoneSuite
  let select := fun (rows : List AppetiteDynamics.HormoneVisit) =>
    (rows.filter (·.hormone == h)).map AppetiteDynamics.hormoneRow
  {orig with name := "Fasting " ++ h.label
             train := select AppetiteDynamics.hormoneCalibration
             test := select AppetiteDynamics.hormoneHoldout}

/-- Compare adaptation with the historical projection without giving either
    model the reported intake of a test group. Both use the Hall contrast. -/
def blinded (src : Suite) (get : MassChange → Rat) : Option Suite := do
  let hall := get (ProcessingBody.project 14 ProcessingTrials.hall)
  let adaptive := fun days => get (AdaptiveEnergy.project days ProcessingTrials.hall)
  let y := adaptive 14
  let anchor := Row.mk "Hall 2019" "UPF intake anchor" hall hall y y y
  let rows ← src.test.mapM fun r => do
    let days ← match r.study with
      | "Hamano 2024" => some 7
      | "UPDATE 2025" => some 56
      | _ => none
    let estimated := adaptive days
    return {r with baseline := get (ProcessingBody.project days ProcessingTrials.hall)
                   predicted := estimated, low := estimated, high := estimated}
  return {src with name := src.name ++ " with fixed intake"
                   train := src.train ++ [anchor], test := rows
                   assumptions := "Both forecasts use 508 kcal/day from Hall. Only duration and contrast type enter from each excluded trial."}

/-- Same excluded CRP endpoint as ProcessingHealth. Reuse the two-stage
    comparator and replace only its weight projection. -/
def update (energyTraining : List Row) (diary : Bool) : Option Suite := do
  let ss ← ProcessingHealth.updateInflammation
  let old ← ss[if diary then 1 else 2]?
  let [r] := old.test | none
  let b ← ProcessingMarkers.slope (ProcessingMarkers.changes ProcessingMarkers.tay ProcessingMarkers.Panel.crp)
  let intake := if diary then 327.3 else ProcessingTrials.hall
  let width : Rat := if diary then 1.96*110.2 else 0
  let estimate := fun k => b*(AdaptiveEnergy.project 56 k).weightKg
  -- Keep only measured CRP in the ledger. Energy-only studies are declared
  -- as dependencies and checked for overlap without inventing observations.
  guard (!(studies energyTraining).any (studies old.test).contains)
  let extra := String.intercalate " / " (studies energyTraining)
  return {old with name := "Adaptive " ++ old.name
                   baselineName := "Hall weight then Tay slope"
                   mechanismName := "Adaptive weight then Tay slope"
                   test := [{r with baseline := r.predicted, predicted := estimate intake
                                    low := estimate (intake-width), high := estimate (intake+width)}]
                   assumptions := "Energy stage also fit on " ++ extra ++ ". " ++
                     (if diary then "Uses diary intake." else "Uses Hall intake.") ++
                     " Same UPDATE outcome. The 95% CI includes zero."}

def suites : Thunk (Option (List Suite)) := Thunk.mk fun _ => do
  let energy ← AdaptiveEnergy.suites.get
  let weight ← energy.find? (·.name == "Adaptive expenditure in UPF trials: weight")
  let fat ← energy.find? (·.name == "Adaptive expenditure in UPF trials: fat")
  let scenarios := [← blinded weight MassChange.weightKg, ← blinded fat MassChange.fatKg,
                    ← update weight.train false, ← update weight.train true]
  let hormones := [AppetiteDynamics.Hormone.glp1,.pyy,.cck,.ghrelin,.leptin].map fastingByHormone
  let all := energy ++ scenarios ++ (← AppetiteDynamics.suites) ++ hormones ++
    (← MitoAdaptation.suites) ++ (← DietaryGlycation.suites) ++ (← InflammatoryFeedback.suites)
  guard (all.all Suite.valid && (all.map Suite.name).eraseDups.length == all.length)
  return all

/-- One existing processed-meal scenario or a change in the whole-day
    protein fraction can supply a daily intake estimate. -/
structure Projection where
  intake : Rat
  old : MassChange
  adaptive : MassChange
  massOnly : MassChange
  deriving Repr

def project (days : Nat) (kcal : Rat) : Option Projection := do
  guard (days > 0 && days ≤ 182)
  return ⟨kcal,ProcessingBody.project days kcal,AdaptiveEnergy.project days kcal,
    AdaptiveEnergy.projectMassFeedback days kcal⟩

def protein (days : Nat) (refKcal share : Rat) : Option Projection := do
  guard (refKcal > 0 && share ≥ 5 && share ≤ 30)
  project days (refKcal*(← AppetiteDynamics.leverageChange share)/100)

end NutriForm.Validation.AdaptiveProcessing
