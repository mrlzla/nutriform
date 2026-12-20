module
public import NutriForm.Validation.TissueKinetics

/-! Study-blocked validation of prediction rules for tissue change. -/
namespace NutriForm.Validation.TissueUncertainty

open TissueKinetics

private def steps : Nat := 24

private def mean (xs : List Float) : Float := xs.sum / Float.ofNat xs.length

private structure Profile where
  fixed : Fit
  best : Fit
  plausible : List Fit
  all : List Fit
  trainingMean : Float

private structure Range where
  lo : Float
  hi : Float

private def span (xs : List Float) : Option Range := do
  let x ← xs.head?
  return ⟨xs.foldl min x, xs.foldl max x⟩

private def profile (t : Target) (speeds : List Float) (train : List Obs) : Option Profile := do
  let fits ← speeds.mapM fun speed => fitAt t train speed steps
  let fixed ← fits.find? (·.speed == 1)
  let best ← bestFit fits
  let trainingMean := (List.zipWith (fun r w => w*r.change) train (weights train)).sum
  return ⟨fixed,best,fits.filter (·.mse ≤ 1.05*best.mse),fits,trainingMean⟩

private def predict (t : Target) (r : Obs) (f : Fit) : Option Float := do
  let y := f.scale * (← signal t f.speed r.x steps)
  guard y.isFinite
  return y

private def adverse (t : Target) (y : Float) : Bool :=
  if t == .cap then y < 0 else y > 0

private structure Prediction where
  baselineMean : Float
  fixed : Float
  best : Float
  plausible : Float
  ensemble : Float
  plausibleRange : Range
  gridRange : Range
  plausibleAdverse : Nat
  gridAdverse : Nat

private def forecast (t : Target) (p : Profile) (r : Obs) : Option Prediction := do
  let fixed ← predict t r p.fixed
  let best ← predict t r p.best
  let plausible ← p.plausible.mapM (predict t r)
  let full ← p.all.mapM (predict t r)
  return ⟨p.trainingMean,fixed,best,mean plausible,mean full,← span plausible,← span full,
    (plausible.filter (adverse t)).length,(full.filter (adverse t)).length⟩

private structure Omission where
  study : String
  profile : Profile
  maxError : Float

/-- Each omitted study supplies one residual score, the maximum across its arm-visits. -/
private def omitStudy (t : Target) (speeds : List Float) (train : List Obs) (study : String) :
    Option Omission := do
  let p ← profile t speeds (train.filter (·.study != study))
  let errors ← (train.filter (·.study == study)).mapM fun r => do
    let ys ← p.all.mapM (predict t r)
    return (r.change - mean ys).abs
  return ⟨study,p,(← span errors).hi⟩

private structure Row where
  observation : Obs
  prediction : Prediction
  deleted : List Prediction
  bestLOO : Option Range
  ensembleLOO : Option Range
  looAdverse : Nat
  residualEnvelope : Option Range

private def evaluate (t : Target) (p : Profile) (omissions : List Omission) (r : Obs) : Option Row := do
  let prediction ← forecast t p r
  let deleted ← omissions.mapM fun o => forecast t o.profile r
  let ensembleLOO := span (deleted.map (·.ensemble))
  let envelope := do
    let ys ← ensembleLOO
    let pad := (omissions.map (·.maxError)).foldl max 0
    return ⟨ys.lo - pad,ys.hi + pad⟩
  return ⟨r,prediction,deleted,span (deleted.map (·.best)),ensembleLOO,
    (deleted.filter fun d => adverse t d.ensemble).length,envelope⟩

private structure Trial where
  split : String
  gridName : String
  target : Target
  studyCount : Nat
  profile : Profile
  omissions : List Omission
  rows : List Row

