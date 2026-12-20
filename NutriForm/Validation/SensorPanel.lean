module
public import NutriForm.Validation.VerifiedLinear
public import NutriForm.Paths
public import NutriForm.Validation.ProcessingCohort
public import NutriForm.Numbers

/-! Calibration of matched CGM meal contrasts, using complete studies as
external folds. The full-channel model can also be evaluated on disjoint
participants when a single source measures all of its inputs. -/
@[expose] public section
namespace NutriForm.Validation.SensorPanel

open VascularRisk (Vec)

structure Pair where
  study : String
  person : Nat
  pre : Float
  trend : Float
  carbs : Option Float
  activity : Option Float
  sleepHours : Option Float
  bolus : Option Float
  observed : Float

abbrev Panel := Array Pair

def header := "study\tperson\tpre\ttrend\tcarbs\tactivity\tsleep\tinsulin\tcontrast"

def number (s : String) : Option Float := do
  let r ← CLI.parseRat s
  let v := Float.ofInt r.num / Float.ofNat r.den
  guard v.isFinite
  return v

def measured (s : String) : Option (Option Float) :=
  if s == "NA" then some none else some <$> number s

def parse (line : String) : Option Pair := do
  let [study,person,b,d,c,a,s,i,y] := line.splitOn "\t" | none
  let person ← person.toNat?
  let pre ← number b
  let trend ← number d
  let carbs ← measured c
  let activity ← measured a
  let sleep ← measured s
  let bolus ← measured i
  let observed ← number y
  guard (!study.isEmpty && pre.abs ≤ 25.000001 && trend.abs ≤ 15.000001 &&
    carbs.all (· ≥ 0) && activity.all (fun v => v == -1 || v == 0 || v == 1) &&
    sleep.all (fun v => v.abs ≤ 16))
  return ⟨study,person,pre,trend,carbs,activity,sleep,bolus,observed⟩

inductive Context
  | meal | activity | sleep | insulin | full
  deriving BEq

def Context.label : Context → String
  | .meal => "carbohydrate"
  | .activity => "activity"
  | .sleep => "sleep"
  | .insulin => "insulin"
  | .full => "all channels"

