module
public import NutriForm.Validation.VerifiedLinear
public import NutriForm.Validation.PersonalMarkers
public import NutriForm.Validation.InterventionIR

/-! Matched incremental tests against the previously shipped ward model.
    Both methods see only the history available by day 21. -/
@[expose] public section
namespace NutriForm.Validation.InterventionWard
open VascularRisk (Vec)

structure Pair where
  old : PersonalMarkers.Observation
  history : InterventionIR.History

def align (panel : FeedingPanel.Panel) (data : Array InterventionIR.Record)
    (target : FeedingPanel.Outcome) : Option (Array Pair) := do
  let mut out := #[]
  for r in data do
    if r.study == "Bath" then continue
    let subset := panel.filter fun p => p.person == r.person && p.upf == (r.study == "UPF")
    let [a,b] := (subset.qsort (·.phase < ·.phase)).toList | none
    guard ((r.x.prior.homa - (← a.homa)).abs < 0.00001 &&
           (r.x.entry.homa - (← a.baseHoma)).abs < 0.00001 &&
           (r.homa - (← b.homa)).abs < 0.00001)
    if let some old := PersonalMarkers.observation target a b then
      out := out.push ⟨old,r.x⟩
  return out

inductive Variant where
  | diet | adipose | pancreas | joint | liver
  deriving BEq

def Variant.label : Variant → String
  | .diet => "carbohydrate"
  | .adipose => "adipose"
  | .pancreas => "pancreas"
  | .joint => "combined"
  | .liver => "combined_liver"

def extend (m : Variant) (p : PersonalMarkers.Predictors) (h : InterventionIR.History) : Option Vec := do
  let mut z := PersonalMarkers.features .full p
  let a := h.entry
  let b := h.prior
  if m == .diet || m == .joint || m == .liver then
    z := z.push ((h.carbShare-0.4)/0.25)
  if m == .adipose || m == .joint || m == .liver then
    z := z ++ #[Float.log (b.ffa/0.5),Float.log (b.ffa/a.ffa),h.fatDelta,b.ffa*b.insulin/5-1]
  if m == .pancreas || m == .joint || m == .liver then
    z := z ++ #[Float.log (b.peptide/a.peptide),Float.log (b.ratio/a.ratio)]
  if m == .liver then z := z.push (Float.log ((← h.liver)/0.02))
  guard (z.all Float.isFinite)
  return z

def predict (m : Variant) (train test : Array Pair) : Option Vec := do
  let first ← train[0]?
  guard (train.all (·.old.upf == first.old.upf) && test.all (·.old.upf != first.old.upf))
  let rows ← train.mapM fun v => do
    return VascularRisk.Row.mk (← extend m v.old.inputs v.history) v.old.actual 1
  let b ← VerifiedLinear.fit rows PersonalMarkers.ridge
  test.mapM fun v => do
    let z ← extend m v.old.inputs v.history
    return (b.zipWith (· * ·) z).sum

def report (panel : FeedingPanel.Panel) (data : Array InterventionIR.Record) : Option (Array String) := do
  let mut out := #["sample,train,test,train_n,test_n,target,model,carry_mae,previous_mae,combined_mae,model_mae,gain_vs_previous,se_vs_previous,gain_vs_combined,se_vs_combined,people_better_vs_previous"]
  for t in [FeedingPanel.Outcome.resistance,.sensitivity] do
    let pairs ← align panel data t
    for extra in [false,true] do
      let eligible := pairs.filter fun p => !extra || p.history.liver.isSome
      for upf in [true,false] do
        let src := eligible.filter (·.old.upf == upf)
        let test := eligible.filter (·.old.upf != upf)
        let baseline ← PersonalMarkers.predict t .full (src.map Pair.old) (test.map Pair.old)
        let carry ← PersonalMarkers.predict t .last (src.map Pair.old) (test.map Pair.old)
        let combined ← predict .joint src test
        let y := test.map (·.old.actual)
        let persistence ← PersonalMarkers.compare y carry baseline
        let key := if upf then "UPF,LCLF" else "LCLF,UPF"
        let sample := if extra then "liver" else "all"
        let options := if extra then [Variant.liver] else [.diet,.adipose,.pancreas,.joint]
        for m in options do
          let value ← predict m src test
          let a ← PersonalMarkers.compare y baseline value
          let b ← PersonalMarkers.compare y combined value
          let info := s!"{sample},{key},{src.size},{test.size},{t.label},{m.label}"
          let metrics := s!"{persistence.referenceMAE},{a.referenceMAE},{b.referenceMAE},{a.modelMAE}"
          out := out.push s!"{info},{metrics},{a.gain},{a.gainSE},{b.gain},{b.gainSE},{a.peopleBetter}"
  return out

def run : IO UInt32 := do
  let some data ← InterventionIR.load | return 2
  let some panel ← CLI.FeedingPanel.loadPanel | return 2
  let some scores := report panel data | do
    IO.eprintln "Ward transfer failed. Check linked baseline records, held-out periods and ridge fit."
    return 1
  for line in scores do IO.println line
  return 0

end NutriForm.Validation.InterventionWard
