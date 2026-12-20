module
public import NutriForm.Validation.PersonalTransfer
meta import NutriForm.Validation.PersonalGlucose

/-! Source-calibrated grouped shrinkage for the existing personal glucose model.
    The intercept, core slopes and context slopes each share a prior precision. -/
@[expose] public section
namespace NutriForm.Validation.AdaptiveGlucose
open PersonalGlucose
open PersonalTransfer (Panel Target)
open VascularRisk (Vec)

structure Prior where
  shift : Float
  slopes : Float
  context : Float
  deriving Inhabited, BEq

def Prior.rule (prior : Prior) : Rule :=
  ⟨prior.shift, prior.slopes, true, false⟩

def Prior.start (prior : Prior) : Option State := do
  let base ← initial prior.rule
  let variance := 1 / prior.context
  guard (prior.context.isFinite && prior.context > 0 && variance.isFinite)
  let mut covariance := base.covariance
  for i in [4:prior.rule.size] do
    covariance := covariance.set! (i * prior.rule.size + i) variance
  return {base with covariance}

structure Fit where
  population : Vec
  prior : Prior
  sourceLoss : Float
  deriving Inhabited

structure Profile where
  population : Vec
  prior : Prior
  state : State
  deriving Inhabited

def Profile.start (f : Fit) : Option Profile := do
  guard (f.population.size == 4 && f.population.all Float.isFinite)
  return ⟨f.population, f.prior, ← f.prior.start⟩

def Profile.next (p : Profile) (x : Input) : Option Pending :=
  forecast p.population p.prior.rule p.state x

def Profile.learn (p : Profile) (x : Input) (y : Float) : Option Profile := do
  let pending ← p.next x
  return {p with state := ← observe pending y}

/-- Predictive coefficient variance in units of observation noise variance. -/
def leverage (p : Pending) : Float := Id.run do
  let n := p.effects.size
  let mut variance := 0.0
  for i in [:n] do
    for j in [:n] do
      variance := variance + p.effects[i]! * p.before.covariance[i*n+j]! * p.effects[j]!
  return max 0 variance

structure Prediction where
  person : Nat
  history : Nat
  observed : Float
  estimate : Float
  leverage : Float
  pastError : Float
  deriving Inhabited

/-- Forecast before the outcome update and reset all state at a new recording.
    Earlier outcomes inform only later meals within the same recording. -/
def replay (target : Target) (data : Panel) (fit : Fit) : Option (Array Prediction) := do
  let base ← Profile.start fit
  let first ← data[0]?
  let mut states : Std.HashMap (Nat × Nat) (Profile × Float) := {}
  let mut predictions := Array.mkEmpty data.size
  for row in data do
    guard (row.study == first.study && row.y.validFor row.x)
    let id := (row.person, row.session)
    let (profile, pastError) := states.getD id (base, 0)
    let pending ← profile.next row.x
    let y := target.value row
    let v := leverage pending
    guard v.isFinite
    predictions := predictions.push ⟨row.person, profile.state.count, y, pending.estimate, v, pastError⟩
    states := states.insert id
      ({profile with state := ← observe pending y}, pastError + (pending.estimate-y).abs)
  return predictions

def Prediction.error (p : Prediction) : Float := (p.estimate - p.observed).abs

def personMeans {α : Type} (rows : Array α) (person : α → Nat) (value : α → Float) :
    Vec := Id.run do
  let mut sums : Std.HashMap Nat (Float × Nat) := {}
  for row in rows do
    let id := person row
    let (z,n) := sums.getD id (0,0)
    sums := sums.insert id (z + value row, n+1)
  return sums.toArray.map fun (_,s,n) => s / Float.ofNat n

def pairedSE (values : Vec) : Float :=
  let avg := MealHistory.mean values
  let n := Float.ofNat values.size
  ((values.map fun x => (x-avg)*(x-avg)).sum / (n*(n-1))).sqrt

/-- Stronger shrinkage wins an exact tie. The grid crosses all three blocks. -/
def candidates : List Prior :=
  [15,3,1].flatMap fun shift =>
    [75,15,3,1].flatMap fun slopes =>
      [75,15,3].map fun context => ⟨shift,slopes,context⟩

structure Candidate where
  prior : Prior
  studyLosses : Vec
  deriving Inhabited

def Candidate.loss (c : Candidate) : Float := MealHistory.mean c.studyLosses

structure Calibration where
  fit : Fit
  studies : Array String
  scores : Array Candidate
  deriving Inhabited

/-- Calibrate from the source studies only. For each inner validation study,
    rebuild the population model from the remaining source studies. -/
