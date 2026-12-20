module
public import NutriForm.Validation.InputTable
public import NutriForm.Validation.RidgeCheck
public import NutriForm.Statistics
public import NutriForm.Paths
public import NutriForm.Validation.ProcessingCohort
public import NutriForm.Numbers

/-! Test personal updates under strict time ordering. Hold out one study
    for evaluation. Tune shrinkage with nested study exclusions in the rest. -/
@[expose] public section
namespace NutriForm.Validation.MealHistory
open VascularRisk (Vec)

structure Meal where
  study : String
  person : Nat
  session : Nat
  minute : Nat
  pre : Float
  trend : Float
  carbs : Float
  delta : Float
  deriving Inhabited

def registry : Option (List String) := do
  let text := include_str "../../data/curated/studies/sensor-studies.tsv"
  let h :: rows := text.trimAscii.toString.splitOn "\n" | none
  guard (h == "study\treader" && !rows.isEmpty)
  let pairs ← rows.mapM fun row => do
    let [study,reader] := row.splitOn "\t" | none
    guard (!study.isEmpty && !reader.isEmpty && !study.contains ',' && study != "deployment")
    return (study,reader)
  let names := pairs.map Prod.fst
  guard (names.eraseDups.length == rows.length &&
    (pairs.map Prod.snd).eraseDups.length == rows.length)
  return names

#guard registry.isSome

def studies := registry.getD []

def scalar (s : String) : Option Float := do
  let r ← CLI.parseRat s
  let v := Float.ofInt r.num / Float.ofNat r.den
  guard v.isFinite
  return v

def parse (s : String) : Option Meal := do
  let [study,id,j,m,a,b,c,d] := s.splitOn "\t" | none
  let [person,session,minute] ← [id,j,m].mapM String.toNat? | none
  let [pre,trend,carbs,delta] ← [a,b,c,d].mapM scalar | none
  guard (studies.contains study && person > 0 && session > 0 && pre > 0 && carbs > 0)
  return ⟨study,person,session,minute,pre,trend,carbs,delta⟩

abbrev Panel := Array Meal
abbrev Key := String × Nat

def key (r : Meal) : Key := (r.study,r.person)

def features (r : Meal) : Vec :=
  #[1,(r.pre-120)/40,r.trend/25,Float.log (1+r.carbs/30)]

def trainingRows (src : Panel) (excluded : String) : Option (Array VascularRisk.Row) := do
  guard (!src.isEmpty && src.all (·.study != excluded))
  let mut sizes : Std.HashMap Key Nat := {}
  let mut counts : Std.HashMap String Nat := {}
  for r in src do
    let k := key r
    if !sizes.contains k then counts := counts.insert r.study (1+counts.getD r.study 0)
    sizes := sizes.insert k (1+sizes.getD k 0)
  let rows := src.map fun r =>
    let w := 1 / Float.ofNat (sizes[key r]! * counts[r.study]!)
    VascularRisk.Row.mk (features r) r.delta w
  return rows

def fit (src : Panel) (excluded : String) : Option Vec := do
  ProcessingCohort.linear (← trainingRows src excluded) 10

structure Verified where
  coefficients : Vec
  certificate : Regression.Certificate coefficients.size

def normalizedWeights (rows : Array VascularRisk.Row) : Vec :=
  let scale := ProcessingCohort.weightScale rows
  rows.map (fun r => scale*r.w)

/-- Check the population coefficients at the outer study or deployment fit.
    Inner tuning replays still use the numerical fit above. -/
def certifiedFit (src : Panel) (excluded : String) : Option Verified := do
  let rows ← trainingRows src excluded
  let b ← ProcessingCohort.linear rows 10
  let c ← Regression.verifyRidge (rows.map (·.x)) (rows.map (·.y)) (normalizedWeights rows) 10 b
  return ⟨b,c⟩

structure Memory where
  n : Nat := 0
  response : Float := 0
  residual : Float := 0
  deriving Inhabited

def update (s : Memory) (expected observed : Float) : Memory :=
  ⟨s.n+1,s.response+observed,s.residual+(observed-expected)⟩

/-- None is the frozen model. Zero prior count gives an unshrunk residual mean. -/
def forecast (s : Memory) (expected : Float) (prior : Option Nat) : Float :=
  if s.n == 0 then expected else
  match prior with
  | none => expected
  | some k => expected + s.residual/Float.ofNat (s.n+k)

structure Event where
  id : Key
  memory : Memory
  expected : Float
  observed : Float

def sequence (data : Panel) (b : Vec) : Option (Array Event) := do
  guard (!data.isEmpty && b.size == 4)
  let mut states : Std.HashMap (Key × Nat) (Nat × Memory) := {}
  let mut events := #[]
  for r in data do
    let k := (key r,r.session)
    let (endTime,mem) := states.getD k (0,{})
    guard (r.minute ≥ endTime)
    let expected := (b.zipWith (· * ·) (features r)).sum
    guard expected.isFinite
    events := events.push ⟨key r,mem,expected,r.delta⟩
    states := states.insert k (r.minute+120,update mem expected r.delta)
  return events

abbrev mean := NutriForm.Statistics.mean

