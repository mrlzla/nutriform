module
public import NutriForm.Validation.VerifiedLinear
public import NutriForm.Statistics
public import NutriForm.Validation.ProcessingCohort

/-! Transport between two public inpatient crossovers. All repeated observations
    for a person are held together in fitting, jackknifing and evaluation. -/
@[expose] public section
namespace NutriForm.Validation.FeedingPanel
open VascularRisk (Vec)

structure Period where
  upf : Bool
  person : Nat
  phase : Nat
  early : Float
  sodium : Float
  protein : Float
  carb : Float
  age : Float
  weight : Float
  fat : Float
  ree : Float
  male : Float
  activity : Option Float
  rq : Option Float
  hunger : Option Float
  fullness : Option Float
  to11 : Float
  last3 : Float
  week2 : Float
  to13 : Float
  w7 : Float
  w14 : Float
  fatChange : Option Float
  matsuda : Float
  baseHoma : Option Float
  baseCRP : Option Float
  homa : Option Float
  crp : Option Float
  deriving Inhabited

inductive Outcome where
  | intake | weight | fat | sensitivity | late | resistance | inflammation
  deriving BEq, Repr

def Outcome.label : Outcome → String
  | .intake => "week2_kcal_day"
  | .weight => "weight_d14_minus_d7_kg"
  | .fat => "period_fat_kg"
  | .sensitivity => "Matsuda"
  | .late => "days12_14_kcal_day"
  | .resistance => "fasting_HOMA"
  | .inflammation => "hsCRP_mg_L"

def actual (o : Outcome) (r : Period) : Float :=
  match o with
  | .intake => r.week2
  | .weight => r.w14 - r.w7
  | .fat => r.fatChange.getD 0
  | .sensitivity => r.matsuda
  | .late => r.last3
  | .resistance => r.homa.getD 0
  | .inflammation => r.crp.getD 0

inductive Model where
  | naive | history | person | diet | measured | ratings | staged | fasting | crossMarker
  deriving BEq, Repr

def Model.label : Model → String
  | .naive => "simple"
  | .history => "history"
  | .person => "person"
  | .diet => "composition"
  | .measured => "activity_RQ"
  | .ratings => "appetite"
  | .staged => "intake_to_weight"
  | .fasting => "entry_assay"
  | .crossMarker => "both_assays"

structure Comparison where
  y : Outcome
  ref : Model
  added : Model
  ridge : Float := 10
  phaseOne : Bool := false

def comparisons : List Comparison :=
  let targets := [Outcome.intake,.weight,.fat,.sensitivity]
  [Outcome.resistance,.inflammation].flatMap (fun y => [
    ⟨y,.naive,.fasting,10,false⟩, ⟨y,.person,.fasting,10,false⟩,
    ⟨y,.fasting,.crossMarker,10,false⟩]) ++
  targets.flatMap (fun y => [
    ⟨y,.person,.fasting,10,false⟩,
    ⟨y,.naive,.history,10,false⟩, ⟨y,.history,.person,10,false⟩,
    ⟨y,.person,.diet,10,false⟩, ⟨y,.diet,.measured,10,false⟩,
    ⟨y,.history,.person,1,false⟩, ⟨y,.history,.person,100,false⟩,
    ⟨y,.history,.person,10,true⟩]) ++
    [⟨.late,.naive,.ratings,10,false⟩,⟨.late,.diet,.ratings,10,false⟩,
     ⟨.weight,.diet,.staged,10,false⟩]

def eligible (c : Comparison) (p : Period) : Bool :=
  (c.y != .inflammation || (p.baseCRP.isSome && p.crp.isSome)) &&
  (c.y != .resistance || p.homa.isSome) &&
  (c.added != .fasting || c.y == .inflammation || p.baseHoma.isSome) &&
  (c.added != .crossMarker || (p.baseCRP.isSome && p.baseHoma.isSome)) &&
  (!c.phaseOne || p.phase == 1) && (c.y != .fat || p.fatChange.isSome) &&
    (c.added != .measured || (p.activity.isSome && p.rq.isSome)) &&
    (c.added != .ratings || (p.hunger.isSome && p.fullness.isSome))

