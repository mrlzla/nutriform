module
public import NutriForm.Statistics
public import NutriForm.Insulin.Artery
public import NutriForm.Validation.SerialPlaque
public import NutriForm.Validation.VascularRisk

@[expose] public section
namespace NutriForm.Validation.Artery
open NutriForm.Insulin.Artery

abbrev mean := NutriForm.Statistics.mean
def sq (x : Float) := x*x

/-- All uncertainty here is conditional on the fitted training set. -/
def se (a : Array Float) : Float :=
  let center := mean a
  (mean (a.map fun x => sq (x-center)) / Float.ofNat (a.size-1)).sqrt

structure CT where
  start : Float
  finish : Float

structure CTfit where
  constant : Float
  proportional : Float
  mineralVelocity : Float

def fitCT (a : Array CT) : Option CTfit := do
  guard (!a.isEmpty && a.all fun c => validNumbers [c.start,c.finish])
  let mass := (a.map (·.start)).sum
  guard (mass > 0)
  return ⟨mean (a.map fun c => c.finish-c.start),
    (a.map (·.finish)).sum / mass,
    max 0 (mean (a.map fun c => c.finish.sqrt - c.start.sqrt))⟩

/-- Both one-year studies supply baseline and 12-month CT. Fit the
    effective mineralization rate with latent turnover fixed at reference. -/
def ctReport (name : String) (train test : Array CT) (years : Float := 1) : Option (List String) := do
  let f ← fitCT train
  guard (years > 0 && years.isFinite && test.size > 1 && test.all fun c => validNumbers [c.start,c.finish])
  let mineralLoss := test.map fun c => (deposit c.start f.mineralVelocity years - c.finish).abs
  let mut out := [s!"{name}, n={train.size}->{test.size}, root increment {f.mineralVelocity}"]
  let predictors : List (String × (Float → Float)) :=
    [("unchanged", id), ("constant",fun x => max 0 (x+f.constant*years)),
     ("proportional",fun x => x*Float.pow f.proportional years),
     ("linear-percent",fun x => max 0 (x*(1+years*(f.proportional-1)))) ,
     ("mineral",fun x => deposit x f.mineralVelocity years)]
  for (label,predict) in predictors do
    if label == "linear-percent" && years == 1 then continue
    let errors := test.map fun c => predict c.start - c.finish
    let loss := errors.map Float.abs
    let gain := loss.zipWith (· - ·) mineralLoss
    out := out ++ [s!"  {label} MAE {mean loss}, RMSE {(mean (errors.map sq)).sqrt}, bias {mean errors}, mineral gain {mean gain} (SE {se gain})"]
  return out

structure Lesion where
  person : Nat
  lipid : Float
  arc : Float
  cap : Float
  mineral : Float
  macrophage : Float
  rupture : Float
  thrombus : Float
  erosion : Float
  arc1 : Float
  cap1 : Float
  mineral1 : Float
  macrophage1 : Float
  rupture1 : Float
  thrombus1 : Float

inductive Target where
  | arc | cap | mineral | immune | rupture | thrombus
  deriving BEq, Repr

def Target.label : Target → String
  | .arc => "lipid arc (degrees)"
  | .cap => "cap (um)"
  | .mineral => "calcium thickness (mm)"
  | .immune => "macrophage presence"
  | .rupture => "new visible rupture"
  | .thrombus => "new visible thrombus"

def Target.binary (t : Target) : Bool := t == .immune || t == .rupture || t == .thrombus

def Lesion.usable (a : Lesion) : Target → Bool
  | .cap => a.cap > 0 && a.cap1 > 0
  | .rupture => a.rupture == 0
  | .thrombus => a.thrombus == 0
  | _ => true

def Lesion.observed (a : Lesion) : Target → Float
  | .cap => (a.cap1-a.cap)*1000
  | .arc => a.arc1-a.arc
  | .mineral => a.mineral1-a.mineral
  | .immune => a.macrophage1
  | .rupture => a.rupture1
  | .thrombus => a.thrombus1

/-- Baseline OCT/OFDI in the dialysis cohort. LDL-C is a supply proxy.
    A zero-coded cap is unavailable. Use reference thickness for the other tasks. -/
def Lesion.signal (a : Lesion) (t : Target) : Option Float := do
  let s : State := {
    retained := a.lipid/100, lipid := a.arc/180, mineral := a.mineral,
    cap := if a.cap > 0 then a.cap/0.1 else 1, immune := 0.5+a.macrophage,
    breach := a.rupture, clot := a.thrombus}
  let d : Drive := {supply := a.lipid/100, erosion := a.erosion}
  let endState ← run {} s [(0.5,d)]
  return match t with
    | .arc => (endState.lipid-s.lipid)*180
    | .cap => (endState.cap-s.cap)*100
    | .mineral => endState.mineral-s.mineral
    | .immune => endState.immune
    | .rupture => endState.breach
    | .thrombus => endState.clot

structure Point where
  person : Nat
  x : Float
  y : Float

/-- One person has unit weight even when multiple lesions were imaged. -/
def personMeans (xs : Array Point) (f : Point → Float) : Array Float :=
  ((xs.toList.map (·.person)).eraseDups.map fun i =>
    mean ((xs.filter (·.person == i)).map f)).toArray

/-- Calibrate an intercept and slope on the other participants. The continuous
    endpoint is change, with no change and a training mean as simple baselines.
    For binary outcomes, fit ridge logistic on the same training people. -/
