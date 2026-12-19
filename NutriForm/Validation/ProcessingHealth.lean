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

def suites : Option (List Suite) := do
  let all := (← ProcessingBody.suites) ++ (← ProcessingMarkers.suites) ++
    ProcessingEvents.suites ++ (← ProcessingSatiety.suites) ++ (← ProcessingMito.suites)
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
