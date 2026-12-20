module
public import NutriForm.Validation.InputTable
public import NutriForm.Paths
public import NutriForm.Validation.PersonalGlucose

/-! Each outer study is untouched during population fitting, choice of
    offset penalty, personal slope tuning and residual-band construction. -/
@[expose] public section
namespace NutriForm.Validation.PersonalTransfer
open PersonalGlucose
open VascularRisk (Vec)

structure Record where
  study : String
  person : Nat
  session : Nat
  x : Input
  y : Outcome
  deriving Inhabited

def columns := "study\tperson\tsession\tminute\tpre\ttrend\tcarbs\tchange\tpeak\tclock\tactivity\tsleep\tbolus"

def optional (v : String) : Option (Option Float) :=
  if v == "NA" then some none else some <$> MealHistory.scalar v

def parse (line : String) : Option Record := do
  let (base,other) := (line.splitOn "\t").splitAt 8
  let m ← MealHistory.parse (String.intercalate "\t" base)
  let [peak,clock,a,s,b] := other | none
  let x := Input.mk m.minute m.pre m.trend m.carbs (← clock.toNat?) (← optional a)
    (← optional s) (← optional b)
  let y := Outcome.mk m.delta (← MealHistory.scalar peak)
  guard (x.valid && y.validFor x)
  return ⟨m.study,m.person,m.session,x,y⟩

abbrev Panel := Array Record

def loadPanel : IO (Option Panel) := do
  let file ← NutriForm.Paths.data "build/sensor-panel/personal.tsv"
  unless ← System.FilePath.pathExists file do
    IO.eprintln "Prepare the public data with python3 -B scripts/prepare_personal_glucose.py"
    return none
  let some rows ← InputTable.read file columns parse "invalid study, session, meal context or glucose outcome" | return none
  let mut available : Std.HashMap (String × Nat × Nat) Nat := {}
  for h : i in [:rows.size] do
    let r := rows[i]
    let key := (r.study,r.person,r.session)
    if r.x.minute < available.getD key 0 then
      IO.eprintln s!"{file}:{i+2}: {r.study} meal is out of order or within the previous 120-minute response window"
      return none
    available := available.insert key (r.x.minute+120)
  for study in MealHistory.studies do
    unless rows.any (·.study == study) do
      IO.eprintln s!"{file}: missing registered glucose study {study}"
      return none
  return some rows

inductive Target where
  | average | peak
  deriving Repr, BEq

def Target.label : Target → String
  | .average => "mean"
  | .peak => "peak"

def Target.value (target : Target) (r : Record) : Float :=
  if target == .average then r.y.meanRise else r.y.peakRise

def reference (rows : Panel) (target : Target) : MealHistory.Panel :=
  rows.map fun r => ⟨r.study,r.person,r.session,r.x.minute,r.x.pre,r.x.trend,r.x.carbs,target.value r⟩

structure Fit where
  population : Vec
  offset : Option Nat
  rule : Rule
  radius : Float
  sourceMAE : Float
  deriving Inhabited

structure Prediction where
  person : Nat
  history : Nat
  observed : Float
  frozen : Float
  offset : Float
  personal : Float
  pastError : Float
  deriving Inhabited

abbrev Series := Array Prediction

/-- Only one target study per call. Predictions use a fresh state for
    every person and recording. A rejected overlapping window aborts the run.
    `step` performs each observation update and may also report a numerical gap. -/
def replayWith (step : Pending → Float → Option (State × Rat)) (target : Target) (data : Panel)
    (b : Vec) (k : Option Nat) (r : Rule) : Option (Series × Rat) := do
  let start ← initial r
  let row ← data[0]?
  let mut states : Std.HashMap (Nat × Nat) (State × MealHistory.Memory × Float) := {}
  let mut rows := #[]
  let mut worst : Rat := 0
  for sample in data do
    guard (row.study == sample.study && sample.y.validFor sample.x)
    let id := (sample.person,sample.session)
    let (state,memory,total) := states.getD id (start,{},0)
    let result ← forecast b r state sample.x
    let old := MealHistory.forecast memory result.population k
    let y := target.value sample
    rows := rows.push (Prediction.mk sample.person state.count y result.population old result.estimate total)
    let (next, gap) ← step result y
    worst := max worst gap
    states := states.insert id (next,MealHistory.update memory result.population y,total+(result.estimate-y).abs)
  return (rows, worst)

def replay (target : Target) (data : Panel) (b : Vec) (k : Option Nat) (r : Rule) :
    Option Series :=
  (replayWith (fun p y => do return (← observe p y, 0)) target data b k r).map (·.1)

def distance (r : Prediction) := (r.observed-r.personal).abs

def personMeans (rows : Series) (f : Prediction → Float) : Vec := Id.run do
  let mut sums : Std.HashMap Nat (Float × Nat) := {}
  for row in rows do
    let (z,n) := sums.getD row.person (0,0)
    sums := sums.insert row.person (z+f row,n+1)
  return sums.toArray.map fun (_,s,n) => s/Float.ofNat n

def mean (rows : Series) (f : Prediction → Float) := MealHistory.mean (personMeans rows f)

def candidates (offset : Option Nat) : List Rule :=
  let prior := Float.ofNat (max 1 (offset.getD 50))
  [false,true].flatMap fun context =>
    [false,true].flatMap fun decay => [3,15,75].map fun slope =>
      Rule.mk prior slope context decay

structure Inner where
  data : Panel
  population : Vec

/-- Source studies contribute equally and so do people within each source.
    This is an empirical band from training folds, without a coverage guarantee. -/
