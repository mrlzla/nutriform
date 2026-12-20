module
public import NutriForm.Validation.VascularRisk
public import NutriForm.Validation.RidgeCheck

@[expose] public section
namespace NutriForm.Validation.ProcessingCohort
open VascularRisk (Vec Row)

/-- Mean-one weight scale used both for fitting and exact verification. -/
def weightScale (rows : Array Row) : Float :=
  Float.ofNat rows.size / (rows.map (·.w)).sum

/-- Same mean-one case weights and unpenalized intercept as the logistic fit. -/
def linear (rows : Array Row) (ridge : Float) : Option Vec := do
  let n := (← rows[0]?).x.size
  guard (n > 0 && ridge > 0 && rows.all fun r => r.x.size == n && r.w > 0 &&
    r.y.isFinite && r.x[0]? == some 1 && r.x.all Float.isFinite)
  let scale := weightScale rows
  let mut lhs := Array.replicate (n*n) 0.0
  let mut rhs := Array.replicate n 0.0
  for i in [1:n] do lhs := lhs.set! (i*n+i) ridge
  for r in rows do
    for i in [:n] do
      let x := scale*r.w*r.x[i]!
      rhs := rhs.modify i (· + x*r.y)
      for j in [:i+1] do lhs := lhs.modify (i*n+j) (· + x*r.x[j]!)
  VascularRisk.solve lhs rhs

end NutriForm.Validation.ProcessingCohort

namespace NutriForm.Validation.VerifiedLinear

/-- The Float case weights used in the linear fit, before multiplication by the design. -/
def normalizedWeights (rows : Array VascularRisk.Row) : VascularRisk.Vec :=
  let scale := ProcessingCohort.weightScale rows
  rows.map (fun r => scale * r.w)

/-- Return the existing linear fit's coefficients after checking their ridge certificate. -/
def fit (rows : Array VascularRisk.Row) (ridge : Float) : Option VascularRisk.Vec := do
  let coefficients ← ProcessingCohort.linear rows ridge
  let _ ← Regression.verifyRidge (rows.map (·.x)) (rows.map (·.y)) (normalizedWeights rows)
    ridge coefficients
  return coefficients

end NutriForm.Validation.VerifiedLinear