/-- Fixed unit changes. No cutoffs, standardization or penalties estimated on the target trial. -/
def features (y : Outcome) (m : Model) (r : Period) : Vec := Id.run do
  let early := if y == .late then r.to11 else r.early
  let hist := #[1.0,Float.ofNat r.phase-1.5,(early-2500)/500,r.w7]
  if m == .history then return hist
  let personal := hist ++ #[(r.age-30)/10,r.male-0.5,(r.weight-80)/15,(r.fat-25)/10,(r.ree-1500)/250]
  if m == .person then return personal
  if m == .fasting || m == .crossMarker then
    let insulin := (r.baseHoma.getD 1).log
    let inflammation := (1 + r.baseCRP.getD 0).log
    if m == .crossMarker then return personal ++ #[insulin,inflammation]
    return personal.push (if y == .inflammation then inflammation else insulin)
  let food := personal ++ #[(r.sodium-4500)/1000,(r.protein/r.early-0.15)/0.05,
    (r.carb/r.early-0.45)/0.2]
  if m == .measured then return food ++ #[((r.activity.getD 1.5)-1.5)/0.05,((r.rq.getD 0.85)-0.85)/0.1]
  if m == .ratings then return food ++ #[((r.hunger.getD 40)-40)/20,((r.fullness.getD 60)-60)/20]
  return food

abbrev Panel := Array Period
abbrev Predictor := Period → Float

def people (data : Panel) := (data.toList.map Period.person).eraseDups

def group (a : Panel) (id : Nat) := a.filter (·.person == id)

abbrev mean := NutriForm.Statistics.mean

def fitLinear (train : Panel) (x : Period → Vec) (y : Predictor) (ridge : Float) :
    Option (Vec → Float) := do
  let rows := train.map fun r =>
    VascularRisk.Row.mk (x r) (y r) (1 / Float.ofNat (group train r.person).size)
  let b ← VerifiedLinear.fit rows ridge
  return fun v => (b.zipWith (· * ·) v).sum

/-- Train the weight model using observed days 8–13 intake in the source.
    On a held-out person that quantity must come from the day-7 forecaster.
    The final morning weight precedes day 14 food. -/
def fit (train : Panel) (c : Comparison) (m : Model) : Option Predictor := do
  guard (!train.isEmpty && train.all (eligible c) && c.ridge > 0)
  let target := actual c.y
  if m == .naive then
    let avg := mean (((people train).map fun i => mean ((group train i).map target)).toArray)
    return match c.y with
      | .intake => Period.early
      | .late => Period.to11
      | .sensitivity => fun _ => avg
      | .resistance => fun r => r.baseHoma.getD 0
      | .inflammation => fun r => r.baseCRP.getD 0
      | _ => fun _ => 0
  let x := features c.y m
  if m == .staged then
    guard (c.y == .weight)
    let calories ← fitLinear train x Period.to13 c.ridge
    let add := fun (r : Period) (k : Float) => (x r).push ((k-r.early)/500)
    let weight ← fitLinear train (fun r => add r r.to13) target c.ridge
    return fun r => weight (add r (calories (x r)))
  let linear ← fitLinear train x target c.ridge
  return fun r => linear (x r)

structure Refit where
  predict : Predictor
  radius : Float

/-- Leave one participant out of both stages. Take their worst period error.
    Both periods of the target participant use the same calibration distribution. -/
def refits (train : Panel) (c : Comparison) (m : Model) : Option (List Refit) :=
  (people train).mapM fun i => do
    let f ← fit (train.filter (·.person != i)) c m
    let errors := (group train i).map fun p => (actual c.y p - f p).abs
    guard (errors.all Float.isFinite)
    return ⟨f,errors.foldl max 0⟩

/-- Two-sided 80% target. At least nine independent source clusters are
    required for finite 10th/90th percentile jackknife+ endpoints. -/
