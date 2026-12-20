module
public import NutriForm.Validation.VerifiedLinear
public import NutriForm.Paths
public import NutriForm.Validation.SensorPanel

/-! Study-level transfer of context terms around an individual's earlier similar meal. -/
public section
namespace NutriForm.Validation.PriorDay

open VascularRisk (Vec)
open SensorPanel (number measured predict)

structure Meal where
  study : String
  person : Nat
  recording : Nat
  elapsed : Nat
  clock : Nat
  pre : Float
  trend : Float
  carbs : Float
  observed : Option Float
  sleepHours : Option Float
  continuity : Option Float
  midpointAgo : Option Float
  fitbitEfficiency : Option Float
  sleepRating : Option Float
  activeMinutes : Option Float
  dimLightOnsetAgo : Option Float
  deriving Inhabited, Repr

def header := "study\tperson\tsession\telapsed\tclock\tpre\ttrend\tcarbs\tobserved\tsleep_hours\tcontinuity\tsleep_midpoint_minutes_ago\tfitbit_efficiency\tsleep_rating\tactive_prior_day_minutes\tdim_light_melatonin_onset_minutes_ago"

def parse (line : String) : Option Meal := do
  let [s,p,r,t,k,g,d,c,y,h,q,m,f,z,a,o] := line.splitOn "\t" | none
  let (p,r,t,k) ← (·,·,·,·) <$> p.toNat? <*> r.toNat? <*> t.toNat? <*> k.toNat?
  let (g,d,c) ← (·,·,·) <$> number g <*> number d <*> number c
  let (y,h,q,m,f,z,a) ← (·,·,·,·,·,·,·) <$> measured y <*> measured h <*> measured q <*>
    measured m <*> measured f <*> measured z <*> measured a
  let onset ← measured o
  let bounded := fun (x : Option Float) lo hi => x.all fun v => lo ≤ v && v ≤ hi
  guard (!s.isEmpty && p > 0 && r > 0 && k == t % 1440 && g ≥ 35 && g ≤ 500 &&
    d.abs ≤ 465 && c > 0 && c ≤ 250 && bounded y (35-g) (500-g) &&
    bounded h 1 16 && bounded q 0 1 && bounded m 0 1920 && bounded f 0 100 &&
    bounded z 1 5 && bounded a 0 1440 && onset.all (fun v => 0 ≤ v && v < 1440))
  return ⟨s,p,r,t,k,g,d,c,y,h,q,m,f,z,a,onset⟩

inductive Feature
  | continuity | timing | efficiency | rating | activity | measuredPhase
  deriving BEq, Repr

def Feature.label : Feature → String
  | .continuity => "sleep-continuity"
  | .timing => "sleep-midpoint-timing"
  | .efficiency => "fitbit-sleep-efficiency"
  | .rating => "sleep-quality-rating"
  | .activity => "previous-day-activity"
  | .measuredPhase => "measured-circadian-phase"

def features : List Feature := [.continuity,.timing,.efficiency,.rating,.activity]

def clockCycle (minute : Float) : Vec :=
  let θ := 6.283185307179586 * minute / 1440
  #[θ.sin, θ.cos]

/-- Separation from a measured dim-light melatonin onset on the same timeline.
The archived meal cohorts have no melatonin series for fitting a response gain. -/
def dimLightMelatoninPhase (mealMinute onsetMinute : Float) : Option Vec := do
  guard (mealMinute.isFinite && onsetMinute.isFinite &&
    onsetMinute ≤ mealMinute && mealMinute - onsetMinute < 1440)
  return clockCycle (mealMinute - onsetMinute)

def clockDistance (a b : Nat) : Nat :=
  let d := max a b - min a b
  min d (1440-d)

def comparable (current prior : Meal) : Bool :=
  current.study == prior.study && current.person == prior.person &&
    current.recording == prior.recording && prior.elapsed+120 ≤ current.elapsed &&
    prior.elapsed / 1440 < current.elapsed / 1440 && current.elapsed - prior.elapsed ≤ 14*1440 &&
    clockDistance current.clock prior.clock ≤ 90 && (current.carbs-prior.carbs).abs ≤ 15 &&
    (current.pre-prior.pre).abs ≤ 25 && (current.trend-prior.trend).abs ≤ 15

