module
public import NutriForm.Validation.Sensitivity

/-! Arithmetic checks for statistics on an already decoded sample. -/
@[expose] public section
namespace NutriForm.Validation.EstimateCheck

def tolerance : Rat := 1 / 10000000000

def value (reference : Rat) (estimate : Float) : Option Unit := do
  let y ← Sensitivity.binary64 estimate
  guard (reference-tolerance ≤ y ∧ y ≤ reference+tolerance)

/-- Verify both sides of a square-root enclosure by squaring only
    nonnegative endpoints. This includes zero-variance samples. -/
def root (variance : Rat) (estimate : Float) : Option Unit := do
  let y ← Sensitivity.binary64 estimate
  let lo := max 0 (y-tolerance)
  let hi := y+tolerance
  guard (0 ≤ y ∧ lo*lo ≤ variance ∧ variance ≤ hi*hi)

def jackVariance (v : List Rat) : Rat :=
  let n : Rat := v.length
  let center := v.sum / n
  (v.map fun x => (x-center)*(x-center)).sum * (n-1)/n

def jackSE (v : Array Float) (estimate : Float) : Option Float := do
  guard (v.size ≥ 2)
  let sample ← v.toList.mapM Sensitivity.binary64
  let _ ← root (jackVariance sample) estimate
  return estimate

end NutriForm.Validation.EstimateCheck
