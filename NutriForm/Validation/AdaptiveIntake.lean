module
public import NutriForm.Validation.InputTable
public import NutriForm.Paths
public import NutriForm.Validation.PersonalIntake

/-! Whole-trial transfer of an empirical Bayes model for next-day ward intake. -/
public section
namespace NutriForm.Validation.AdaptiveIntake
open PersonalIntake (Day Frame Event Population phase phaseDay dot foodFeatures mean se)

structure Variance where
  person : Float
  period : Float
  day : Float
  deriving Inhabited

structure Period where
  count : Nat := 0
  total : Float := 0
  deriving Inhabited

structure History where
  first : Period := {}
  second : Period := {}
  deriving Inhabited

private def firstPeriod (day : Nat) : Bool := day ≤ 14

def reveal (history : History) (day : Nat) (residual : Float) : History :=
  let add := fun (p : Period) => ⟨p.count + 1, p.total + residual⟩
  if firstPeriod day then {history with first := add history.first}
  else {history with second := add history.second}

private structure SourcePeriod where
  mean : Float
  inverseCount : Float
  squaredError : Float
  df : Nat

private def summarize (residuals : Array Float) : Option SourcePeriod := do
  guard (residuals.size ≥ 2)
  let mu := mean residuals
  return ⟨mu, 1 / Float.ofNat residuals.size,
    (residuals.map fun r => (r - mu) * (r - mu)).sum, residuals.size - 1⟩

private def covariance (a b : Array Float) : Float :=
  let am := mean a
  let bm := mean b
  (a.zipWith (fun x y => (x - am) * (y - bm)) b).sum / Float.ofNat (a.size - 1)

