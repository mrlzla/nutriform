module
public import NutriForm.Validation.MechanismResult
public import NutriForm.Validation.ApoB
public import NutriForm.Numbers

/-! Prediction of published clinical contrasts conditional on measured treatment effects.
    An LDL-C/ApoB ratio is a composition proxy. Total ApoB includes non-LDL particles. -/
@[expose] public section
namespace NutriForm.Validation.ParticleTransport
open CLI (ratToFloat)

structure Statin where
  trial : ApoB.Trial
  ldlControl : Float
  ldlTreated : Float

def calibration : List Statin := List.zipWith (fun t (a,b) => ⟨t,a,b⟩)
  ApoB.earlier [(190,118),(150,108),(156,115),(124,74)]

def external : List Statin := List.zipWith (fun t (a,b) => ⟨t,a,b⟩)
  ApoB.later [(120,72),(132,70),(109,62)]

def Statin.ldl (t : Statin) := t.ldlTreated-t.ldlControl
def Statin.apo (t : Statin) := ratToFloat (t.trial.treated-t.trial.control)
def Statin.cumulative (t : Statin) := t.apo * ratToFloat t.trial.years

/-- Decompose the cholesterol change into a particle-associated term at
    control composition and a residual composition change. The sum is ΔLDL-C. -/
def Statin.particle (t : Statin) := t.ldlControl / ratToFloat t.trial.control * t.apo
def Statin.composition (t : Statin) := t.ldl - t.particle
def Statin.response (t : Statin) := (ratToFloat t.trial.hr).log

def slope (pairs : List (Float × Float)) : Option Float := do
  let den : Float := (pairs.map fun (x,_) => x*x).sum
  guard (den > 0 && den.isFinite)
  let b : Float := (pairs.map fun (x,y) => x*y).sum / den
  guard b.isFinite
  return b

def fit (exposure : Statin → Float) : Option Float :=
  slope (calibration.map fun t => (exposure t,t.response))

/-- Orthogonalize the composition term on training trials only. Predicting
    one unit of discordance never requires a test trial's event outcome. -/
def discordance : Option (Float × Float) := do
  let projection ← slope (calibration.map fun t => (t.ldl,t.composition))
  let b ← slope (calibration.map fun t => (t.composition-projection*t.ldl,t.response))
  return (projection,b)

def results : Option (List MechanismResult) := do
  let ids := calibration.map (·.trial.id)
  guard (ids == ["4S","LIPID","AFCAPS/TexCAPS","HPS"] &&
    external.map (·.trial.id) == ["CARDS","SPARCL","JUPITER"])
  let b ← fit Statin.ldl
  let a ← fit Statin.apo
  let c ← fit Statin.cumulative
  let (p,g) ← discordance
  let mut out : Array MechanismResult := #[]
  for t in external do
    let row := fun family base ext =>
      (⟨family,t.trial.id,ids,"log CHD HR",.logRatio,t.response,base,ext⟩ : MechanismResult)
    let simple := b*t.ldl
    out := out.push (row "statin-apo" simple (a*t.apo))
    out := out.push (row "statin-composition" simple (simple+g*(t.composition-p*t.ldl)))
    out := out.push (row "statin-duration" (a*t.apo) (c*t.cumulative))
  return out.toList

end NutriForm.Validation.ParticleTransport