private def validate (split gridName : String) (speeds : List Float) (t : Target)
    (train test : List Obs) : Option Trial := do
  let trainIDs := ids train
  guard (!test.isEmpty && test.all Obs.valid && (ids test).all fun i => !trainIDs.contains i)
  let p ← profile t speeds train
  let omissions ← if trainIDs.length < 2 then pure [] else trainIDs.mapM (omitStudy t speeds train)
  let rows ← test.mapM (evaluate t p omissions)
  return ⟨split,gridName,t,trainIDs.length,p,omissions,rows⟩

private def trials : Option (List Trial) := do
  let pac := inflammation "PACMAN-AMI" Artery.pacman
  let col := inflammation "COLOCT" Artery.coloct
  let wide := [0.00390625,0.0078125,0.015625,0.03125] ++ grid ++ [32,64,128,256]
  let runs ← [("primary",grid),("wide",wide)].mapM fun (label,speeds) => do
    return [← validate "external" label speeds .lipid (development .lipid) (excluded .lipid),
      ← validate "external" label speeds .cap (development .cap) (excluded .cap),
      ← validate "PACMAN->COLOCT" label speeds .immune pac col,
      ← validate "COLOCT->PACMAN" label speeds .immune col pac]
  return runs.flatten

private def studies (rows : List Row) : List String := ids (rows.map (·.observation))

private def inStudy (rows : List Row) (study : String) : List Row :=
  rows.filter (·.observation.study == study)

private def mae (rows : List Row) (predictChange : Row → Float) : Float :=
  mean ((studies rows).map fun s => mean ((inStudy rows s).map fun r =>
    (r.observation.change - predictChange r).abs))

private def metrics (rows : List Row) : String :=
  s!"meanMAE={mae rows (·.prediction.baselineMean)} fixedMAE={mae rows (·.prediction.fixed)} " ++
    s!"bestMAE={mae rows (·.prediction.best)} plausibleMAE={mae rows (·.prediction.plausible)} " ++
    s!"ensembleMAE={mae rows (·.prediction.ensemble)}"

private def covered (r : Row) : Bool := r.residualEnvelope.any fun b =>
  b.lo ≤ r.observation.change && r.observation.change ≤ b.hi

private def describeStudy (a : Trial) (study : String) : String := Id.run do
  let rows := inStudy a.rows study
  let p := a.profile
  let nAdverse := (rows.filter fun r => adverse a.target r.observation.change).length
  let nearAll := (rows.filter (·.prediction.plausibleAdverse == p.plausible.length)).length
  let nearAny := (rows.filter (·.prediction.plausibleAdverse > 0)).length
  let gridAll := (rows.filter (·.prediction.gridAdverse == p.all.length)).length
  let gridAny := (rows.filter (·.prediction.gridAdverse > 0)).length
  let missed := (rows.filter fun r => adverse a.target r.observation.change &&
    r.prediction.gridAdverse == 0).length
  let falseAlarms := (rows.filter fun r => !adverse a.target r.observation.change &&
    r.prediction.gridAdverse == p.all.length).length
  let envelope := if a.omissions.isEmpty then "NA" else
    s!"{(rows.filter covered).length}/{rows.length}"
  return s!"  {study} rows={rows.length} {metrics rows} observedAdverse={nAdverse} " ++
    s!"plausibleAdverseAll={nearAll} plausibleAdverseAny={nearAny} " ++
    s!"gridAdverseAll={gridAll} gridAdverseAny={gridAny} gridUnanimousMisses={missed} " ++
    s!"gridUnanimousFalseAlarms={falseAlarms} envelopeCoveredRows={envelope}"

