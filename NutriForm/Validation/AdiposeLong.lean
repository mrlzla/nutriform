module
public import NutriForm.Paths
public import NutriForm.Validation.MealHistory
public import NutriForm.Validation.Sensitivity
public import NutriForm.Validation.StudyRegistry
meta import NutriForm.Validation.StudyRegistry

/-! Repeated standardized meal challenges. Source fits use first visits only.
    The second visit tests both forecasts from the earlier meal and conditional
    predictions given the new insulin trajectory. -/
@[expose] public section
namespace NutriForm.Validation.AdiposeLong
open MealHistory (scalar mean)
open VascularRisk (Vec)

structure Study where
  name : String
  people : Nat
  glycerolCheck : Bool
  minutes : List Nat

def registry : Except String (List Study) := do
  let name := "adipose-meals.tsv"
  let studies ← StudyRegistry.read name (include_str "../../data/curated/studies/adipose-meals.tsv")
    ["study","people","glycerol_check","minutes"] fun fields => do
      let [s,n,g,t] := fields | none
      let people ← n.toNat?
      let check ← StudyRegistry.flag g
      let times ← (t.splitOn "+").mapM String.toNat?
      guard (StudyRegistry.token s && people ≥ 2 && times.length ≥ 2 && times.head? == some 0 &&
        (times.zip times.tail).all (fun (t,u) => t < u))
      return ⟨s,people,check,times⟩
  let [first,last] := studies | throw s!"{name}: expected two transfer cohorts"
  unless StudyRegistry.unique studies Study.name && first.minutes == last.minutes do
    throw s!"{name}: need distinct cohorts on a common meal grid"
  return studies

#guard registry.isOk

def studies := registry.toOption.getD []

def grid := ((studies.head?).map (·.minutes)).getD [] |>.toArray

structure Draw where
  study : String
  person : Nat
  visit : Nat
  minute : Nat
  insulin : Float
  ffa : Float
  glycerol : Option Float
  deriving Inhabited

def parse (line : String) : Option Draw := do
  let [s,n,j,t,i,f,g] := line.splitOn "\t" | none
  let p ← n.toNat?
  let visit ← j.toNat?
  let minute ← t.toNat?
  let insulin ← scalar i
  let fatty ← scalar f
  let glycerol ← if g == "NA" then some none else some <$> scalar g
  guard (studies.any (·.name == s) && visit ≤ 1 && p > 0 && grid.contains minute &&
    insulin > 0 && fatty > 0 && glycerol.all (· > 0))
  return ⟨s,p,visit,minute,insulin,fatty,glycerol⟩

structure Visit where
  insulin : Vec
  ffa : Vec
  glycerol : Option Vec
  deriving Inhabited

structure Visits where
  study : String
  before : Visit
  after : Visit
  deriving Inhabited

def suppression (values : Vec) : Vec :=
  values.map fun x => (100.0 : Float)*((1.0 : Float)-x/values[0]!)

def checkedPrepare (rows : Array Draw) : Except String (Array Visits) := do
  let mut result := #[]
  for study in studies do
    let group := rows.filter (·.study == study.name)
    let ids := (group.map (·.person)).toList.eraseDups
    for p in ids do
      let readVisit := fun (j : Nat) => do
        let v := (group.filter fun x => x.person == p && x.visit == j).qsort (·.minute < ·.minute)
        unless v.map (·.minute) == grid do
          throw s!"{study.name} participant {p}, visit {j}: expected minutes {grid}, found {v.map (·.minute)}"
        let gly := (v.mapM Draw.glycerol).map suppression
        return Visit.mk (v.map (·.insulin)) (suppression (v.map (·.ffa))) gly
      result := result.push ⟨study.name, ← readVisit 0, ← readVisit 1⟩
  return result

def prepare (rows : Array Draw) : Option (Array Visits) := (checkedPrepare rows).toOption

structure Parameters where
  halfRise : Float
  tau : Float
  deriving Inhabited, Repr

/-- Assume midpoint insulin over a sampling interval. A first-order lag
    follows the saturating drive. This models measured suppression, not
    absolute lipolytic flux. Insulin is in µU/mL and tau in minutes. -/
def trajectory (p : Parameters) (i : Vec) : Vec := Id.run do
  let mut out : Vec := #[0]
  for j in [1:grid.size] do
    let extra : Float := max 0.0 ((i[j-1]! + i[j]!)/(2.0 : Float) - i[0]!)
    let target : Float := 100*extra/(p.halfRise + extra)
    let step : Float := Float.ofNat (grid[j]! - grid[j-1]!)
    let decay := Float.exp (-step / p.tau)
    out := out.push (decay*out.back! + (1-decay)*target)
  return out

def riseGrid : List Float := [1,2,3,4,5,6,8,10,12,16,20,25,30,40,50,65,80,100,150,200]
def tauGrid : List Float := [5,10,15,20,30,45,60,90,120]

def candidates (lags : List Float) : List Parameters :=
  lags.flatMap fun tau => riseGrid.map fun k => ⟨k, tau⟩

/-- Predictions and outcomes are paired within each first visit. -/
def samples (src : Array Visits) (p : Parameters) : Array (Array (Float × Float)) :=
  src.map fun r => (trajectory p r.before.insulin).zip r.before.ffa

def floatSSE (pairs : Array (Array (Float × Float))) : Float :=
  (pairs.map fun visit => (visit.map fun (predicted, observed) =>
    let e := predicted - observed
    e * e).sum).sum