def lesionReport (data : Array Lesion) (t : Target) : Option String := do
  let a ← (data.filter (·.usable t)).mapM fun l => do
    return Point.mk l.person (← l.signal t) (l.observed t)
  let ids := (a.toList.map (·.person)).eraseDups
  guard (ids.length > 2)
  let mut base := #[]
  let mut fitted := #[]
  let mut persistence := #[]
  for id in ids do
    let train := a.filter (·.person != id)
    let test := a.filter (·.person == id)
    let avg := mean (personMeans train (·.y))
    let xx := mean (personMeans train (·.x))
    let spread := mean (personMeans train fun p => sq (p.x-xx))
    guard (spread > 0)
    let z := fun (x : Float) => (x-xx)/spread.sqrt
    let pred ← if t.binary then do
        let rows := train.map fun p =>
          VascularRisk.Row.mk #[1,z p.x] p.y (1 / Float.ofNat (train.filter (·.person == p.person)).size)
        let b ← VascularRisk.fit rows (Float.ofNat train.size / Float.ofNat (ids.length-1))
        pure (fun x => VascularRisk.probability b #[1,z x])
      else do
        let slope := mean (personMeans train fun p => z p.x * (p.y-avg))
        pure (fun x => avg+slope*z x)
    let loss := fun (v : Float) => if t.binary then sq v else v.abs
    persistence := persistence.push (mean (test.map (fun p => p.y.abs)))
    base := base.push (mean (test.map (fun p => loss (p.y-avg))))
    fitted := fitted.push (mean (test.map (fun p => loss (p.y-pred p.x))))
  let carry := if t == .immune then
      let losses := data.map fun l => Point.mk l.person l.macrophage l.macrophage1
      s!", persistence {mean (personMeans losses fun z => sq (z.x-z.y))}"
    else ""
  let extra := if t.binary then s!"positive lesions {(a.filter (·.y == 1)).size}, Brier"
    else s!"no change {mean persistence}, MAE"
  return s!"{t.label}, {a.size} lesions/{ids.length} people, {extra}, mean {mean base}, dynamic {mean fitted}{carry}"

/-- The Beijing workbook distributes only z-scored biomarkers and progression
    labels. Use bounded positive drivers centered at one, never treat z as mg/dL. -/
structure Biomarker where
  sdLDL : Float
  crp : Float
  foldOrTime : Float
  outcome : Float

inductive Spec where
  | lipid | both | interaction | coupled
  deriving BEq, Repr

def activity (z : Float) := 2 / (1 + Float.exp (-z))

def markerFeatures (spec : Spec) (a : Biomarker) : Option VascularRisk.Row := do
  let x := #[1.0,a.sdLDL]
  let both := x.push a.crp
  let v ← match spec with
    | .lipid => some x
    | .both => some both
    | .interaction => some (both.push (a.sdLDL*a.crp))
    | .coupled => do
      let d : Drive := {supply := activity a.sdLDL, inflammatory := activity a.crp}
      let s ← run {} {} [(6.1,d)]
      pure (both ++ #[s.lipid,s.immune,s.cap,s.mineral,s.breach,s.clot])
  return ⟨v,a.outcome,1⟩

/-- Harrell concordance on the random subcohort only. A shorter observed
    event must precede the other follow-up. No risk calibration across endpoints. -/
def concordance (events : Array Biomarker) (scores : Array Float) (controls : Nat := events.size) : Option (Float × Nat) := do
  guard (events.size == scores.size && controls ≤ events.size)
  let mut pairs := 0
  let mut wins := 0.0
  for h : i in [:events.size] do
    if events[i].outcome != 1 then continue
    for hj : j in [:events.size] do
      if j ≥ controls then break
      if events[j].foldOrTime ≤ events[i].foldOrTime then continue
      pairs := pairs+1
      if scores[i]! > scores[j]! then wins := wins+1
      else if scores[i]! == scores[j]! then wins := wins+0.5
  guard (pairs > 0)
  return (wins/Float.ofNat pairs,pairs)

def markerReport (train events extra : Array Biomarker) (spec : Spec) : Option String := do
  let rows ← train.mapM (markerFeatures spec)
  let mut scores : Array VascularRisk.Score := #[]
  for f in [:5] do
    let keep := fun (i : Nat) => (train[i]?.map (·.foldOrTime)) == some (Float.ofNat f)
    let indexes := Array.range train.size
    let b ← VascularRisk.fit ((indexes.filter (fun i => !keep i)).map (fun i => rows[i]!))
    for i in indexes.filter keep do
      scores := scores.push ⟨VascularRisk.probability b rows[i]!.x,rows[i]!.y == 1,1⟩
  guard (scores.size == train.size)
  let roc ← VascularRisk.auc scores
  let loss := mean (scores.map fun s => sq (s.p - if s.event then 1 else 0))
  let b ← VascularRisk.fit rows
  let v ← events.mapM (markerFeatures spec)
  let (c,n) ← concordance events (v.map fun row => VascularRisk.probability b row.x)
  guard (extra.all (·.outcome == 1))
  let all := events ++ extra
  let vv ← all.mapM (markerFeatures spec)
  let (cc,nn) ← concordance all (vv.map fun row => VascularRisk.probability b row.x) events.size
  return s!"{(reprStr spec).splitOn "." |>.getLastD ""} CV AUC {roc}, Brier {loss}, external ASCVD C {c} ({n} pairs), all cases vs sampled risk sets {cc} ({nn} pairs)"

end NutriForm.Validation.Artery