def band (series : List Series) : Option Float := do
  let mut pairs : Array (Float × Float) := #[]
  for group in series do
    let mut sizes : Std.HashMap Nat Nat := {}
    for p in group do sizes := sizes.insert p.person (1+sizes.getD p.person 0)
    for p in group do
      pairs := pairs.push (distance p,1/Float.ofNat (series.length*sizes.size*sizes[p.person]!))
  let mut total := 0.0
  for (err,w) in pairs.qsort (fun a b => a.1 < b.1) do
    total := total+w
    if total ≥ 0.8 then return err
  none

def fit (src : Panel) (excluded : String) (target : Target) : Option Fit := do
  let names := MealHistory.studies.filter (· != excluded)
  guard ((excluded == "deployment" || MealHistory.studies.contains excluded) &&
    src.all (fun r => names.contains r.study) && names.all (fun name => src.any (·.study == name)))
  let legacy := reference src target
  let k ← MealHistory.tune legacy excluded
  let population := (← MealHistory.certifiedFit legacy excluded).coefficients
  let folds ← names.mapM fun name => do
    let b ← MealHistory.fit (legacy.filter (·.study != name)) name
    return Inner.mk (src.filter (·.study == name)) b
  let results ← (candidates k).mapM fun rule => do
    let held ← folds.mapM fun f => do
      let events ← replay target f.data f.population k rule
      let later := events.filter (·.history > 0)
      guard (!later.isEmpty)
      return later
    let losses := (held.map (mean · distance)).toArray
    return (rule,held,losses)
  let (r,held,losses) ← StudySelection.choose names.length (·.2.2) results
  let loss := MealHistory.mean losses
  guard (loss > 0)
  return ⟨population,k,r,← band held,loss⟩

/-- Smooth the previous absolute errors with the equivalent of ten source
    observations. The first outcome enters the scale only after it is known. -/
def personalRadius (f : Fit) (n : Nat) (pastError : Float) : Float :=
  f.radius * (10*f.sourceMAE+pastError)/((10+Float.ofNat n)*f.sourceMAE)

def intervalScore (err radius : Float) := 2*radius + 10*max 0 (err-radius)

def header := "test,target,subset,variant,history,people,meals,prior,penalty,context,decay,frozen_mae,offset_mae,personal_mae,gain,gain_se,people_better,bias,radius80,coverage,fixed_score,personal_radius,personal_coverage,personal_score"

def lines (study : String) (target : Target) (subset variant : String)
    (f : Fit) (data : Panel) (rule : Rule) : Option (List String) := do
  guard (data.all (·.study == study))
  let rows ← replay target data f.population f.offset rule
  let groups := if variant == "selected" && subset == "all" then
    [("first",0,0),("updated",1,10000000),("one_to_three",1,3),
     ("four_to_nine",4,9),("ten_plus",10,10000000)] else [("updated",1,10000000)]
  let mut out := []
  for (label,lo,hi) in groups do
    let a := rows.filter fun p => lo ≤ p.history && p.history ≤ hi
    let err := fun p => (Prediction.offset p - p.observed).abs
    let gains := personMeans a (fun p => err p - distance p)
    guard (gains.size > 1)
    let n := Float.ofNat gains.size
    let gain := MealHistory.mean gains
    let se := ((gains.map fun x => (x-gain)*(x-gain)).sum/(n*(n-1))).sqrt
    let frozen := mean a (fun p => (p.frozen-p.observed).abs)
    let core := s!"{study},{target.label},{subset},{variant},{label},{gains.size},{a.size}"
    let settings := s!"{(f.offset.map toString).getD "frozen"},{rule.slopes},{rule.context},{rule.decay}"
    let score := s!"{frozen},{mean a err},{mean a distance},{gain},{se},{(gains.filter (· > 0)).size}"
    let bias := mean a (fun p => p.personal-p.observed)
    let interval := if variant == "selected" && label != "first" then
      let rad := fun p => personalRadius f (Prediction.history p) p.pastError
      let fixed := mean a (fun p => intervalScore (distance p) f.radius)
      let cover := mean a (fun p => if distance p ≤ rad p then 1 else 0)
      let adaptive := mean a (fun p => intervalScore (distance p) (rad p))
      s!"{f.radius},{mean a (fun p => if distance p ≤ f.radius then 1 else 0)},{fixed},{mean a rad},{cover},{adaptive}"
      else ",,,,,"
    out := out ++ [s!"{core},{settings},{score},{bias},{interval}"]
  return out

def report (data : Panel) : Option (List String) := do
  let mut out := [header]
  for subset in ["all","1_to_200g"] do
    let rows := if subset == "all" then data else data.filter fun p => 1 ≤ p.x.carbs && p.x.carbs ≤ 200
    for target in [Target.average,.peak] do
      for study in MealHistory.studies do
        let f ← fit (rows.filter (·.study != study)) study target
        let test := rows.filter (·.study == study)
        out := out ++ (← lines study target subset "selected" f test f.rule)
        if subset == "all" then
          for (name,rule) in [("core",{f.rule with context := false,decay := false}),
                              ("context",{f.rule with context := true,decay := false}),
                              ("decay",{f.rule with context := true,decay := true})] do
            out := out ++ (← lines study target subset name f test rule)
  return out

def run : IO UInt32 := do
  let some data ← loadPanel | return 2
  let some result := report data | do IO.eprintln "Personal glucose replay needs repeated meals from at least two participants in each held-out group and a positive source loss."; return 1
  for line in result do IO.println line
  return 0

end NutriForm.Validation.PersonalTransfer
