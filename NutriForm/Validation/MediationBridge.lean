module
public import NutriForm.Validation.SequentialMediation

/-! A deliberately restrictive external test. Could one intermediate and
    a slope fitted in another trial explain the whole assignment contrast?
    Direct effects, unequal slopes, confounding and measurement error can
    all invalidate this hypothesis. -/
@[expose] public section
namespace NutriForm.Validation.MediationBridge
open SequentialMediation

def eligible (p : Path) :=
  p.endpoint == "homa" &&
  ((p.contrast == "sequence" && ["liver","nefa","insulin","peptide","ci_ratio"].contains p.marker) ||
   (p.study == "Bath" && p.horizon == 84 && ["nefa","insulin","peptide"].contains p.marker) ||
   (["cgm_mean","cgm_cv"].contains p.marker && p.contrast != "lower_sugar"))

def forecast (source : Group) (key : Path) (early : Array Early) : Option (Float × Fit) := do
  guard (eligible source.key && eligible key && source.key.study != key.study &&
    source.key.marker == key.marker && early.countP (·.active) ≥ 3 && early.countP (!·.active) ≥ 3)
  let f ← fit source.rows
  let a ← ols (early.map fun v => design v.x v.active) (early.map Early.m)
  return (a[1]!,f)

def header := "source,source_contrast,target,target_contrast,marker,source_n,early_n,scored_n,source_b,target_a,prediction,observed_total,observed_se,zero_error,model_error,gain_vs_zero,rho_minus_03_prediction,rho_plus_03_prediction"

def report (gs : Array Group) : Except String (Array String) := do
  let valid := gs.filter (fun g => eligible g.key)
  let mut out := #[header]
  for source in valid do
    for target in valid do
      if source.key.study == target.key.study || source.key.marker != target.key.marker then continue
      let pair := s!"{source.key.label} → {target.key.label}"
      let some (a,f) := forecast source target.key target.intermediates
        | throw s!"{pair}: source fit or target early regression failed"
      let curve := {f.curve with a}
      let some [base,lo,hi] := [(0 : Rat),-3/10,3/10].mapM curve.atRho
        | throw s!"{pair}: sensitivity calculation failed"
      let pred := a*f.beta
      let some observed := fit target.rows | throw s!"{pair}: target fit failed"
      let some errors := jackknife target.rows | throw s!"{pair}: target jackknife failed"
      let obs := observed.total
      let se := errors[0]!
      let err := (pred-obs).abs
      let key := s!"{source.key.study},{source.key.contrast},{target.key.study},{target.key.contrast},{source.key.marker}"
      let sizes := s!"{source.rows.size},{target.intermediates.size},{target.rows.size}"
      let results := s!"{f.beta},{a},{Sensitivity.decimal base.indirect},{obs},{se},{obs.abs},{err},{obs.abs-err}"
      out := out.push s!"{key},{sizes},{results},{Sensitivity.decimal lo.indirect},{Sensitivity.decimal hi.indirect}"
  return out

def run : IO UInt32 := do
  let some data ← load | return 2
  match report data with
  | .error message => IO.eprintln message; return 1
  | .ok lines =>
    for line in lines do IO.println line
    return 0
end NutriForm.Validation.MediationBridge
