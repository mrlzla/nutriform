module
public import NutriForm.Validation.InputTable
public import NutriForm.Validation.VerifiedLinear
public import NutriForm.Statistics
public import NutriForm.Paths
public import NutriForm.Validation.MealHistory
public import NutriForm.Validation.RegressionCheck

/-! Daily intake forecasts in two ward crossover trials. A forecast receives
entry data and strictly earlier observations. Its outcome is revealed afterward. -/
@[expose] public section
namespace NutriForm.Validation.PersonalIntake
open VascularRisk (Vec)
open Regression (Certificate Mat represents view)

structure Food where
  kcal : Float
  protein : Float
  carb : Float
  fiber : Float
  density : Float
  deriving Inhabited, BEq

structure Rating where
  hunger : Float
  fullness : Float
  deriving Inhabited, BEq

structure Day where
  study : String
  person : Nat
  day : Nat
  ree : Float
  food : Option Food
  rating : Option Rating
  deriving Inhabited

def studies := ["UPF", "LCLF"]

def header := "study\tperson\tday\tree\tkcal\tprotein_share\tcarb_share\tfiber_per_1000\tdensity\thunger\tfullness"

def parse (line : String) : Option Day := do
  let [study,personText,dayText,reeText,k,p,c,f,d,h,s] := line.splitOn "\t" | none
  let person ← personText.toNat?
  let day ← dayText.toNat?
  let ree ← MealHistory.scalar reeText
  guard (studies.contains study && person > 0 && 1 ≤ day && day ≤ 28 && ree > 0)
  let food ← if [k,p,c,f,d].all (· == "NA") then pure none else do
    let [k,p,c,f,d] ← [k,p,c,f,d].mapM MealHistory.scalar | none
    guard (k > 0 && 0 ≤ p && p ≤ 1 && 0 ≤ c && c ≤ 1 && 0 ≤ f && d > 0)
    pure (some (Food.mk k p c f d))
  let rating ← if h == "NA" && s == "NA" then pure none else do
    let h ← MealHistory.scalar h
    let s ← MealHistory.scalar s
    guard (0 ≤ h && h ≤ 100 && 0 ≤ s && s ≤ 100)
    pure (some (Rating.mk h s))
  return ⟨study,person,day,ree,food,rating⟩

def phase (day : Nat) := (day-1)/14

def phaseDay (day : Nat) := (day-1)%14+1

/-- Sufficient history available before the day begins. -/
structure Context where
  day : Nat
  ree : Float
  yesterday : Option Food
  earlierRating : Option Rating
  deriving Inhabited, BEq

structure Frame where
  study : String
  person : Nat
  context : Context
  observed : Option Float
  deriving Inhabited

structure Recorded where
  day : Nat
  ree : Float
  food : Option Food
  latestRating : Option (Nat × Rating)

def context (prior : Recorded) (day : Nat) : Context :=
  let same := prior.day > 0 && phase prior.day == phase day
  let last := prior.latestRating.filter fun (date,_) =>
    date < day && day-date ≤ 3 && phase date == phase day
  ⟨day,prior.ree,prior.food.filter (fun _ => same && prior.day+1 == day),last.map Prod.snd⟩

def frames (data : Array Day) : Option (Array Frame) := do
  let mut seen : Std.HashMap (String × Nat) Recorded := {}
  let mut result := #[]
  for row in data do
    let id := (row.study,row.person)
    let prior := seen.getD id ⟨0,row.ree,none,none⟩
    guard (prior.day+1 == row.day && prior.ree == row.ree)
    let x := context prior row.day
    result := result.push ⟨row.study,row.person,x,row.food.map Food.kcal⟩
    -- Reveal this day's intake and rating only after the context is built.
    let latest := (row.rating.map (row.day,·)).orElse fun _ => prior.latestRating
    seen := seen.insert id ⟨row.day,row.ree,row.food,latest⟩
  return result

def core (c : Context) : Vec :=
  #[1,(c.ree-1500)/250,(Float.ofNat (phaseDay c.day)-7.5)/7,Float.ofNat (phase c.day)]

