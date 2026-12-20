module
public import NutriForm.Validation.LogisticCheck
public import NutriForm.Validation.VascularRisk

@[expose] public section
namespace NutriForm.Validation.Logistic
open VascularRisk (Row Vec)
open Regression (entry view)

structure Fit where
  beta : Vec
  bounds : Limits

/-- Reuse the numerical fitter's exact order of weight summation. -/
def weights (rows : Array Row) : Vec :=
  let scale := Float.ofNat rows.size / rows.foldl (fun t r => t + r.w) 0.0
  rows.map (fun r => scale * r.w)

def fit (rows : Array Row) (ridge := 1.0) : Option Fit := do
  let b ← VascularRisk.fit rows ridge
  let c ← verify (rows.map (·.x)) (rows.map (·.y)) (weights rows) ridge b
  return ⟨b,c⟩

def probabilityLimit : Rat := 1/10000000

/-- Enclose the response at any optimal logit by propagating the coefficient
    intervals through this row, including the rounding of the native sigmoid. -/
def predict (f : Fit) (x : Vec) : Option Float := do
  guard (x.size == f.beta.size)
  let y := VascularRisk.probability f.beta x
  let value ← Sensitivity.binary64 y
  let xv := Vector.ofFn fun i : Fin f.beta.size => (entry x i.val).getD 0
  let bv := Vector.ofFn fun i : Fin f.beta.size => (entry f.beta i.val).getD 0
  let a := view xv
  let b := view bv
  guard (Regression.represents x a)
  guard (Regression.represents f.beta b)
  let z := Regression.dot a b
  let radius := sum fun j => magnitude (a j) * error f.bounds j
  let (l,_) ← bracket (z-radius)
  let (_,u) ← bracket (z+radius)
  guard (value - probabilityLimit ≤ l ∧ u ≤ value + probabilityLimit)
  return y

end NutriForm.Validation.Logistic
