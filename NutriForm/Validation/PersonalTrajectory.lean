module
public import NutriForm.Validation.InputTable
public import NutriForm.Paths
public import NutriForm.Validation.PersonalMass
public import NutriForm.Validation.PersonalIntake

/-! A morning forecast links caloric predictions to the scale model. Only
    completed daily records are consumed during the observation step. -/
public section
namespace NutriForm.Validation.PersonalTrajectory

structure Model where
  intake : PersonalIntake.Population
  weight : PersonalMass.Parameters

structure State where
  body : PersonalMass.State := {}
  memory : PersonalIntake.Memory := {}
  carb : Float := 0
  sodium : Float := 0

structure Morning where
  current : State
  energy : PersonalIntake.Forecast
  history : PersonalMass.FoodDay
  personal : PersonalMass.FoodDay

/-- At the period boundary only, change the reference for weight measurements.
    All daily forecasts share one personalized energy and fluid state. -/
def begin (model : Model) (b : PersonalMass.Baseline) (s : State)
    (c : PersonalIntake.Context) (scale : Float) : Option Morning := do
  let first := PersonalIntake.phaseDay c.day == 1
  let memory := PersonalIntake.beginDay s.memory c
  let body := if first then s.body.rebase scale else PersonalMass.observe model.weight s.body scale
  let current : State := ⟨body,memory,if first then 0 else s.carb,if first then 0 else s.sodium⟩
  let prediction := PersonalIntake.predict model.intake memory c
  let n := Float.ofNat memory.withinPeriod
  let history : PersonalMass.FoodDay := if n == 0 then b.food else
    ⟨memory.periodTotal/n,current.carb/n,current.sodium/n⟩
  guard (prediction.personalRating.isFinite && history.kcal > 0)
  let ratio := max 0 prediction.personalRating / history.kcal
  let plan := PersonalMass.FoodDay.mk (ratio*history.kcal)
    (ratio*history.carbohydrateG) (ratio*history.sodiumMg)
  return ⟨current,prediction,history,plan⟩

/-- Update from the actual food log, never from speculative forecasts.
    A day with missing food follows the existing mass-model imputation
    without updating personal intake coefficients. -/
def finish (model : Model) (b : PersonalMass.Baseline) (m : Morning)
    (c : PersonalIntake.Context) (food : Option PersonalMass.FoodDay) : Option State := do
  let state := m.current
  let body := PersonalMass.advance model.weight b state.body (food.getD m.history)
  let some meal := food | return {state with body}
  let memory ← PersonalIntake.reveal state.memory c m.energy meal.kcal
  return ⟨body,memory,state.carb+meal.carbohydrateG,state.sodium+meal.sodiumMg⟩

structure Prediction where
  index : Nat
  horizon : Nat
  previous : Float
  personal : Float
  persistence : Float
  deriving Inhabited

def issue (model : Model) (p : PersonalMass.Person) (frames : Array PersonalIntake.Frame) :
    Option (Array Prediction) := do
  guard (frames.size == p.days.size && frames.size == 28)
  let mut out := #[]
  let mut state : State := {}
  for h : i in [:frames.size] do
    let row := frames[i]
    let day ← p.days[i]?
    guard (row.person == p.id && row.study == p.study.label &&
      row.context.day == i+1 && row.context.ree == p.baseline.restingKcal)
    let m ← begin model p.baseline state row.context day.observedKg
    if day.day ≥ 4 then
      for n in [1,3,7] do
        if n + day.day ≤ 14 then
          let simulate := fun food => (PersonalMass.forecast model.weight p.baseline
            m.current.body (List.replicate n food)).scaleKg
          out := out.push ⟨i,n,simulate m.history,simulate m.personal,day.observedKg⟩
    guard (row.observed == day.food.map (·.kcal))
    state ← finish model p.baseline m row.context day.food
  return out

private def summary (train test : String) (runs : List (PersonalMass.Person × Array Prediction))
    (horizon : Nat) (onlyDay7 : Bool) : Option String := do
  guard (runs.length ≥ 2)
  let mut losses := #[]
  let mut total := 0
  for (p,rs) in runs do
    let selected := rs.filter fun x => x.horizon == horizon && (!onlyDay7 || x.index%14 == 6)
    guard (!selected.isEmpty)
    let err := fun f => PersonalIntake.mean (selected.map fun x =>
      (f x - p.days[x.index+x.horizon]!.observedKg).abs)
    losses := losses.push (err Prediction.persistence,err Prediction.previous,err Prediction.personal)
    total := total+selected.size
  let gains := losses.map fun (_,a,b) => a-b
  let gain := PersonalIntake.mean gains
  let se := PersonalIntake.se gains
  let avg := fun f => PersonalIntake.mean (losses.map f)
  let task := if onlyDay7 then "day7_to_14" else s!"rolling_{horizon}d"
  return s!"{train},{test},{runs.length},{total},{task},{avg Prod.fst},{avg (·.2.1)},{avg (·.2.2)},{gain},{se},{(gains.filter (· > 0)).size}"

def report (persons : List PersonalMass.Person) (daily : Array PersonalIntake.Day) :
    Option (List String) := do
  let all ← PersonalIntake.frames daily
  guard (persons.length == 36 && all.size == 1008)
  let mut result := ["train,test,people,forecasts,horizon,persistence_mae,period_mae,coupled_mae,gain,gain_se,people_better"]
  for (train,test) in [("UPF","LCLF"),("LCLF","UPF")] do
    let intake ← PersonalIntake.fit (all.filter (·.study == train)) test
    let weight ← PersonalMass.fit (persons.filter (·.study.label == train))
    let runs ← (persons.filter (·.study.label == test)).mapM fun p => do
      let frames := all.filter fun r => r.study == test && r.person == p.id
      return (p,← issue ⟨intake,weight⟩ p frames)
    for h in [1,3,7] do result := result ++ [← summary train test runs h false]
    result := result ++ [← summary train test runs 7 true]
  return result

def run : IO UInt32 := do
  let dir ← NutriForm.Paths.data "build/feeding/"
  let mass := dir ++ "personal_mass.tsv"
  let intake := dir ++ "personal-intake.tsv"
  unless (← System.FilePath.pathExists mass) && (← System.FilePath.pathExists intake) do
    IO.eprintln "Prepare the two daily study tables. See docs/PERSONAL.md."
    return 2
  let some people ← PersonalMass.loadPanel mass | return 2
  let some daily ← InputTable.read intake PersonalIntake.header PersonalIntake.parse
      "invalid study day, intake or appetite measurement" | return 2
  let some result := report people daily | do IO.eprintln s!"{mass} and {intake}: expected matching intake, participant and day keys for 36 people with 28 days each"; return 1
  for line in result do IO.println line
  return 0

end NutriForm.Validation.PersonalTrajectory