def lagFood (c : Context) : Vec := match c.yesterday with
  | none => #[0,0,0,0,0]
  | some f => #[(f.kcal-1.5*c.ree)/750,(f.protein-0.16)/0.06,(f.carb-0.45)/0.30,
                (f.fiber-15)/10,(f.density-1.4)/0.6]

def lagRating (c : Context) : Vec := match c.earlierRating with
  | none => #[0,0]
  | some r => #[(r.hunger-40)/20,(r.fullness-60)/20]

def has (o : Option α) : Float := if o.isSome then 1 else 0

def foodFeatures (c : Context) : Vec := core c ++ #[has c.yesterday] ++ lagFood c

def ratingFeatures (c : Context) : Vec := foodFeatures c ++ #[has c.earlierRating] ++ lagRating c

def dot (a b : Vec) : Float := (a.zipWith (· * ·) b).sum

structure Population where
  entry : Vec
  food : Vec
  rating : Vec

def fit (source : Array Frame) (excluded : String) : Option Population := do
  guard (!source.isEmpty && source.all fun f => f.study != excluded && studies.contains f.study)
  let samples := source.filterMap fun f => f.observed.map fun y => (f,y)
  let mut counts : Std.HashMap Nat Nat := {}
  for (f,_) in samples do
    counts := counts.insert f.person (counts.getD f.person 0 + 1)
  let fitModel := fun x => VerifiedLinear.fit (samples.map fun (f,y) =>
    ⟨x f.context,y,1 / Float.ofNat (counts.getD f.person 0)⟩) 30
  return ⟨← fitModel core, ← fitModel foodFeatures, ← fitModel ratingFeatures⟩

/-- Online ridge adjustment around the frozen population coefficients. The
first coefficient shifts the stable personal intake level, while the other
coefficients adjust responses to lagged foods and (when used) ratings. -/
structure Adjustment where
  gram : Vec
  rhs : Vec
  coef : Vec

def init (features : Nat) : Adjustment := Id.run do
  let mut gram := Array.replicate (features*features) 0.0
  for i in [:features] do
    gram := gram.set! (i*features+i) (if i == 0 then 5 else 20)
  let zero := Array.replicate features 0.0
  return ⟨gram,zero,zero⟩

def learn (state : Adjustment) (x : Vec) (residual : Float) : Option Adjustment := do
  let n := x.size
  guard (state.gram.size == n*n && state.rhs.size == n && residual.isFinite)
  let mut gram := state.gram
  let mut rhs := state.rhs
  for i in [:n] do
    rhs := rhs.modify i (· + x[i]!*residual)
    for j in [:i+1] do
      gram := gram.modify (i*n+j) (· + x[i]!*x[j]!)
  let coef ← VascularRisk.solve gram rhs
  return ⟨gram,rhs,coef⟩

def foodAdjust (c : Context) : Vec := #[1] ++ lagFood c

def ratingAdjust (c : Context) : Vec := foodAdjust c ++ lagRating c

structure Memory where
  n : Nat := 0
  total : Float := 0
  withinPeriod : Nat := 0
  periodTotal : Float := 0
  foodResidual : Float := 0
  food : Adjustment := init 6
  rating : Adjustment := init 8
  ratedTargets : Nat := 0

def beginDay (m : Memory) (c : Context) : Memory :=
  if phaseDay c.day == 1 then {m with withinPeriod := 0, periodTotal := 0} else m

structure Forecast where
  entry : Float
  frozenFood : Float
  frozenRating : Float
  running : Float
  runningPeriod : Float
  offset : Float
  personalFood : Float
  personalRating : Float
  deriving Inhabited, BEq

def predict (pop : Population) (m : Memory) (c : Context) : Forecast :=
  let entry := dot pop.entry (core c)
  let food := dot pop.food (foodFeatures c)
  let rating := dot pop.rating (ratingFeatures c)
  let running := if m.n == 0 then entry else m.total/Float.ofNat m.n
  let runningPeriod := if m.withinPeriod == 0 then running else m.periodTotal/Float.ofNat m.withinPeriod
  ⟨entry,food,rating,running,runningPeriod,food + m.foodResidual/Float.ofNat (m.n+5),
    food + dot m.food.coef (foodAdjust c),rating + dot m.rating.coef (ratingAdjust c)⟩