public def report : Thunk (Option (List String)) := Thunk.mk fun _ => do
  let runs ← trials
  let mut out := [
    "Tissue change conditional on measured exposure. Outer tests are retrospective and held out by study. Observations are published arm-visit summaries.",
    "MAE uses equal study weights and equal arm-visit weights within each study. Units: arc degrees and cap micrometres.",
    "The 24-step primary grid is 1/16 to 16. The sensitivity grid is 1/256 to 256 at the same resolution.",
    "Fixed refits the observation scale at speed one. Best minimizes training MSE. Plausible averages speeds within 5% of that MSE. Ensemble averages the full log-speed grid. Each average weights its grid points equally.",
    "Candidate prediction ranges reflect spread across fitted speeds. Adverse is strictly increased arc or decreased cap. Any/all count arm-visits whose candidate fits predict adverse change. Unanimous misses and false alarms compare all full-grid signs with the observed sign.",
    "Training sensitivity drops one whole training study and refits the profile. A deletion error is the largest absolute full-grid ensemble error in that omitted study.",
    "The exploratory residual envelope expands the deletion-ensemble range on the test input by the largest deletion error. Its observed coverage is descriptive. With at most three training studies and heterogeneous protocols, no calibrated prediction intervals are reported."]
  for a in runs do
    let p := a.profile
    let testIDs := studies a.rows
    out := out ++ [s!"{a.gridName} {a.target.label} {a.split} trainStudies={a.studyCount} " ++
      s!"testStudies={testIDs.length} bestSpeed={p.best.speed} bestScale={p.best.scale} " ++
      s!"plausibleFits={p.plausible.length}/{p.all.length} {metrics a.rows}"]
    out := out ++ testIDs.map (describeStudy a)
    if a.omissions.isEmpty then
      out := out ++ ["  Training-study deletion unavailable with one training study."]
    for (o,i) in a.omissions.zipIdx do
      let deletedRows ← a.rows.mapM fun r => do
        let prediction ← r.deleted[i]?
        return {r with prediction}
      let deletionMAE := fun f => mae deletedRows (fun r => f r.prediction)
      out := out ++ [s!"  omit={o.study} bestSpeed={o.profile.best.speed} bestScale={o.profile.best.scale} " ++
        s!"omittedStudyMaxError={o.maxError} heldoutBestMAE={deletionMAE (·.best)} " ++
        s!"heldoutPlausibleMAE={deletionMAE (·.plausible)} heldoutEnsembleMAE={deletionMAE (·.ensemble)}"]
  return out

private def rangeColumns (a : Option Range) : List String :=
  a.elim ["NA","NA"] (fun r => [toString r.lo,toString r.hi])

private def csvRow (a : Trial) (r : Row) : String :=
  let o := r.observation
  let p := r.prediction
  String.intercalate "," ([a.gridName,a.target.label,a.split,o.study,o.arm,
    toString o.x.periods.length,toString ((o.x.periods.map Prod.fst).sum),toString o.change,
    toString (adverse a.target o.change),toString p.baselineMean,toString p.fixed,toString p.best,
    toString p.plausible,toString p.ensemble,toString p.plausibleAdverse,toString a.profile.plausible.length,
    toString p.gridAdverse,toString a.profile.all.length] ++
    rangeColumns (some p.plausibleRange) ++ rangeColumns (some p.gridRange) ++
    rangeColumns r.bestLOO ++ rangeColumns r.ensembleLOO ++
    [if r.deleted.isEmpty then "NA" else toString r.looAdverse,toString r.deleted.length] ++
    rangeColumns r.residualEnvelope)

public def csv : Thunk (Option (List String)) := Thunk.mk fun _ => do
  let runs ← trials
  let header := "grid,target,split,study,arm,visit,years,observed,observed_adverse,training_mean," ++
    "fixed,best,plausible_mean,ensemble_mean,plausible_adverse,plausible_count,grid_adverse,grid_count," ++
    "plausible_lo,plausible_hi,grid_lo,grid_hi,loo_best_lo,loo_best_hi,loo_ensemble_lo,loo_ensemble_hi," ++
    "loo_ensemble_adverse,loo_count,residual_envelope_lo,residual_envelope_hi"
  return header :: runs.flatMap (fun a => a.rows.map (csvRow a))

end NutriForm.Validation.TissueUncertainty
