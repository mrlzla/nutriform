module
public import NutriForm.Validation.VerifiedLinear
public import NutriForm.CLI.FeedingPanel
meta import NutriForm.Validation.FeedingPanel
meta import NutriForm.Validation.ProcessingCohort

/-! Second-period forecasts from information known by the end of day seven.
    Fit each model in only one inpatient crossover, with one row per person. -/
@[expose] public section
namespace NutriForm.Validation.PersonalMarkers
open FeedingPanel (Panel Period Outcome)
open VascularRisk (Vec)

structure PriorMarkers where
  homa : Float
  crp : Float
  matsuda : Float

structure Predictors where
  entry : Vec
  prior : PriorMarkers
  energy : Float
  weightChange : Float

structure Observation where
  upf : Bool
  inputs : Predictors
  actual : Float

def measurement (target : Outcome) (p : Period) : Option Float :=
  match target with
  | .resistance => p.homa
  | .inflammation => p.crp
  | .sensitivity => some p.matsuda
  | _ => none

def observed (target : Outcome) (a : Predictors) : Float :=
  match target with
  | .resistance => a.prior.homa
  | .inflammation => a.prior.crp
  | _ => a.prior.matsuda

/-- History is read from the first period and the outcome from the second period.
    Once projected, no later food, weight or second-period assay appears in the
    predictors' inputs. -/
def observation (target : Outcome) (first second : Period) : Option Observation := do
  guard (first.phase == 1 && second.phase == 2 && first.upf == second.upf &&
    first.person == second.person)
  let homa ← first.homa
  let crp ← first.crp
  let outcome ← measurement target second
  let inflammation := target == .inflammation
  let entry ← if inflammation then first.baseCRP else first.baseHoma
  guard ([entry,homa,crp,first.matsuda,outcome,second.early,second.w7].all Float.isFinite &&
    crp ≥ 0 && homa > 0 && first.matsuda > 0 &&
    (if inflammation then entry ≥ 0 && outcome ≥ 0 else entry > 0 && outcome > 0))
  let entryAssay := if inflammation then (1 + entry).log else entry.log
  let baseline := #[(first.age-30)/10,first.male-0.5,(first.weight-80)/15,
    (first.fat-25)/10,(first.ree-1500)/250,entryAssay]
  return ⟨first.upf,⟨baseline,⟨homa,crp,first.matsuda⟩,(second.early-2500)/500,second.w7⟩,outcome⟩

def observations (data : Panel) (target : Outcome) : Array Observation := Id.run do
  let mut result := #[]
  for first in data.filter (·.phase == 1) do
    let later := data.filter fun p => p.phase == 2 && p.upf == first.upf && p.person == first.person
    if let [second] := later.toList then
      if let some row := observation target first second then
        result := result.push row
  return result

inductive Model where
  | entry | entryDay7 | last | firstPanel | full
  deriving BEq, Repr

def Model.label : Model → String
  | .entry => "entry_only"
  | .entryDay7 => "day7_entry_assay"
  | .last => "last_observed"
  | .firstPanel => "entry_and_period1_panel"
  | .full => "day7_and_period1_panel"

def features (m : Model) (a : Predictors) : Vec :=
  -- Phase 2's encoded value 0.5 reproduces the previous day-7 assay specification.
  let start := if m == .entryDay7 || m == .full then #[1,0.5,a.energy,a.weightChange] else #[1]
  let entry := start ++ a.entry
  if m == .firstPanel || m == .full then
    entry ++ #[a.prior.homa.log,(1+a.prior.crp).log,a.prior.matsuda.log]
  else entry

def ridge : Float := 10

def predict (target : Outcome) (model : Model) (train test : Array Observation) :
    Option Vec := do
  let source ← train[0]?
  guard (!test.isEmpty && train.all (·.upf == source.upf) && test.all (·.upf != source.upf))
  if model == .last then return test.map fun a => observed target a.inputs
  let rows := train.map fun a => VascularRisk.Row.mk (features model a.inputs) a.actual 1
  let b ← VerifiedLinear.fit rows ridge
  let predictions := test.map fun a => (b.zipWith (· * ·) (features model a.inputs)).sum
  guard (predictions.all Float.isFinite)
  return predictions

structure Contrast where
  referenceMAE : Float
  modelMAE : Float
  gain : Float
  gainSE : Float
  peopleBetter : Nat
  modelBias : Float

