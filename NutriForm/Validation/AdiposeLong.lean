module
public import NutriForm.Paths
public import NutriForm.Validation.MealHistory
public import NutriForm.Validation.Sensitivity

/-! Repeated standardized meal challenges. Source fits use first visits only.
    The second visit tests both forecasts from the earlier meal and conditional
    predictions given the new insulin trajectory. -/
@[expose] public section
namespace NutriForm.Validation.AdiposeLong
open MealHistory (scalar mean)
open VascularRisk (Vec)

def grid := #[0,15,30,45,60,90,120]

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
  let glucoseTime ← t.toNat?
  let insulin ← scalar i
  let fatty ← scalar f
  let glycerol ← if g == "NA" then some none else some <$> scalar g
  guard (["Bath","Cold"].contains s && visit ≤ 1 && p > 0 && grid.contains glucoseTime &&
    insulin > 0 && fatty > 0 && glycerol.all (· > 0))
  return ⟨s,p,visit,glucoseTime,insulin,fatty,glycerol⟩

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

def prepare (rows : Array Draw) : Option (Array Visits) := do
  let mut result := #[]
  for s in ["Bath","Cold"] do
    let group := rows.filter (·.study == s)
    let ids := (group.map (·.person)).toList.eraseDups
    for p in ids do
      let visits ← [0,1].mapM fun j => do
        let v := (group.filter fun x => x.person == p && x.visit == j).qsort (·.minute < ·.minute)
        guard (v.map (·.minute) == grid)
        let gly := (v.mapM Draw.glycerol).map suppression
        return Visit.mk (v.map (·.insulin)) (suppression (v.map (·.ffa))) gly
      let [first,last] := visits | none
      result := result.push ⟨s,first,last⟩
  return result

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
  else (y.zipWith (fun a b => (a-b).abs) pred).sum / 6

abbrev se := NutriForm.Statistics.seMean

structure Forecast where
  outcome : Vec
  prior : Vec
  lagged : Vec
  shared : Vec
  personal : Vec
  localK : Float

def header := "train,test,marker,scope,method,train_n,test_n,half_rise,tau,mean_local_k,local_k_edges,mae_pp,gain_vs_copy,paired_se"

def report (rows : Array Visits) : Option (Array String) := do
  let mut out := #[header]
  for test in ["Cold","Bath"] do
    let src := rows.filter (·.study != test)
    let group := rows.filter (·.study == test)
    let p ← fit src test
    let usual := (Array.range grid.size).map fun j => mean (src.map (fun x => x.before.ffa[j]!))
    for gly in [false,true] do
      if gly && test == "Cold" then continue
      let mut forecasts := #[]
      for r in group do
        let old := if gly then r.before.glycerol else some r.before.ffa
        let next := if gly then r.after.glycerol else some r.after.ffa
        let some y := next | continue
        let some x := old | continue
        let personal ← fit #[r] "local" [p.tau]
        forecasts := forecasts.push (Forecast.mk y x (trajectory personal r.before.insulin)
          (trajectory p r.after.insulin) (trajectory personal r.after.insulin) personal.halfRise)
      guard (forecasts.size ≥ 2)
      let ks := forecasts.map Forecast.localK
      let edges := (ks.filter fun v => v == 1 || v == 200).size
      for last in [false,true] do
        let methods := [("prior_visit",Forecast.prior),("prior_insulin_fit",Forecast.lagged),
          ("concurrent_insulin",Forecast.shared),("concurrent_personal",Forecast.personal)]
        let all := if gly then methods else ("source_time_mean",fun _ => usual) :: methods
        for (label,f) in all do
          let losses := forecasts.map fun r => error r.outcome (f r) last
          let gains := (forecasts.map fun r => error r.outcome r.prior last).zipWith (· - ·) losses
          let marker := if gly then "glycerol_check" else "ffa"
          let scope := if last then "minute120" else "postmeal"
          let key := s!"{src[0]!.study},{test},{marker},{scope},{label},{src.size},{forecasts.size}"
          out := out.push s!"{key},{p.halfRise},{p.tau},{mean ks},{edges},{mean losses},{mean gains},{se gains}"
  return out

def run : IO UInt32 := do
  let file ← NutriForm.Paths.data "build/intervention-ir/meals.tsv"
  unless ← System.FilePath.pathExists file do
    IO.eprintln "Prepare the intervention records with scripts/prepare_intervention_ir.py"
    return 2
  let head :: rows := (← IO.FS.readFile file).trimAscii.toString.splitOn "\n" | return 2
  unless head == "study\tperson\tvisit\tminute\tinsulin\tffa\tglycerol" do return 2
  let some data := (rows.toArray.mapM parse).bind prepare | return 2
  let some scores := report data | return 1
  for line in scores do IO.println line
  return 0

end NutriForm.Validation.AdiposeLong