private def Feature.inputs (f : Feature) (r : Meal) : Option (Vec × Vec) := do
  match f with
  | .activity => return (#[], #[(1+(← r.activeMinutes)/30).log])
  | .measuredPhase => return (#[], ← dimLightMelatoninPhase (← r.dimLightOnsetAgo) 0)
  | .continuity => return (#[← r.sleepHours], #[(← r.continuity)*10])
  | .timing => return (#[← r.sleepHours, (← r.continuity)*10], clockCycle (← r.midpointAgo))
  | .efficiency => return (#[← r.sleepHours], #[(← r.fitbitEfficiency)/10])
  | .rating => return (#[← r.sleepHours], #[← r.sleepRating])

private structure Comparison where
  current : Meal
  priorChange : Float
  baseline : Vec
  enriched : Vec
  deriving Inhabited

private def compareMeals (f : Feature) (current prior : Meal) : Option Comparison := do
  let (currentBase,currentExtra) ← f.inputs current
  let (priorBase,priorExtra) ← f.inputs prior
  let previous ← prior.observed
  let subtract := fun (a b : Vec) => a.zipWith (· - ·) b
  let clock := fun (r : Meal) => clockCycle (Float.ofNat r.clock)
  let baseline := #[1, (current.pre-prior.pre)/25, (current.trend-prior.trend)/15,
    (current.carbs-prior.carbs)/15, previous/30] ++ subtract (clock current) (clock prior) ++
    subtract currentBase priorBase
  return ⟨current,previous,baseline,baseline ++ subtract currentExtra priorExtra⟩

private abbrev SessionId := String × Nat × Nat
private abbrev PersonId := String × Nat

private def Meal.session (r : Meal) : SessionId := (r.study,r.person,r.recording)
private def Comparison.person (r : Comparison) : PersonId := (r.current.study,r.current.person)

private def byTime (a b : Meal) : Bool := a.elapsed < b.elapsed

/-- Match only to earlier meals whose complete outcomes are already available.
The baselines and the context fit receive the same complete-case matches. -/
private def comparisons (f : Feature) (meals : Array Meal) : Array Comparison := Id.run do
  let mut sessions : Std.HashMap SessionId (Array Meal) := {}
  let mut result := #[]
  for r in meals.qsort byTime do
    let previous := sessions[r.session]?.getD #[]
    if (f.inputs r).isSome then
      let prior := previous.toList.reverse.find? (comparable r)
      if let some pair := prior.bind (compareMeals f r) then result := result.push pair
      if r.observed.isSome then sessions := sessions.insert r.session (previous.push r)
  return result

private def studyIds (data : Array Comparison) : List String :=
  ((data.toList.map (·.current.study)).eraseDups).mergeSort

private def people (data : Array Comparison) : List PersonId :=
  (data.toList.map (·.person)).eraseDups

private def weights (data : Array Comparison) : Array Float := Id.run do
  let mut count : Std.HashMap PersonId Nat := {}
  let mut personsPerStudy : Std.HashMap String Nat := {}
  for r in data do
    let n := count[r.person]?.getD 0
    count := count.insert r.person (n+1)
    if n == 0 then
      let s := r.current.study
      personsPerStudy := personsPerStudy.insert s (personsPerStudy[s]?.getD 0 + 1)
  return data.map fun r => 1 / Float.ofNat ((count[r.person]?.getD 1) *
    (personsPerStudy[r.current.study]?.getD 1))

private def supported (data : Array Comparison) : Bool :=
  data.size ≥ 20 && (people data).length ≥ 5

private def fit (training : Array Comparison) : Option (Vec × Vec) := do
  let sample := training.zip (weights training)
  let model := fun (x : Comparison → Vec) => VerifiedLinear.fit
    (sample.filterMap fun (r,w) => r.current.observed.map fun y => ⟨x r,y-r.priorChange,w⟩) 1
  return (← model (·.baseline), ← model (·.enriched))

private def score (training test : Array Comparison) : Option String := do
  guard (supported training && supported test)
  let (base,model) ← fit training
  let roster := people test
  let observed ← test.mapM (·.current.observed)
  let loss := (test.zip observed).map fun (r,y) =>
    let target := y-r.priorChange
    (r.person,target.abs,(predict base r.baseline-target).abs,(predict model r.enriched-target).abs)
  let byPerson := roster.map fun person =>
    let rows := (loss.filter (·.1 == person)).map (·.2)
    let avg := fun (g : Float × Float × Float → Float) => (rows.map g).sum / Float.ofNat rows.size
    (avg (·.1),avg (·.2.1),avg (·.2.2))
  let n := Float.ofNat roster.length
  let avg := fun g => ((byPerson.map g).sum : Float) / n
  let b := avg (·.2.1)
  let c := avg (·.2.2)
  let gain := c-b
  let sq := fun (_,p,q) => (q-p-gain)*(q-p-gain)
  let se := ((byPerson.map sq).sum / (n*(n-1))).sqrt
  return s!"{(people training).length},{training.size},{roster.length},{test.size}," ++
    s!"{avg (·.1)},{b},{c},{gain},{se}"

private def eligible (data : Array Comparison) : List String :=
  (studyIds data).filter fun s => supported (data.filter (·.current.study == s))

private def evaluation (feature : Feature) (data : Array Comparison) : List String := Id.run do
  let studies := eligible data
  let mut output := []
  let emit := fun validation heldout train test =>
    (score train test).map fun stats => s!"{feature.label},{validation},{heldout},{stats}"
  if studies.length ≥ 2 then
    for s in studies do
      let train := data.filter fun r => r.current.study != s && studies.contains r.current.study
      let test := data.filter (·.current.study == s)
      if let some row := emit "whole-study" s train test then output := row :: output
  else if let [s] := studies then
    let cohort := data.filter (·.current.study == s)
    let roster := ((people cohort).map (·.2)).mergeSort.toArray
    for i in [:3] do
      let excluded := (roster.zipIdx.filter (fun (_,index) => index % 3 == i)).map Prod.fst
      let held := fun (r : Comparison) => excluded.contains r.current.person
      let train := cohort.filter fun r => !held r
      let test := cohort.filter held
      if let some row := emit "participant-fold" s!"{s} {i+1}/3" train test then output := row :: output
  return output.reverse

private def read (path : System.FilePath) : IO (Option (Array Meal)) := do
  unless ← path.pathExists do
    IO.eprintln s!"Meal records unavailable at {path}"
    return none
  let h :: rows := (← IO.FS.readFile path).trimAscii.toString.splitOn "\n" | return none
  unless h.trimAscii.toString == header && !rows.isEmpty do
    IO.eprintln "Unexpected prior-day TSV schema or empty file"
    return none
  let mut result := #[]
  for row in rows do
    let some r := parse row.trimAscii.toString | do
      IO.eprintln s!"Invalid prior-day TSV at row {result.size + 2}"
      return none
    result := result.push r
  return some result


private def load : IO (Option (Array Meal)) := do
  let prepared ← NutriForm.Paths.data "build/sensor-panel/prior-day.tsv"
  unless ← System.FilePath.pathExists prepared do
    IO.eprintln "Prepare the meal data with python3 -B scripts/prepare_prior_day.py"
    return none
  let some rows ← read prepared | return none
  unless rows.all (·.observed.isSome) do
    IO.eprintln "Prepared meal data include an unobserved glucose outcome"
    return none
  return some rows

def run : IO UInt32 := do
  let some rows ← load | return 2
  let mut count := 0
  IO.println ("feature,validation,holdout,train_participants,train_pairs,test_participants," ++
    "test_pairs,previous_meal_mae,baseline_mae,context_mae,context_minus_baseline_mae,paired_participant_se")
  for f in features do
    let data := comparisons f rows
    let output := evaluation f data
    if output.isEmpty then
      IO.eprintln s!"Insufficient covered folds for {f.label}"
    for row in output do IO.println row
    count := count + output.length
  return if count == 0 then 2 else 0

private def failure (message : String) : IO UInt32 := do
  IO.eprintln message
  return 2

/-- Issue one local forecast from a previous comparable meal with completed CGM.
For a supported external transfer, omit the named target study from fitting. -/
def runScenario (feature path : String) : IO UInt32 := do
  let available := features ++ [.measuredPhase]
  let some f := available.find? (·.label == feature) |
    failure s!"Choose one of: {String.intercalate ", " (available.map (·.label))}"
  let some localRows ← read path | return 2
  let [candidate] := (localRows.toList.filter (·.observed.isNone)) |
    failure "Supply one candidate with observed=NA and one or more previous observed meals"
  let uniqueTimes := (localRows.toList.map (·.elapsed)).eraseDups.length == localRows.size
  unless uniqueTimes && localRows.all (fun r => r.session == candidate.session &&
      (r.observed.isNone || r.elapsed+120 ≤ candidate.elapsed)) do
    return ← failure "Supply distinct earlier meals with completed outcomes on the candidate's recording"
  let some pair := (comparisons f localRows).find? (·.current.observed.isNone) |
    failure "No comparable completed meal with both context measurements"
  let details ← if f == .measuredPhase then do
    let training := comparisons f (localRows.filter (·.observed.isSome))
    if training.size < 12 then
      pure none
    else
      pure (some ("local-history",training))
  else do
    let some pooled ← load | return 2
    let trained := comparisons f pooled
    let studies := eligible trained
    unless studies.contains candidate.study do
      return ← failure s!"Study {candidate.study} has insufficient public calibration records for {f.label}"
    let external := studies.length ≥ 2
    let training := trained.filter fun r => studies.contains r.current.study &&
      (if external then r.current.study != candidate.study else r.current.study == candidate.study)
    pure (some ((if external then "whole-study" else "participant-fold"),training))
  let some (validation,training) := details |
    failure "Measured phase requires at least 12 comparable historical pairs with documented DLMO"
  let some (base,model) := fit training | failure "Insufficient calibration data"
  let baseline := pair.priorChange + predict base pair.baseline
  let enriched := pair.priorChange + predict model pair.enriched
  IO.println ("feature,validation,train_pairs,previous_meal_change_mg_dl,baseline_change_mg_dl," ++
    "context_change_mg_dl,context_mean_mg_dl")
  IO.println s!"{f.label},{validation},{training.size},{pair.priorChange},{baseline},{enriched},{candidate.pre+enriched}"
  return 0

#guard clockDistance 1420 15 == 35
#guard clockDistance 15 1420 == 35
#guard (dimLightMelatoninPhase 1200 1300).isNone
#guard (dimLightMelatoninPhase 1800 1440).isSome

end NutriForm.Validation.PriorDay
