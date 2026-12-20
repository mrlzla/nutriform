module
public import NutriForm.Validation.ProcessingCohort
public import NutriForm.Validation.RidgeCheck

@[expose] public section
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