def reveal (m : Memory) (c : Context) (p : Forecast) (y : Float) : Option Memory := do
  let foodResidual := y-p.frozenFood
  let food ← learn m.food (foodAdjust c) foodResidual
  let rating ← learn m.rating (ratingAdjust c) (y-p.frozenRating)
  return ⟨m.n+1,m.total+y,m.withinPeriod+1,m.periodTotal+y,m.foodResidual+foodResidual,
    food,rating,m.ratedTargets + c.earlierRating.isSome.toNat⟩

structure Event where
  person : Nat
  context : Context
  priorDays : Nat
  priorRated : Nat
  forecasts : Forecast
  observed : Float
  deriving Inhabited

/-- Replay the production transitions, with an optional check of each revealed state. -/
def scoreStreamWithAudit (test : Array Frame) (excluded : String) (pop : Population)
    (initial : α) (audit : α → Memory → Option α) : Option (Array Event × α) := do
  guard (!test.isEmpty && test.all (·.study == excluded))
  let mut result := #[]
  let mut state : Std.HashMap Nat (Nat × Memory) := {}
  let mut checked := initial
  for f in test do
    let (prev, memory) := state.getD f.person (0,{})
    guard (prev+1 == f.context.day)
    let current := beginDay memory f.context
    let p := predict pop current f.context
    guard ([p.entry,p.frozenFood,p.frozenRating,p.running,p.runningPeriod,p.offset,
      p.personalFood,p.personalRating].all Float.isFinite)
    if let some y := f.observed then
      result := result.push ⟨f.person,f.context,current.n,current.ratedTargets,p,y⟩
      let updated ← reveal current f.context p y
      checked ← audit checked updated
      state := state.insert f.person (f.context.day, updated)
    else
      state := state.insert f.person (f.context.day,current)
  return (result, checked)

def scoreStream (test : Array Frame) (excluded : String) (pop : Population) : Option (Array Event) :=
  (scoreStreamWithAudit test excluded pop () fun _ _ => some ()).map Prod.fst

def lowerIndex (n i j : Nat) : Nat := max i j * n + min i j

/-- Each matrix entry decodes the lower-triangle value read by Cholesky. -/
def representsGram {n : Nat} (values : VascularRisk.Vec) (g : Mat n n) : Prop :=
  values.size = n*n ∧
  ∀ i j : Fin n, Regression.entry values (lowerIndex n i.val j.val) = some (g i j)

instance {n : Nat} (values : VascularRisk.Vec) (g : Mat n n) :
    Decidable (representsGram values g) := by
  unfold representsGram
  infer_instance

def certifyAdjustment (updated : Adjustment) : Option (Certificate updated.coef.size) := do
  let n := updated.coef.size
  let table := Vector.ofFn fun i : Fin n => Vector.ofFn fun j : Fin n =>
    (Regression.entry updated.gram (lowerIndex n i.val j.val)).getD 0
  let g : Mat n n := fun i => view (view table i)
  let right := view (Vector.ofFn fun i : Fin n => (Regression.entry updated.rhs i.val).getD 0)
  let candidate := view (Vector.ofFn fun i : Fin n => (Regression.entry updated.coef i.val).getD 0)
  guard (representsGram updated.gram g)
  guard (represents updated.rhs right)
  guard (represents updated.coef candidate)
  Regression.certifySystem g right candidate

structure CertifiedAdjustment where
  adjustment : Adjustment
  certificate : Certificate adjustment.coef.size

/-- Bind a certificate to the actual online update's Cholesky output and input system. -/
def certifiedLearn (state : Adjustment) (x : VascularRisk.Vec) (residual : Float) :
    Option CertifiedAdjustment := do
  let updated ← learn state x residual
  return ⟨updated, ← certifyAdjustment updated⟩

structure UpdateCertificates (updated : Memory) where
  food : Certificate updated.food.coef.size
  rating : Certificate updated.rating.coef.size

