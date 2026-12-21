module
public import NutriForm.Validation.ParticleTransport

/-! Test whether a treatment-induced marker shift transfers across mechanisms.
    Outcome ratios are published primary composites. Never rank drugs from these rows. -/
@[expose] public section
namespace NutriForm.Validation.InterventionTransport

open ParticleTransport

structure Arm where
  id : String
  deltaLDL : Float
  deltaApoB : Float
  deltaSBP : Option Float
  ratio : Float

/-- LDL-C and ApoB in mg/dL. Systolic pressure in mmHg. Positive means higher
    under treatment. No imputed pressure term when the comparison is unavailable. -/
def trials : List Arm := [
  ⟨"IMPROVE-IT",-12.8,-11,none,0.936⟩,
  ⟨"FOURIER",-54.1,-39.9,none,0.85⟩,
  ⟨"ODYSSEY-Outcomes",-38.7,-24,none,0.85⟩,
  ⟨"ILLUMINATE",-22.4,-11,some 5.4,1.25⟩,
  ⟨"dal-OUTCOMES",0,0,some 0.6,1.04⟩,
  ⟨"ACCELERATE",-29,-14.6,some 1.2,1.01⟩,
  ⟨"REVEAL",-(61*0.17),-12,some 0.7,0.91⟩]

def pressure : List (String × Float × Float) := [
  ("SPRINT",121.4-136.2,0.75),("ACCORD-BP",119.3-133.5,0.88),("BPROAD",121.6-133.2,0.79)]

def results : Option (List MechanismResult) := do
  let b ← fit Statin.ldl
  let a ← fit Statin.apo
  let bp ← slope (pressure.map fun (_,dx,y) => (dx,y.log))
  let ids := calibration.map (·.trial.id)
  let mut out : Array MechanismResult := #[]
  for t in trials do
    guard (t.ratio > 0)
    let y := t.ratio.log
    let ldl := b*t.deltaLDL
    let apo := a*t.deltaApoB
    let row := fun family training baseline extended =>
      (⟨family,t.id,training,"log composite ratio",.logRatio,y,baseline,extended⟩ : MechanismResult)
    out := out.push (row "nonstatin-apo" ids ldl apo)
    out := out.push (row "nonstatin-ldl-vs-null" ids 0 ldl)
    if let some sbp := t.deltaSBP then
      let combined := apo + bp*sbp
      let train := ids ++ pressure.map Prod.fst
      out := out.push (row "cetp-pressure" train apo combined)
      out := out.push (row "cetp-combined" train ldl combined)
  guard (out.all MechanismResult.valid)
  return out.toList
end NutriForm.Validation.InterventionTransport