def featurePair (context : Context) (r : Pair) : Option (Vec × Vec) := do
  let pre := #[1, r.pre/25, r.trend/15]
  let meal := pre.push ((← r.carbs) / 50)
  match context with
  | .meal => return (pre, meal)
  | .activity => return (meal, meal.push (← r.activity))
  | .sleep => return (meal, meal.push (← r.sleepHours))
  | .insulin => return (meal, meal.push ((← r.bolus) / 5))
  | .full => return (meal, meal ++ #[← r.activity, ← r.sleepHours, (← r.bolus) / 5])

structure Sample where
  pair : Pair
  baseline : Vec
  enriched : Vec

def examples (data : Panel) (context : Context) : Array Sample :=
  data.filterMap fun r => (featurePair context r).map fun (a,b) => ⟨r,a,b⟩

def studyIds (data : Array Sample) : List String :=
  (data.toList.map (·.pair.study)).eraseDups

def people (data : Array Sample) : List (String × Nat) :=
  (data.toList.map fun r => (r.pair.study,r.pair.person)).eraseDups

/-- Each study has the same total weight, and each participant within a
study has the same total weight. -/
def weights (data : Array Sample) : Array Float := Id.run do
  let mut pairs : Std.HashMap (String × Nat) Nat := {}
  let mut participants : Std.HashMap String Nat := {}
  for r in data do
    let id := (r.pair.study,r.pair.person)
    let n := pairs[id]?.getD 0
    pairs := pairs.insert id (n + 1)
    if n == 0 then
      participants := participants.insert r.pair.study (participants[r.pair.study]?.getD 0 + 1)
  return data.map fun r =>
    let n := pairs[(r.pair.study,r.pair.person)]?.getD 1
    let p := participants[r.pair.study]?.getD 1
    1 / Float.ofNat (n*p)

def predict (beta x : Vec) : Float := (beta.zipWith (· * ·) x).sum

structure FoldScore where
  holdout : String
  persons : Nat
  pairs : Nat
  contrast : Float
  zeroMAE : Float
  baselineMAE : Float
  enrichedMAE : Float
  enrichedBias : Float

def estimate (train test : Array Sample) (holdout : String) : Option FoldScore := do
  guard (train.size ≥ 20 && test.size ≥ 10 && (people train).length ≥ 5 &&
    (people test).length ≥ 2)
  let weighted := train.zip (weights train)
  let fit := fun (x : Sample → Vec) =>
    VerifiedLinear.fit (weighted.map fun (r,w) => ⟨x r,r.pair.observed,w⟩) 1
  let simple ← fit (·.baseline)
  let enriched ← fit (·.enriched)
  let test := test.zip (weights test)
  let w := (test.map Prod.snd).sum
  let avg := fun (f : Sample → Float) => (test.map (fun (r,p) => p*f r)).sum / w
  let error := fun r => predict enriched r.enriched - r.pair.observed
  return ⟨holdout,(people (test.map Prod.fst)).length,test.size,avg (·.pair.observed),
    avg (fun r => r.pair.observed.abs),
    avg (fun r => (predict simple r.baseline - r.pair.observed).abs),
    avg (fun r => (error r).abs),avg error⟩

/-- For study transfer, all rows of the held-out study are removed before fitting.
A study needs at least 20 complete pairs and five participants to enter rotation. -/
def studyFolds (data : Array Sample) : List FoldScore := Id.run do
  let eligible := (studyIds data).filter fun s =>
    let cohort := data.filter (·.pair.study == s)
    cohort.size ≥ 20 && (people cohort).length ≥ 5
  let analysis := data.filter fun r => eligible.contains r.pair.study
  return eligible.filterMap fun s =>
    estimate (analysis.filter (·.pair.study != s)) (analysis.filter (·.pair.study == s)) s

/-- Internal validation used for channels with a single eligible dataset.
The unfiltered roster preserves participant assignments in sensitivity analysis. -/
def personFolds (data roster : Array Sample) : List FoldScore := Id.run do
  let [study] := studyIds data | return []
  let ids := (people roster).toArray.qsort fun a b => a.2 < b.2
  let part := fun (i : Nat) => (ids.zipIdx.filter (fun (_,j) => j % 3 == i)).map Prod.fst
  return [0,1,2].filterMap fun i =>
    let group := part i
    let member := fun (r : Sample) => group.contains (r.pair.study,r.pair.person)
    estimate (data.filter (fun r => !member r)) (data.filter member) s!"{study} participants {i+1}/3"

def line (score : FoldScore) : String :=
  s!"{score.holdout} | {score.persons} | {score.pairs} | {score.contrast} | " ++
  s!"{score.zeroMAE} | {score.baselineMAE} | {score.enrichedMAE} | {score.enrichedBias}"

def report (data : Panel) : List String := Id.run do
  let mut output := ["CGM matched meal panel (mg/dL)",
    "Cohort | Participants | Matched pairs | Pairs with carbs | Pairs with movement | Pairs with sleep | Pairs with insulin"]
  let ids := (data.toList.map (·.study)).eraseDups
  for s in ids do
    let rows := data.filter (·.study == s)
    let n := (rows.toList.map (·.person)).eraseDups.length
    let count := fun (f : Pair → Option Float) => (rows.filter (fun r => (f r).isSome)).size
    output := output ++ [s!"{s} | {n} | {rows.size} | {count (·.carbs)} | " ++
      s!"{count (·.activity)} | {count (·.sleepHours)} | {count (·.bolus)}"]
  let cases := [Context.meal,.activity,.sleep,.insulin,.full]
  let sensitivity := data.filter fun r => r.carbs.all (· ≤ 250)
  for (title,panel,contexts) in [("",data,cases),
      (" (reported carbs ≤250 g)",sensitivity,[Context.meal,.insulin,.full])] do
    for context in contexts do
      let sample := examples panel context
      let external := studyFolds sample
      let scores := if external.isEmpty then personFolds sample (examples data context) else external
      let validation := if external.isEmpty then "participant holdouts" else "whole-study holdouts"
      output := output ++ [s!"\n{context.label}{title} | {validation}",
        "Holdout | Participants | Pairs | Mean observed contrast | Zero MAE | Baseline MAE | Enriched MAE | Enriched bias"]
      output := output ++ (if scores.isEmpty then ["Insufficient matched coverage"] else scores.map line)
  return output

def run : IO UInt32 := do
  let path : System.FilePath := (← NutriForm.Paths.data "build/sensor-panel/panel.tsv")
  unless ← path.pathExists do
    IO.eprintln "Prepare the public data with python3 -B scripts/prepare_sensor_panel.py"
    return 2
  let h :: rows := (← IO.FS.readFile path).trimAscii.toString.splitOn "\n" | return 2
  unless h == header do
    IO.eprintln "Unexpected sensor panel schema"
    return 2
  let mut data := #[]
  for row in rows do
    let some r := parse row | do
      IO.eprintln s!"Invalid input at sensor panel row {data.size + 2}"
      return 2
    data := data.push r
  let studies := (data.toList.map (·.study)).eraseDups
  unless studies.length ≥ 2 && !(studyFolds (examples data .meal)).isEmpty do
    IO.eprintln "Sensor panel requires at least two eligible meal studies"
    return 2
  for row in report data do IO.println row
  return 0

end NutriForm.Validation.SensorPanel