def certifyUpdates (updated : Memory) : Option (UpdateCertificates updated) := do
  return ⟨← certifyAdjustment updated.food, ← certifyAdjustment updated.rating⟩

structure Audit where
  updates : Nat := 0
  foodMaxUnits : Nat := 0
  ratingMaxUnits : Nat := 0
  deriving Repr

def maxUnits {n : Nat} (c : Certificate n) : Nat :=
  (List.finRange n).foldl (fun u i => max u (c.units i)) 0

def auditStream (test : Array Frame) (excluded : String) (pop : Population) :
    Option (Array Event × Audit) :=
  scoreStreamWithAudit test excluded pop {} fun stats updated => do
    let certs ← certifyUpdates updated
    return ⟨stats.updates + 1, max stats.foodMaxUnits (maxUnits certs.food),
      max stats.ratingMaxUnits (maxUnits certs.rating)⟩

/-- Audit all measured updates in each held-out trial, training on the opposite trial. -/
def audit (data : Array Day) : Option (Array (String × String × Audit)) := do
  let all ← frames data
  #[("UPF","LCLF"), ("LCLF","UPF")].mapM fun (source, excluded) => do
    let pop ← fit (all.filter (·.study == source)) excluded
    let (events, stats) ← auditStream (all.filter (·.study == excluded)) excluded pop
    guard (events.size > 0 && events.size == stats.updates)
    return (source, excluded, stats)

def loss (pred : Forecast → Float) (e : Event) : Float := (pred e.forecasts-e.observed).abs

abbrev mean := NutriForm.Statistics.mean

def group (events : Array Event) : List (Array Event) :=
  (events.toList.map Event.person).eraseDups.map fun i => events.filter (·.person == i)

def modelScores (people : List (Array Event)) (pred : Forecast → Float) : Vec :=
  (people.map fun days => mean (days.map (loss pred))).toArray

abbrev se := NutriForm.Statistics.seMean

def scopes : List (String × (Event → Bool)) := [
  ("entry", fun e => e.priorDays == 0),
  ("updated", fun e => e.priorDays > 0),
  ("first_period_updated", fun e => e.priorDays > 0 && phase e.context.day == 0),
  ("second_period", fun e => phase e.context.day == 1),
  ("switch_day", fun e => e.context.day == 15),
  ("earlier_rating", fun e => e.context.earlierRating.isSome),
  ("earlier_rating_with_prior_fit", fun e => e.context.earlierRating.isSome && e.priorRated > 0)]

def csvHeader := "train,test,window,people,days,frozen_entry_mae,frozen_food_mae,frozen_rating_mae,running_person_mae,running_period_mae,online_offset_mae,online_food_mae,online_rating_mae,gain_vs_frozen_rating,se_vs_frozen_rating,gain_vs_running_person,se_vs_running_person,gain_vs_online_food,se_vs_online_food,people_better_vs_running_person"

def compare (train test label : String) (events : Array Event) : Option String := do
  let people := group events
  guard (people.length ≥ 2)
  let scores := modelScores people
  let frozen := scores Forecast.frozenRating
  let running := scores Forecast.running
  let personal := scores Forecast.personalRating
  let withoutRatings := scores Forecast.personalFood
  let a := frozen.zipWith (· - ·) personal
  let b := running.zipWith (· - ·) personal
  let c := withoutRatings.zipWith (· - ·) personal
  let metrics := [mean (scores Forecast.entry),mean (scores Forecast.frozenFood),mean frozen,
    mean running,mean (scores Forecast.runningPeriod),mean (scores Forecast.offset),
    mean withoutRatings,mean personal,mean a,se a,mean b,se b,mean c,se c]
  return String.intercalate "," ([train,test,label,toString people.length,toString events.size] ++
    metrics.map toString ++ [toString (b.filter (· > 0)).size])

def report (data : Array Day) : Option (List String) := do
  let all ← frames data
  let mut result := [csvHeader]
  for (source,excluded) in [("UPF","LCLF"),("LCLF","UPF")] do
    let p ← fit (all.filter (·.study == source)) excluded
    let test ← scoreStream (all.filter (·.study == excluded)) excluded p
    for (name,eligible) in scopes do
      result := result ++ [← compare source excluded name (test.filter eligible)]
  return result