/-- Cluster by person even when an independent recording starts a fresh history. -/
def aggregate (data : Array Event) (loss : Event → Float) : Vec := Id.run do
  let mut sums : Std.HashMap Key (Float × Nat) := {}
  for p in data do
    let (s,n) := sums.getD p.id (0,0)
    sums := sums.insert p.id (s+loss p,n+1)
  return sums.toArray.map fun (_,s,n) => s/Float.ofNat n

def error (k : Option Nat) (e : Event) :=
  (forecast e.memory e.expected k - e.observed).abs

def tune (train : Panel) (excluded : String) : Option (Option Nat) := do
  guard (train.all (·.study != excluded))
  let mut residuals := []
  for inner in studies.filter (· != excluded) do
    let b ← fit (train.filter (·.study != inner)) inner
    let preds ← sequence (train.filter (·.study == inner)) b
    let eligible := preds.filter (·.memory.n > 0)
    guard (!eligible.isEmpty)
    residuals := eligible :: residuals
  let mut best := none
  let mut bestLoss := 1.0e12
  for k in [none,some 50,some 15,some 7,some 3,some 1,some 0] do
    let value := mean ((residuals.map fun xs => mean (aggregate xs (error k))).toArray)
    if value < bestLoss then
      best := k
      bestLoss := value
  return best

def report (data : Panel) : Option (List String) := do
  let mut lines := ["test,prior_meals,history,people,meals,frozen_mae,personal_mae,history_mean_mae,gain,gain_se,people_better"]
  for mode in ["all","1_to_200g"] do
    let rows := if mode == "all" then data else data.filter (fun r => 1 ≤ r.carbs && r.carbs ≤ 200)
    for excluded in studies do
      let train := rows.filter (·.study != excluded)
      let k ← tune train excluded
      let b ← fit train excluded
      let test ← sequence (rows.filter (·.study == excluded)) b
      for (label,lo,hi) in [("first",0,0),("updated",1,1000000),("one_to_three",1,3),
                             ("four_to_nine",4,9),("ten_plus",10,1000000)] do
        let a := test.filter (fun r => lo ≤ r.memory.n && r.memory.n ≤ hi)
        let gains := aggregate a (fun e => error none e - error k e)
        if gains.size < 2 then continue
        let gain := mean gains
        let n := Float.ofNat gains.size
        let se := ((gains.map fun x => (x-gain)*(x-gain)).sum/(n*(n-1))).sqrt
        let ma := mean (aggregate a (error none))
        let mb := mean (aggregate a (error k))
        let past := if lo == 0 then "" else toString (mean (aggregate a fun e =>
          (e.memory.response/Float.ofNat e.memory.n-e.observed).abs))
        let name := (k.map toString).getD "frozen"
        lines := lines ++ [s!"{excluded},{name},{mode}_{label},{gains.size},{a.size},{ma},{mb},{past},{gain},{se},{(gains.filter (· > 0)).size}"]
  return lines

/-- Compare updates to a target-population offset, using the first three
    errors per recording from *other* people only. Retrospective sensitivity,
    distinct from the fully external frozen model. -/
def offsetReport (data : Panel) : Option (List String) := do
  let mut out := ["test,people,meals,frozen_mae,other_people_mae,individual_mae,personal_gain,paired_se"]
  for excluded in studies do
    let train := data.filter (·.study != excluded)
    let k ← tune train excluded
    let b ← fit train excluded
    let test ← sequence (data.filter (·.study == excluded)) b
    let first := test.filter (·.memory.n < 3)
    let later := test.filter (·.memory.n ≥ 3)
    let mut offsets : Std.HashMap Key Float := {}
    for p in later do
      if !offsets.contains p.id then
        let others := first.filter (·.id != p.id)
        guard (!others.isEmpty)
        let offset := mean (aggregate others (fun x => x.observed - x.expected))
        offsets := offsets.insert p.id offset
    let loss := fun (e : Event) => (e.expected + offsets[e.id]! - e.observed).abs
    let gains := aggregate later (fun e => loss e - error k e)
    guard (gains.size ≥ 2)
    let n := Float.ofNat gains.size
    let g := mean gains
    let se := ((gains.map fun x => (x-g)*(x-g)).sum/(n*(n-1))).sqrt
    let avg := fun f => mean (aggregate later f)
    out := out ++ [s!"{excluded},{gains.size},{later.size},{avg (error none)},{avg loss},{avg (error k)},{g},{se}"]
  return out

def run (offsets := false) : IO UInt32 := do
  let file ← NutriForm.Paths.data "build/sensor-panel/history.tsv"
  unless ← System.FilePath.pathExists file do
    IO.eprintln "Run python3 -B scripts/prepare_meal_history.py"
    return 2
  let some data ← InputTable.read file "study\tperson\tsession\tminute\tpre\ttrend\tcarbs\tchange"
      parse "invalid study, session, meal timing, carbohydrate or glucose value" | return 2
  let some lines := (if offsets then offsetReport data else report data) | do
    IO.eprintln "Meal-history fit failed. Check study coverage and chronological order within each recording."
    return 1
  for line in lines do IO.println line
  return 0

end NutriForm.Validation.MealHistory
