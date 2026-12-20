module
public import NutriForm.Validation.CertifiedLogistic
public import NutriForm.Validation.EstimateCheck
public import NutriForm.Validation.Artery

/-! Transfer from imaging progression to the ordering of later events.
    No ASCVD probabilities are calculated. -/
@[expose] public section
namespace NutriForm.Validation.EventUncertainty
open Artery (Biomarker Spec markerFeatures mean sq)

structure Forecast where
  cv : Array Float
  external : Array Float

def estimate (s : Spec) (train test : Array Biomarker) : Option Forecast := do
  let rows ← train.mapM (markerFeatures s)
  let ext ← test.mapM (markerFeatures s)
  let indices := Array.range rows.size
  let mut cv := Array.replicate train.size (-1.0)
  for fold in [:5] do
    let omitted := fun (i : Nat) => (train[i]?.map (·.foldOrTime)) == some (Float.ofNat fold)
    let b ← Logistic.fit ((indices.filter (fun i => !omitted i)).map fun i => rows[i]!)
    for i in indices.filter omitted do
      cv := cv.set! i (← Logistic.predict b rows[i]!.x)
  guard (cv.all fun x => x ≥ 0)
  let beta ← Logistic.fit rows
  let external ← ext.mapM fun x => Logistic.predict beta x.x
  return ⟨cv,external⟩

/-- Count every comparable pair on both of its participants. Deleting a
    participant then removes all their pairs including as the later comparator. -/
def jackknife (events : Array Biomarker) (scores : Array Float) :
    Option (Float × Array Float) := do
  guard (events.size == scores.size && scores.all Float.isFinite)
  let mut counts := Array.replicate events.size 0
  let mut wins := Array.replicate events.size 0
  let mut n := 0
  let mut sum := 0
  for h : i in [:events.size] do
    if events[i].outcome != 1 then continue
    for hj : j in [:events.size] do
      if events[j].foldOrTime ≤ events[i].foldOrTime then continue
      -- Count in half-points. Each deletion removes an integer subtotal.
      let score := if scores[i]! > scores[j]! then 2 else if scores[i]! == scores[j]! then 1 else 0
      sum := sum + score
      n := n+1
      counts := (counts.modify i (· + 1)).modify j (· + 1)
      wins := (wins.modify i (· + score)).modify j (· + score)
  guard (n > 0 && counts.all (· < n))
  let proportion := fun (pts total : Nat) => do
    guard (total > 0 && pts ≤ 2*total)
    let p := Float.ofNat pts / Float.ofNat (2*total)
    let _ ← EstimateCheck.value ((pts : Rat)/(2*total : Nat)) p
    return p
  let overall ← proportion sum n
  let deleted ← (counts.zip wins).mapM fun (k,s) => do
    guard (s ≤ sum)
    proportion (sum-s) (n-k)
  return (overall,deleted)

def jackSE (leaveOut : Array Float) : Float :=
  let avg := mean leaveOut
  (Float.ofNat (leaveOut.size-1) * mean (leaveOut.map fun x => sq (x-avg))).sqrt

def report (name : String) (train random extra : Array Biomarker) : Option (List String) := do
  guard (!random.isEmpty && extra.all (·.outcome == 1))
  let test := random ++ extra
  let components ← [Spec.lipid,.both,.interaction,.coupled].mapM fun s => estimate s train test
  let combine := fun (get : Forecast → Array Float) (n : Nat) =>
    (Array.range n).map fun i => (components.map fun c => (get c)[i]!).sum / 4
  let ensemble := Forecast.mk (combine (·.cv) train.size) (combine (·.external) test.size)
  let ref ← components[1]?
  let (base,baseLOO) ← jackknife random (ref.external.extract 0 random.size)
  let mut out := [s!"{name} train={train.size} external={random.size} cases={(random.filter (·.outcome == 1)).size} additionalCases={extra.size}"]
  let names := ["sdLDL","twoMarkers","interaction","coupled","equalAverage"]
  for (label,f) in names.zip (components ++ [ensemble]) do
    let cv := train.zipWith (fun r p => VascularRisk.Score.mk p (r.outcome == 1) 1) f.cv
    let brier := mean (train.zipWith (fun r p => sq (r.outcome-p)) f.cv)
    let auc ← VascularRisk.auc cv
    let (c,loo) ← jackknife random (f.external.extract 0 random.size)
    let (sensitivity,_) ← Artery.concordance test f.external random.size
    let differences := loo.zipWith (· - ·) baseLOO
    let paired ← EstimateCheck.jackSE differences (jackSE differences)
    let sampling ← EstimateCheck.jackSE loo (jackSE loo)
    out := out ++ [s!"  {label} cvAUC={auc} cvBrier={brier} externalC={c} jackSE={sampling} vsTwoMarkers={c-base} pairedSE={paired} sampledRiskSets={sensitivity}"]
  return out

end NutriForm.Validation.EventUncertainty