/-- Squared-error sum after decoding each prediction and outcome individually. -/
def exactSSE (pairs : Array (Array (Float × Float))) : Option Rat := do
  let losses ← pairs.mapM fun visit => visit.mapM fun (predicted, observed) => do
    let x ← Sensitivity.binary64 predicted
    let y ← Sensitivity.binary64 observed
    let e := x - y
    return e * e
  return (losses.map Array.sum).sum

def scoreTolerance : Rat := 1 / 100000000

structure Score where
  parameters : Parameters
  rounded : Rat
  exact : Rat

def evaluate (src : Array Visits) (p : Parameters) : Option Score := do
  let pairs := samples src p
  let exact ← exactSSE pairs
  let rounded ← Sensitivity.binary64 (floatSSE pairs)
  guard ((rounded - exact).abs ≤ scoreTolerance)
  return ⟨p, rounded, exact⟩

def better (best other : Score) : Score :=
  if other.exact < best.exact then other else best

def select : List Score → Option Score
  | [] => none
  | first :: rest => some (rest.foldl better first)

def fitScore (src : Array Visits) (excluded : String) (lags : List Float) : Option Score := do
  guard (!src.isEmpty && src.all (·.study != excluded) && !lags.isEmpty)
  let scores ← (candidates lags).mapM (evaluate src)
  select scores

def fit (src : Array Visits) (excluded : String) (lags := tauGrid) : Option Parameters :=
  (fitScore src excluded lags).map Score.parameters

def error (y pred : Vec) (last : Bool) : Float :=
  if last then (y.back! - pred.back!).abs
  else (y.zipWith (fun a b => (a-b).abs) pred).sum / (grid.size - 1).toFloat

abbrev se := NutriForm.Statistics.seMean

structure Forecast where
  outcome : Vec
  prior : Vec
  lagged : Vec
  shared : Vec
  personal : Vec
  localK : Float

def header := "train,test,marker,scope,method,train_n,test_n,half_rise,tau,mean_local_k,local_k_edges,mae_pp,gain_vs_copy,paired_se"

def checkedReport (rows : Array Visits) : Except String (Array String) := do
  let mut out := #[header]
  for study in studies do
    let test := study.name
    let src := rows.filter (·.study != test)
    let group := rows.filter (·.study == test)
    let some p := fit src test | throw s!"{test}: held-out study lag fit or certification failed"
    let usual := (Array.range grid.size).map fun j => mean (src.map (fun x => x.before.ffa[j]!))
    for gly in [false,true] do
      if gly && !study.glycerolCheck then continue
      let marker := if gly then "glycerol_check" else "ffa"
      let mut forecasts := #[]
      for (r, index) in group.toList.zipIdx do
        let old := if gly then r.before.glycerol else some r.before.ffa
        let next := if gly then r.after.glycerol else some r.after.ffa
        let some y := next | continue
        let some x := old | continue
        let some personal := fit #[r] "local" [p.tau]
          | throw s!"{test}, {marker}, challenge {index + 1}: first-visit fit or certification failed"
        forecasts := forecasts.push (Forecast.mk y x (trajectory personal r.before.insulin)
          (trajectory p r.after.insulin) (trajectory personal r.after.insulin) personal.halfRise)
      unless forecasts.size ≥ 2 do
        throw s!"{test}, {marker}: need at least two paired challenges, found {forecasts.size}"
      let ks := forecasts.map Forecast.localK
      let edges := (ks.filter fun v => v == 1 || v == 200).size
      for last in [false,true] do
        let methods := [("prior_visit",Forecast.prior),("prior_insulin_fit",Forecast.lagged),
          ("concurrent_insulin",Forecast.shared),("concurrent_personal",Forecast.personal)]
        let all := if gly then methods else ("source_time_mean",fun _ => usual) :: methods
        for (label,f) in all do
          let losses := forecasts.map fun r => error r.outcome (f r) last
          let gains := (forecasts.map fun r => error r.outcome r.prior last).zipWith (· - ·) losses
          let scope := if last then s!"minute{grid.back!}" else "postmeal"
          let key := s!"{src[0]!.study},{test},{marker},{scope},{label},{src.size},{forecasts.size}"
          out := out.push s!"{key},{p.halfRise},{p.tau},{mean ks},{edges},{mean losses},{mean gains},{se gains}"
  return out

def report (rows : Array Visits) : Option (Array String) := (checkedReport rows).toOption

def run : IO UInt32 := do
  let file ← NutriForm.Paths.data "build/intervention-ir/meals.tsv"
  unless ← System.FilePath.pathExists file do
    IO.eprintln s!"{file}: missing meal panel. Run scripts/prepare_intervention_ir.py"
    return 2
  let columns := "study\tperson\tvisit\tminute\tinsulin\tffa\tglycerol"
  let lines ← IO.FS.lines file
  unless lines[0]? == some columns do
    IO.eprintln s!"{file}:1: expected TSV columns {columns}"
    return 2
  let mut draws := #[]
  for i in [1:lines.size] do
    let some draw := parse lines[i]! | do
      IO.eprintln s!"{file}:{i + 1}: invalid meal draw. Check study, visit, minute, identifier and concentrations."
      return 2
    draws := draws.push draw
  let data ← match checkedPrepare draws with
    | .error msg => do
      IO.eprintln s!"{file}: {msg}"
      return 2
    | .ok data => pure data
  for study in studies do
    let count := data.countP (·.study == study.name)
    unless count == study.people do
      IO.eprintln s!"{file}: {study.name}: expected {study.people} paired challenges, found {count}"
      return 2
  match checkedReport data with
  | .error msg => IO.eprintln msg; return 1
  | .ok scores =>
    for line in scores do IO.println line
    return 0

end NutriForm.Validation.AdiposeLong
