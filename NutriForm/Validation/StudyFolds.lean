module
public import NutriForm.Validation.Registry

/-! Rotating external validation. Fit receives training observations only,
prediction receives the test inputs without outcomes. Calibration rows
share one total weight per cohort, just like the held-out scores. -/
@[expose] public section
namespace NutriForm.Validation.StudyFolds
open Benchmark

structure Trial (α : Type) where
  study : String
  arm : String
  inputs : α
  outcome : Rat

structure Prediction where
  baseline : Rat
  central : Rat
  low : Rat
  high : Rat

def weights {α : Type} (xs : List (Trial α)) : List Rat :=
  xs.map fun x => 1 / ((xs.filter (·.study == x.study)).length : Rat)

def fold {α : Type} (xs : List (Trial α)) (excluded : String)
    (fit : List (Trial α) → Option (α → Option Prediction)) : Option (List Row) := do
  let train := xs.filter (·.study != excluded)
  let test := xs.filter (·.study == excluded)
  guard (!train.isEmpty && !test.isEmpty)
  let predict ← fit train
  test.mapM fun t => do
    let r ← predict t.inputs
    let row := Row.mk t.study t.arm t.outcome r.baseline r.central r.low r.high
    guard row.valid
    return row

def rotate {α : Type} (xs : List (Trial α))
    (fit : List (Trial α) → Option (α → Option Prediction)) : Option (List Row) := do
  let ids := (xs.map (·.study)).eraseDups
  guard (ids.length ≥ 2 && (xs.map fun r => (r.study,r.arm)).eraseDups.length == xs.length)
  let rows := (← ids.mapM fun id => fold xs id fit).flatten
  guard (rows.length == xs.length)
  return rows

structure Exchange where
  reference : Insulin.Cholesterol.FatEnergy
  candidate : Insulin.Cholesterol.FatEnergy
  deriving Repr

def lipidData : List (Trial Exchange) :=
  (Cholesterol.training ++ Cholesterol.heldOut).map fun t =>
    ⟨t.study,t.arm,⟨t.reference,t.candidate⟩,t.relativeChangePct⟩

/-- Refit clearance given a tracer-derived production slope. Vary that
slope by ±25% and solve the training normal equations again at each value. -/
def fitClearance (xs : List (Trial Exchange)) (production : Rat) :
    Option (Exchange → Option Rat) := do
  guard (xs.all (·.outcome > -100))
  -- Solve C(candidate) = z*C(reference) for the two clearance slopes.
  let equations ← xs.mapM fun t => do
    let (a,b) := Insulin.Cholesterol.coordinates t.inputs.reference
    let (c,d) := Insulin.Cholesterol.coordinates t.inputs.candidate
    guard (0 < 1-production*b ∧ 0 < 1-production*d)
    let z := (1-production*d)/((1-production*b)*(1+t.outcome/100))
    return ([c-z*a,d-z*b], z-1)
  let some [m,p] := Interactions.weightedLS (equations.map Prod.fst)
    (equations.map Prod.snd) (weights xs) | none
  return fun x => do
    let a := Insulin.Cholesterol.levels x.reference production m p
    let b := Insulin.Cholesterol.levels x.candidate production m p
    guard (a.positive && b.positive)
    return 100*(b.production*a.clearance/(a.production*b.clearance)-1)

def fitLipids (xs : List (Trial Exchange)) : Option (Exchange → Option Prediction) := do
  let s := fun (d : Insulin.Cholesterol.FatEnergy) =>
    d.saturated - Insulin.Cholesterol.Calibration.reference.saturated
  let some [b] := Interactions.weightedLS (xs.map fun t =>
    [s t.inputs.candidate - (1+t.outcome/100)*s t.inputs.reference])
    (xs.map (·.outcome)) (weights xs) | none
  let k := Insulin.Cholesterol.Calibration.productionSlope
  let base ← fitClearance xs k
  let lower ← fitClearance xs (k*3/4)
  let upper ← fitClearance xs (k*5/4)
  return fun x => do
    let y ← base x
    let a ← lower x
    let z ← upper x
    guard (0 < 100+b*s x.reference ∧ 0 < 100+b*s x.candidate)
    let baseline := 100*b*(s x.candidate-s x.reference)/(100+b*s x.reference)
    return ⟨baseline,y,min y (min a z),max y (max a z)⟩

/-- Check generalization on the original three studies before also
reporting results with the extra Brassard crossover. -/
def lipidRotation (includeBrassard : Bool) : Option Scores := do
  let xs := if includeBrassard then lipidData else lipidData.filter (·.study != "Brassard 2017")
  score (← rotate xs fitLipids)

/-- Sensitivity to achieved SFA displacement rather than assigned dose.
Hold reference and the intended MUFA:PUFA split fixed. These constructed
arms are not claimed as measurements of all three fatty-acid shares. -/
def achievedSensitivity : Option Scores := do
  let train := (lipidData.filter (·.study == "DIVAS")).map fun r =>
    let c : Insulin.Cholesterol.FatEnergy :=
      if r.inputs.candidate.polyunsaturated == 4 then ⟨75/10,205/10,4⟩
      else ⟨74/10,134/10,112/10⟩
    {r with inputs := {r.inputs with candidate := c}}
  let rule ← fitLipids train
  let rows ← (lipidData.filter (·.study != "DIVAS")).mapM fun t => do
    let p ← rule t.inputs
    return Row.mk t.study t.arm t.outcome p.baseline p.central p.low p.high
  score rows

def nitrogenData : List (Trial Rat) :=
  let train := NutriForm.Protein.NitrogenBalance.calibration.map ("Campbell-2008-balance",·)
  (train ++ Protein.nitrogenHoldouts).map fun (id,r) => ⟨id,r.arm,r.intake,r.balance⟩

def fitNitrogen (xs : List (Trial Rat)) : Option (Rat → Option Prediction) := do
  let some [b,s] := Interactions.weightedLS (xs.map fun t => [1,t.inputs])
    (xs.map (·.outcome)) (weights xs) | none
  return fun n =>
    let y := b+s*n
    some ⟨0,y,y,y⟩

def results (_ : Unit) : Option (List (String × String × List Row)) := do
  return [("LDL-C","percentage points",← rotate lipidData fitLipids),
    ("Nitrogen","mg N/kg/day",← rotate nitrogenData fitNitrogen)]

end NutriForm.Validation.StudyFolds
