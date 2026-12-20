module
public import NutriForm.Insulin.DoseResponse
public import NutriForm.Insulin.FiberKinetics
public import NutriForm.Validation.SugarHoldout

/-! Feed the two optional upstream mechanisms into the same six-hour
physiology and refit the old observation models on their original training sets. -/
@[expose] public section
namespace NutriForm.Validation.KineticTransfer
open Insulin Insulin.Integration

structure Mechanisms where
  nonlinear : Bool := true
  fiber : Option Insulin.FiberKinetics.Settings := some {}
  deriving Repr

def variants : List (String × Mechanisms) :=
  [("previous",⟨false,none⟩),("dose",⟨true,none⟩),("fiber",⟨false,some {}⟩),("both",{})]

/-- Uptake is dose-specific, hence split servings before applying the curve.
Absorbed sugars enter the gut delivery ledger exactly once. -/
def prepare (m : Mechanisms) (p : Product) (grams : Rat) (servings : Nat := 3) :
    Option Integration.Day := do
  guard (0 ≤ grams ∧ (servings = 3 ∨ servings = 4))
  let food := match m.fiber with
    | none => p.food {}
    | some settings => Insulin.FiberKinetics.food settings p
  let meal : Meal := ⟨food,grams / servings⟩
  let a := if m.nonlinear then Insulin.DoseResponse.availableMeal meal else meal
  let lost := grams - a.grams * servings
  guard (0 ≤ lost ∧ lost ≤ grams)
  return {food := a.food, grams, servings, unabsorbed := lost}

def plan (m : Mechanisms) (p : Product) (grams : Rat) (servings add replace : Nat) :
    Option (List Integration.Day) := do
  let d ← prepare m p grams servings
  return List.replicate add d ++ List.replicate replace {d with mode := .replace}

def calibrate (m : Mechanisms) : Option Sugar.Fit := do
  let xs ← plan m fructose Sugar.fitDose 4 7 0
  let first :: rest ← Sugar.retentionGrid.mapM (fun r => do
    let model := {full with retention := r}
    return Sugar.Fit.mk model (← Sugar.relativeLiver model xs)) | none
  return rest.foldl Sugar.choose first

def signal (m : Mechanisms) (model : Integration.Model) (p : Product) (pct : Rat) : Option Rat := do
  let s ← Integration.run model (← plan m p (5*pct) 3 12 2)
  return (Integration.clamp s).required

def forecast (label : String) (m : Mechanisms) : Option (Sugar.Fit × Sugar.Forecast) := do
  let b ← calibrate m
  let pts ← Beverage.train.mapM fun r => do
    return Beverage.Point.mk (← signal m b.model hfcs r.dose) r.change
  let l ← Beverage.fitLine pts
  let liver ← Sugar.protocols.mapM fun p => do
    let xs ← plan m p.product p.grams p.servings p.addDays p.replaceDays
    return (← Sugar.relativeLiver b.model xs) * p.baselinePct / 100
  let juice ← signal m b.model orange 25
  let sugar ← signal m b.model sucrose 25
  return (b,⟨label,liver,l.intercept + l.slope*juice,l.intercept + l.slope*sugar⟩)

def forecasts : Thunk (Option (List (Sugar.Fit × Sugar.Forecast))) := Thunk.mk fun _ => variants.mapM fun (label,m) => forecast label m

end NutriForm.Validation.KineticTransfer