def readPanel : IO (Option (Array Day)) := do
  let path ← NutriForm.Paths.data "build/feeding/personal-intake.tsv"
  unless ← System.FilePath.pathExists path do
    IO.eprintln "Run python3 -B scripts/prepare_personal_intake.py"
    return none
  let some data ← InputTable.read path header parse "invalid study day, intake or appetite measurement" | return none
  for (study,people,measured) in [("UPF",20,560),("LCLF",16,447)] do
    let trial := data.filter (·.study == study)
    unless trial.size == people*28 && (trial.filter (·.day == 28)).size == people &&
      (trial.filter (·.food.isSome)).size == measured do
      IO.eprintln s!"Unexpected participant-day coverage in {study}"
      return none
  return some data

def run : IO UInt32 := do
  let some data ← readPanel | return 2
  let some lines := report data | do
    IO.eprintln "Personal intake replay failed. Check consecutive days, recorded meals and source model coefficients."
    return 1
  for line in lines do IO.println line
  return 0

def runAudit : IO UInt32 := do
  let some data ← readPanel | return 2
  let some panels := audit data | do
    IO.eprintln "Personal intake coefficient verification failed."
    return 1
  IO.println ("train,test,measured_days,food_systems,rating_systems,systems," ++
    "food_max_coefficient_error_bound,rating_max_coefficient_error_bound")
  for (train, test, stats) in panels do
    let count := stats.updates
    IO.println (s!"{train},{test},{count},{count},{count},{2*count}," ++
      s!"{stats.foodMaxUnits}e-18,{stats.ratingMaxUnits}e-18")
  return 0

private def fixture : Array Day := #[
  ⟨"LCLF",1,1,1500,some ⟨1500,0.2,0.4,10,1⟩,some ⟨40,60⟩⟩,
  ⟨"LCLF",1,2,1500,some ⟨2000,0.2,0.4,10,1⟩,none⟩,
  ⟨"LCLF",1,3,1500,none,some ⟨30,50⟩⟩,
  ⟨"LCLF",1,4,1500,some ⟨2400,0.2,0.4,10,1⟩,none⟩]

#guard ((frames fixture).map (fun fs => fs[1]!.context.yesterday.map Food.kcal)) == some (some 1500)
#guard ((frames fixture).map (fun fs => fs[3]!.context.earlierRating)) == some (some ⟨30,50⟩)
#guard ((frames fixture).map (fun fs => fs[3]!.context.yesterday)) == some none
#guard (frames #[fixture[1]!,fixture[0]!]).isNone
#guard (fit ((frames fixture).getD #[]) "LCLF").isNone
#guard (context ⟨14,1500,fixture[0]!.food,some (14,⟨40,60⟩)⟩ 15).earlierRating.isNone
#guard (context ⟨14,1500,fixture[0]!.food,some (14,⟨40,60⟩)⟩ 15).yesterday.isNone
#guard (context ⟨5,1500,none,some (1,⟨40,60⟩)⟩ 6).earlierRating.isNone

private def causalCheck : Option Bool := do
  let p : Population := ⟨#[2100,0,0,0],#[2100,0,0,0,0,0,0,0,0,0],
    #[2100,0,0,0,0,0,0,0,0,0,0,0,0]⟩
  let different := fixture.modify 1 fun row =>
    {row with food := some ⟨3500,0.1,0.6,30,2⟩, rating := some ⟨90,10⟩}
  let a ← frames fixture
  let b ← frames different
  let m : Memory := {n := 1, total := 1500, withinPeriod := 1, periodTotal := 1500}
  -- Changing day 2's records affects later contexts only.
  let first := predict p {} a[0]!.context
  let tomorrow := predict p m a[1]!.context
  return first.entry == 2100 && first.personalRating == 2100 && tomorrow.running == 1500 &&
    a[0]!.context == b[0]!.context && tomorrow == predict p m b[1]!.context &&
    a[1]!.observed != b[1]!.observed && a[2]!.context != b[2]!.context

#guard causalCheck == some true

end NutriForm.Validation.PersonalIntake