/-- Source residuals follow a person effect, a person-by-period effect and day noise.
Cross-period covariance identifies the shared person variance. -/
def fitVariance (source : Array Frame) (excluded : String) (pop : Population) : Option Variance := do
  let some first := source[0]? | none
  guard (first.study != excluded && source.all (·.study == first.study))
  let mut grouped : Std.HashMap Nat (Array Float × Array Float) := {}
  for f in source do
    if let some y := f.observed then
      let r := y - dot pop.food (foodFeatures f.context)
      guard r.isFinite
      let (a, b) := grouped.getD f.person (#[], #[])
      grouped := grouped.insert f.person
        (if firstPeriod f.context.day then (a.push r, b) else (a, b.push r))
  guard (grouped.size ≥ 2)
  let summaries ← grouped.toArray.mapM fun (_, a, b) => do
    return (← summarize a, ← summarize b)
  let a := summaries.map (·.1)
  let b := summaries.map (·.2)
  let all := a ++ b
  let day := (all.map (·.squaredError)).sum / Float.ofNat (all.map (·.df)).sum
  let am := a.map (·.mean)
  let bm := b.map (·.mean)
  let person := max 0 (covariance am bm)
  let period := max 0 ((covariance am am + covariance bm bm) / 2 -
    day * mean (all.map (·.inverseCount)) - person)
  guard (day > 0 && [day, person, period].all Float.isFinite)
  return ⟨person, period, day⟩

structure Prediction where
  center : Float
  sd : Float
  deriving Inhabited, BEq

/-- The two period summaries suffice for the Gaussian random-intercept update.
The predictive variance includes a new day residual as well as both latent offsets. -/
def predict (v : Variance) (history : History) (day : Nat) (frozen : Float) : Prediction :=
  let denominator := fun (p : Period) => v.day + Float.ofNat p.count * v.period
  let a := history.first
  let b := history.second
  let availablePrecision := Float.ofNat a.count / denominator a + Float.ofNat b.count / denominator b
  let personVar := v.person / (1 + v.person * availablePrecision)
  let personMean := personVar * (a.total / denominator a + b.total / denominator b)
  let current := if firstPeriod day then a else b
  let retained := v.day / denominator current
  let offset := retained * personMean + v.period * current.total / denominator current
  ⟨frozen + offset, (v.day + retained * v.period + retained * retained * personVar).sqrt⟩

private structure Scored where
  event : Event
  forecast : Prediction

private def score (v : Variance) (baseline : Array Event) : Option (Array Scored) := do
  let mut states : Std.HashMap Nat History := {}
  let mut result := #[]
  for event in baseline do
    let history := states.getD event.person {}
    let frozen := event.forecasts.frozenFood
    let prediction := predict v history event.context.day frozen
    guard (prediction.center.isFinite && prediction.sd.isFinite && prediction.sd > 0)
    result := result.push ⟨event, prediction⟩
    states := states.insert event.person (reveal history event.context.day (event.observed - frozen))
  return result

private def error (row : Scored) : Float := row.forecast.center - row.event.observed

private def halfWidth90 (row : Scored) : Float := 1.6448536269514722 * row.forecast.sd

private def covered90 (row : Scored) : Float :=
  if (error row).abs ≤ halfWidth90 row then 1 else 0

private def intervalScore90 (row : Scored) : Float :=
  let halfWidth := halfWidth90 row
  2 * halfWidth + 20 * max 0 ((error row).abs - halfWidth)

private def scopes : List (String × (Event → Bool)) := [
  ("entry", fun e => e.priorDays == 0),
  ("updated", fun e => e.priorDays > 0),
  ("first_period_updated", fun e => e.priorDays > 0 && phase e.context.day == 0),
  ("second_period", fun e => phase e.context.day == 1),
  ("switch_day", fun e => e.context.day == 15),
  ("second_period_updated", fun e => phase e.context.day == 1 && phaseDay e.context.day > 1)]

private def scoreHeader :=
  "train,test,window,people,days,hier_mae,frozen_food_mae,online_food_mae,running_period_mae," ++
  "gain_vs_frozen_food,se_vs_frozen_food,gain_vs_online_food,se_vs_online_food," ++
  "gain_vs_running_period,se_vs_running_period,coverage90,coverage90_se,width90,interval_score90"

private def compare (source excluded label : String) (rows : Array Scored) : Option String := do
  let ids := (rows.toList.map (·.event.person)).eraseDups
  guard (ids.length ≥ 2)
  let people := ids.toArray.map fun id => rows.filter (·.event.person == id)
  let byPerson := fun loss => people.map fun days => mean (days.map loss)
  let hier := byPerson (fun row => (error row).abs)
  let coverage := byPerson covered90
  let baselines := [PersonalIntake.Forecast.frozenFood, PersonalIntake.Forecast.personalFood,
    PersonalIntake.Forecast.runningPeriod].map fun pred =>
    byPerson (fun row => PersonalIntake.loss pred row.event)
  let gains := baselines.flatMap fun baseline =>
    let differences := baseline.zipWith (· - ·) hier
    [mean differences, se differences]
  let values := [mean hier] ++ baselines.map mean ++ gains ++ [mean coverage, se coverage,
    mean (byPerson (fun row => 2 * halfWidth90 row)), mean (byPerson intervalScore90)]
  return String.intercalate "," ([source, excluded, label, toString people.size, toString rows.size] ++
    values.map toString)

private def parameterHeader :=
  "train,test,source_people,source_days,person_sd,period_sd,day_sd," ++
  "intercept,ree,day_in_period,second_period,has_yesterday,lag_intake,lag_protein," ++
  "lag_carbohydrate,lag_fiber,lag_density,drop_one_person_sd_min,drop_one_person_sd_max," ++
  "drop_one_period_sd_min,drop_one_period_sd_max,drop_one_day_sd_min,drop_one_day_sd_max"

private def parameterRow (train test : String) (source : Array Frame) (p : Population)
    (v : Variance) : Option String := do
  let measured := source.filter (·.observed.isSome)
  let people := (measured.toList.map (·.person)).eraseDups
  let refits ← people.mapM fun person => do
    let remaining := source.filter (·.person != person)
    let fit ← PersonalIntake.fit remaining test
    fitVariance remaining test fit
  let ranges ← [Variance.person, Variance.period, Variance.day].mapM fun get => do
    let amounts := refits.map fun r => (get r).sqrt
    return [← amounts.min?, ← amounts.max?]
  let values := [v.person.sqrt, v.period.sqrt, v.day.sqrt] ++ p.food.toList ++ ranges.flatten
  return String.intercalate "," ([train, test, toString people.length, toString measured.size] ++
    values.map toString)

structure Reports where
  scores : Array String
  parameters : Array String

def report (data : Array Day) : Option Reports := do
  let frames ← PersonalIntake.frames data
  let mut rows : Reports := ⟨#[scoreHeader], #[parameterHeader]⟩
  for (train, test) in [("UPF", "LCLF"), ("LCLF", "UPF")] do
    let source := frames.filter (·.study == train)
    let pop ← PersonalIntake.fit source test
    let v ← fitVariance source test pop
    let events ← PersonalIntake.scoreStream (frames.filter (·.study == test)) test pop
    let scored ← score v events
    let metrics ← scopes.toArray.mapM fun (label, eligible) =>
      compare train test label (scored.filter fun row => eligible row.event)
    rows := ⟨rows.scores ++ metrics, rows.parameters.push (← parameterRow train test source pop v)⟩
  return rows

private def runReport (select : Reports → Array String) : IO UInt32 := do
  let path ← NutriForm.Paths.data "build/feeding/personal-intake.tsv"
  unless ← System.FilePath.pathExists path do
    IO.eprintln "Run python3 -B scripts/prepare_personal_intake.py"
    return 2
  let some data ← InputTable.read path PersonalIntake.header PersonalIntake.parse
      "invalid study day, intake or appetite measurement" | return 2
  for (study, people, measured) in [("UPF", 20, 560), ("LCLF", 16, 447)] do
    let trial := data.filter (·.study == study)
    unless trial.size == people * 28 && (trial.filter (·.day == 28)).size == people &&
      (trial.filter (·.food.isSome)).size == measured do
      IO.eprintln s!"Unexpected participant-day coverage in {study}"
      return 2
  let some lines := report data | do
    IO.eprintln "Hierarchical intake fit failed. Check both feeding studies and coverage of the forecast windows."
    return 1
  for line in select lines do IO.println line
  return 0

def run : IO UInt32 := runReport Reports.scores

def runParameters : IO UInt32 := runReport Reports.parameters

private def close (a b : Float) : Bool := (a - b).abs < 0.000001

-- Exact one-record Gaussian updates, including the first forecast after a switch.
private def posteriorCheck : Bool :=
  let v : Variance := ⟨4, 9, 16⟩
  let start := predict v {} 1 2000
  let history := reveal {} 1 29
  let next := predict v history 2 2000
  let switched := predict v history 15 2000
  let noOffsets := predict ⟨0, 0, 16⟩ history 2 2000
  close start.center 2000 && close (start.sd * start.sd) 29 &&
    close next.center 2013 && close (next.sd * next.sd) (29 - 169/29) &&
    close switched.center 2004 && close (switched.sd * switched.sd) (29 - 16/29) &&
    close noOffsets.center 2000 && close noOffsets.sd 4

#guard posteriorCheck

end NutriForm.Validation.AdaptiveIntake