def bounds (fits : List Refit) (p : Period) : Option (Float × Float) := do
  let n := fits.length
  let rank := (n+1)/10
  guard (rank ≥ 1)
  let lo := (fits.map fun f => f.predict p - f.radius).mergeSort (· ≤ ·)
  let hi := (fits.map fun f => f.predict p + f.radius).mergeSort (· ≤ ·)
  return (← lo[rank-1]?, ← hi[n-rank]?)

structure Measure where
  loss : Float
  bias : Float
  covered : Bool
  width : Float
  intervalLoss : Float

/-- Interval score at alpha 0.2. Penalize both width and missed tails. -/
def scorePerson (rows : Panel) (y : Outcome) (point : Predictor)
    (folds : List Refit) : Option Measure := do
  guard (!rows.isEmpty)
  let mut loss := 0.0
  let mut bias := 0.0
  let mut covered := true
  let mut width := 0.0
  let mut penalty := 0.0
  for p in rows do
    let value := actual y p
    let error := point p - value
    let (a,b) ← bounds folds p
    guard (a ≤ b && [error,a,b].all Float.isFinite)
    let miss := max 0 (max (a-value) (value-b))
    loss := loss + error.abs
    bias := bias + error
    covered := covered && miss == 0
    width := width + (b-a)
    penalty := penalty + 10*miss
  let n := Float.ofNat rows.size
  return ⟨loss/n,bias/n,covered,width/n,(width+penalty)/n⟩

def measures (train test : Panel) (c : Comparison) (m : Model) : Option (List Measure) := do
  let source ← train[0]?
  guard (train.all (·.upf == source.upf) && test.all (·.upf != source.upf) &&
    test.all (eligible c) && !test.isEmpty)
  let point ← fit train c m
  let folds ← refits train c m
  (people test).mapM fun i => scorePerson (group test i) c.y point folds

def header := "train,test,n_train,n_test,periods_test,outcome,reference,model,ridge,first_only,base_mae,model_mae,gain,gain_se,people_better,bias,base_covered,covered,base_width,width,base_interval_score,interval_score"

def checkedReport (data : Panel) : Except String (List String) := do
  let mut out := [header]
  for source in [true,false] do
    for c in comparisons do
      let paired := data.filter (eligible c)
      let train := paired.filter (·.upf == source)
      let test := paired.filter (·.upf != source)
      let direction := if source then "UPF → LCLF" else "LCLF → UPF"
      let label := s!"{direction}, {c.y.label}"
      let fit (m : Model) : Except String (List Measure) := do
        let some scores := measures train test c m |
          throw s!"{label}, {m.label}: cannot fit or score the crossover model. Check complete measurements for both periods, eligible participants and training variation."
        return scores
      let ref ← fit c.ref
      let model ← fit c.added
      let gains := (ref.zipWith (fun a b => a.loss-b.loss) model).toArray
      let n := Float.ofNat gains.size
      unless n ≥ 2 do
        throw s!"{label}: at least two eligible held-out participants are needed for paired errors."
      let gain := mean gains
      let se := ((gains.map fun x => (x-gain)*(x-gain)).sum/(n*(n-1))).sqrt
      let pair := if source then "UPF,LCLF" else "LCLF,UPF"
      let avg := fun (a : List Measure) (f : Measure → Float) => mean ((a.map f).toArray)
      let hit := fun (a : List Measure) => (a.filter Measure.covered).length
      let prefixText := s!"{pair},{(people train).length},{model.length},{test.size},{c.y.label},{c.ref.label},{c.added.label},{c.ridge},{c.phaseOne}"
      let points := s!"{avg ref (·.loss)},{avg model (·.loss)},{gain},{se},{(gains.filter (· > 0)).size},{avg model (·.bias)}"
      let bands := s!"{hit ref},{hit model},{avg ref (·.width)},{avg model (·.width)},{avg ref (·.intervalLoss)},{avg model (·.intervalLoss)}"
      out := out ++ [prefixText ++ "," ++ points ++ "," ++ bands]
  return out

def report (data : Panel) : Option (List String) := (checkedReport data).toOption

end NutriForm.Validation.FeedingPanel