def calibrate (src : Panel) (excluded : String) (target : Target) : Option Calibration := do
  let names := MealHistory.studies.filter (· != excluded)
  guard ((excluded == "deployment" || MealHistory.studies.contains excluded) &&
    src.all (fun r => names.contains r.study) && names.all (fun name => src.any (·.study == name)))
  let legacy := PersonalTransfer.reference src target
  let population ← MealHistory.fit legacy excluded
  let validation ← names.mapM fun name => do
    let training ← MealHistory.fit (legacy.filter (·.study != name)) name
    return (src.filter (·.study == name), training)
  let scores ← candidates.mapM fun prior => do
    let losses ← validation.mapM fun (rows, training) => do
      let predictions ← replay target rows ⟨training, prior, 0⟩
      let updated := predictions.filter (·.history > 0)
      guard (!updated.isEmpty)
      return MealHistory.mean (personMeans updated Prediction.person Prediction.error)
    guard (losses.all Float.isFinite)
    return Candidate.mk prior losses.toArray
  let first :: others := scores | none
  let best := others.foldl (fun best c => if c.loss < best.loss then c else best) first
  return ⟨⟨population, best.prior, best.loss⟩, names.toArray, scores.toArray⟩

def fit (src : Panel) (excluded : String) (target : Target) : Option Fit :=
  (calibrate src excluded target).map (·.fit)

def scoreStudy (study : String) (target : Target) (model : Fit)
    (legacy : PersonalTransfer.Fit) (test : Panel) : Option (List String) := do
  let new ← replay target test model
  let old ← PersonalTransfer.replay target test legacy.population legacy.offset legacy.rule
  guard (new.size == old.size)
  let matched := old.zip new
  guard (matched.all fun (a,b) => a.person == b.person && a.history == b.history &&
    a.observed == b.observed)
  let mut lines := []
  for (history,lo,hi) in [("first",0,0),("updated",1,test.size),("one_to_three",1,3),
                           ("four_to_nine",4,9),("ten_plus",10,test.size)] do
    let group := matched.filter fun (_,p) => lo ≤ p.history && p.history ≤ hi
    let mean := fun f => MealHistory.mean (personMeans group (fun p => p.2.person) f)
    let gains := personMeans group (fun p => p.2.person) fun (a,b) =>
      PersonalTransfer.distance a - b.error
    guard (gains.size > 1)
    let frozen := mean fun (a,_) => (a.frozen - a.observed).abs
    let score := s!"{frozen},{mean (PersonalTransfer.distance ∘ Prod.fst)},{mean (Prediction.error ∘ Prod.snd)}"
    let gainsText := s!"{MealHistory.mean gains},{pairedSE gains},{(gains.filter (· > 0)).size}"
    let prior := model.prior
    lines := s!"{study},{target.label},{history},{gains.size},{group.size},{prior.shift},{prior.slopes},{prior.context},{score},{gainsText}" :: lines
  return lines.reverse

def report (data : Panel) : Option (List String) := do
  guard (data.all (fun row => MealHistory.studies.contains row.study))
  let mut lines := ["test,target,history,people,meals,intercept_precision,core_precision,context_precision,frozen_mae,existing_slopes_mae,grouped_mae,gain,gain_se,people_better"]
  for target in [Target.average,.peak] do
    for study in MealHistory.studies do
      let train := data.filter (·.study != study)
      let model ← fit train study target
      let legacy ← PersonalTransfer.fit train study target
      lines := lines ++ (← scoreStudy study target model legacy (data.filter (·.study == study)))
  return lines

/-- All candidates and their held-study scores, including the paired dispersion
    in the score gap against the selected candidate across the source studies. -/
def parameterReport (data : Panel) : Option (List String) := do
  let mut lines := ["test,target,selected,intercept_precision,core_precision,context_precision,source_mae,gap_to_selected,gap_se,AZT1D,BUT-CGM,CGMacros,HUPA-UCM"]
  for target in [Target.average,.peak] do
    for study in MealHistory.studies ++ ["deployment"] do
      let calibration ← calibrate (data.filter (·.study != study)) study target
      let best ← calibration.scores.find? (·.prior == calibration.fit.prior)
      for score in calibration.scores do
        let differences := score.studyLosses.zipWith (· - ·) best.studyLosses
        let byStudy := MealHistory.studies.map fun name =>
          match calibration.studies.idxOf? name with
          | some i => toString score.studyLosses[i]!
          | none => ""
        let p := score.prior
        let chosen := p == best.prior
        lines := s!"{study},{target.label},{chosen},{p.shift},{p.slopes},{p.context},{score.loss},{MealHistory.mean differences},{pairedSE differences},{String.intercalate "," byStudy}" :: lines
  return lines.reverse

def runReport (makeReport : Panel → Option (List String)) : IO UInt32 := do
  let some data ← PersonalTransfer.loadPanel | return 2
  let some result := makeReport data | do
    IO.eprintln "Failed grouped glucose calibration or validation"
    return 1
  for line in result do IO.println line
  return 0

def run : IO UInt32 := runReport report

def runParameters : IO UInt32 := runReport parameterReport

#guard (do
  let profile ← Profile.start ⟨#[10,0,0,0],⟨2,5,4⟩,0⟩
  let x : Input := ⟨0,120,0,50,0,none,none,none⟩
  let first ← profile.next x
  let updated ← profile.learn x 17
  let next ← updated.next {x with minute := 120}
  return first.estimate == 10 && leverage first == 0.75 && next.estimate == 13 &&
    (updated.next {x with minute := 119}).isNone) == some true

end NutriForm.Validation.AdaptiveGlucose