def compare (actual reference model : Vec) : Option Contrast := do
  guard (actual.size ≥ 2 && reference.size == actual.size && model.size == actual.size)
  let refErrors := reference.zipWith (· - ·) actual
  let errors := model.zipWith (· - ·) actual
  let refLoss := refErrors.map Float.abs
  let loss := errors.map Float.abs
  let gains := refLoss.zipWith (· - ·) loss
  let gain := FeedingPanel.mean gains
  let n := Float.ofNat gains.size
  let se := ((gains.map fun x => (x-gain)*(x-gain)).sum/(n*(n-1))).sqrt
  guard ([gain,se].all Float.isFinite)
  return ⟨FeedingPanel.mean refLoss,FeedingPanel.mean loss,gain,se,
    (gains.filter (· > 0)).size,FeedingPanel.mean errors⟩

def header := "train,test,n_train,n_test,outcome,reference,model,ridge,reference_mae,model_mae,gain,gain_se,people_better,model_bias"

def report (data : Panel) : Option (Array String) := do
  let mut lines := #[header]
  for target in [Outcome.resistance,.inflammation,.sensitivity] do
    let rows := observations data target
    for source in [true,false] do
      let train := rows.filter (·.upf == source)
      let test := rows.filter (·.upf != source)
      let actual := test.map (·.actual)
      let entry ← predict target .entry train test
      let day7 ← predict target .entryDay7 train test
      let last ← predict target .last train test
      let panel ← predict target .firstPanel train test
      let full ← predict target .full train test
      let studies := if source then "UPF,LCLF" else "LCLF,UPF"
      for (refName,modelName,reference,model) in
          [(Model.entry,Model.firstPanel,entry,panel),(.entry,.full,entry,full),
           (.entryDay7,.full,day7,full),(.last,.full,last,full),(.firstPanel,.full,panel,full)] do
        let stats ← compare actual reference model
        lines := lines.push <|
          s!"{studies},{train.size},{test.size},{target.label},{refName.label},{modelName.label},{ridge}," ++
          s!"{stats.referenceMAE},{stats.modelMAE},{stats.gain},{stats.gainSE},{stats.peopleBetter},{stats.modelBias}"
  return lines

def run : IO UInt32 := do
  let some data ← CLI.FeedingPanel.loadPanel | return 2
  let some lines := report data | do IO.eprintln "Personal marker transfer needs matched first and second periods, complete marker panels in both trials and a verified ridge fit."; return 1
  for line in lines do IO.println line
  return 0

private def fixtureFirst : Period :=
  { (default : Period) with
    upf := true, person := 3, phase := 1, homa := some 2, crp := some 1,
    matsuda := 4, baseHoma := some 3, baseCRP := some 2 }

private def fixtureSecond : Period :=
  { fixtureFirst with
    phase := 2, homa := some 8, crp := some 9, matsuda := 16,
    early := 2000, w7 := -1 }

#guard (observation .resistance fixtureSecond fixtureFirst).isNone
#guard (observation .resistance fixtureFirst {fixtureSecond with upf := false}).isNone
#guard (observation .resistance fixtureFirst {fixtureSecond with person := 4}).isNone
#guard (observation .resistance {fixtureFirst with crp := none} fixtureSecond).isNone
#guard ((observation .resistance fixtureFirst fixtureSecond).map
  (fun a => observed .resistance a.inputs)) == some 2
#guard ((observation .resistance fixtureFirst fixtureSecond).map (·.actual)) == some 8
#guard (observation .resistance fixtureFirst fixtureSecond).map (fun a => features .entryDay7 a.inputs) ==
  some (FeedingPanel.features .resistance .fasting fixtureSecond)
#guard (observation .resistance fixtureFirst fixtureSecond).map (fun a => features .full a.inputs) ==
  (observation .resistance fixtureFirst
    {fixtureSecond with homa := some 7, crp := some 10, matsuda := 20, w14 := 99, week2 := 50}
    ).map (fun a => features .full a.inputs)
#guard ((compare #[0,0] #[2,4] #[1,1]).map (·.gainSE)) == some 1
#guard (do
  let a ← observation .resistance fixtureFirst fixtureSecond
  predict .resistance .full #[a] #[a]).isNone

end NutriForm.Validation.PersonalMarkers
