module
public import NutriForm.Validation.UPF
public import NutriForm.Validation.ProcessingMarkers
public import NutriForm.Validation.ProcessingBody
public import NutriForm.Validation.ProcessingSatiety
public import NutriForm.Validation.ProcessingEvents
public import NutriForm.Validation.ProcessingMito

@[expose] public section
namespace NutriForm.Validation.ProcessingHealth
open Benchmark ProcessingMarkers

/-- UPDATE Table 2, orientation reversed. The estimated 0.42 mg/L
difference has a 95% CI of -0.88 to 1.72. No UPDATE outcomes enter either fit. -/
def updateInflammation : Option (List Suite) := do
  let trained := changes tay Panel.crp
  let b ← slope trained
  let study := "UPDATE 2025"
  let arm := "UPF minus minimally processed"
  let observed : Rat := 0.42
  let measured ← transfer "UPDATE CRP by weight" "mg/L" trained
    [⟨study,arm,0.96,observed⟩] "Uses achieved weight difference. CRP contrast CI spans zero."
  let stack := fun (useDiary : Bool) =>
    let forecast := fun daily => b*(ProcessingBody.project 56 daily).weightKg
    let daily := if useDiary then 327.3 else ProcessingTrials.hall
    let gap : Rat := if useDiary then 1.96*110.2 else 0
    let label := if useDiary then "reported intake" else "Hall intake"
    let note := if useDiary then "Excluded diary contrast supplied. Bounds vary intake only."
      else "Only diet category and duration supplied. Both stages externally fitted."
    let r : Row := ⟨study,arm,observed,0,forecast daily,forecast (daily-gap),forecast (daily+gap)⟩
    -- Hall trains the intake-to-weight stage only. Its marker is a diagnostic.
    let p := b*(ProcessingBody.project 14 ProcessingTrials.hall).weightKg
    let h : Row := ⟨"Hall 2019","intake and weight anchor",1,0,p,p,p⟩
    Suite.mk ("UPDATE CRP from " ++ label) "Difference in CRP change after eight weeks"
      "mg/L" "No difference" "Intake to weight to CRP" (measured.train ++ [h]) [r]
      (note ++ " Observed 95% CI -0.88 to 1.72 mg/L.")
  return [measured, stack true, stack false]

def suites : Option (List Suite) := do
  let all := (← ProcessingBody.suites) ++ (← ProcessingMarkers.suites) ++
    (← updateInflammation) ++ ProcessingEvents.suites ++ (← ProcessingSatiety.suites) ++ (← ProcessingMito.suites)
  guard (all.all Suite.valid && (all.map Suite.name).eraseDups.length == all.length)
  return all

structure Snack where
  form : ProcessingSatiety.Form
  kcal : Rat
  minutes : Nat

structure Scenario where
  mealDelta : Rat
  displaced : Rat
  netDelta : Rat
  mass : ProcessingBody.MassChange
  homa : Rat
  apo : Rat
  crp : Rat
  deriving Repr

/-- Exploratory composition of separately evaluated models. One intervention
meal per day, with all other food held fixed. No absolute disease-risk output. -/
def project (menu : ProcessingMeals.Menu) (kcal : Rat) (days : Nat)
    (snack : Option Snack := none) : Option Scenario := do
  guard (days > 0 && days ≤ 56)
  let meal ← UPF.forecast menu kcal 0 0
  let (extra,displaced) ← match snack with
    | none => pure (0,0)
    | some s => do
      guard (s.kcal > 0 && s.minutes ≥ 15 && s.minutes ≤ 120)
      let (half,_) ← ProcessingSatiety.halfTime s.form
      let raw := s.kcal * ProcessingSatiety.compensation s.form *
        ProcessingSatiety.retention half s.minutes
      pure (s.kcal,min meal.withTexture raw)
  let diff := meal.withTexture-kcal
  let net := diff+extra-displaced
  let m := ProcessingBody.project days net
  let drift := fun f => (slope (changes tay f)).map (· * m.weightKg)
  return ⟨diff,displaced,net,m,← drift Panel.homa,← drift Panel.apo,← drift Panel.crp⟩

end NutriForm.Validation.ProcessingHealth
