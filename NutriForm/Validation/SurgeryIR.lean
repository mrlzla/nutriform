module
public import NutriForm.Validation.VerifiedLinear
public import NutriForm.Statistics
public import NutriForm.Paths
public import NutriForm.Validation.ProcessingCohort

/-! Forecasts of measured clamp M after surgery using information available
by the two-week visit. Each horizon has a separate leave-one-person-out fit. -/
@[expose] public section
namespace NutriForm.Validation.SurgeryIR

structure Visit where
  person : Nat
  week : Nat
  baseline : Option Float
  early : Option Float
  observed : Float
  nefa : Option Float
  insulin : Option Float
  dag : Option Float
  ceramide : Option Float
  deriving Inhabited

def header := "participant_index\tweek\tm_baseline_micro\tm_week2_micro\tm_target_micro" ++
  "\tnefa_change_log_micro\tinsulin_change_log_micro\tdag_change_log_micro\tceramide_change_log_micro"

def parsePositive (s : String) : Option Float := do
  let v ← s.toNat?
  guard (0 < v && v ≤ 100000000)
  return v.toFloat / 1000000

def parseLogChange (s : String) : Option Float := do
  let v ← s.toInt?
  guard (v.natAbs ≤ 20000000)
  return v.toFloat / 1000000

def parseOptional (f : String → Option Float) (s : String) : Option (Option Float) :=
  if s.isEmpty then some none else some <$> f s

def parse (line : String) : Option Visit := do
  let [i, w, m0, m2, y, f, u, d, c] := line.splitOn "\t" | none
  let person ← i.toNat?
  let week ← w.toNat?
  guard (0 < person && person ≤ 49 && #[12, 24, 52].contains week)
  return ⟨person, week, ← parseOptional parsePositive m0, ← parseOptional parsePositive m2,
    ← parsePositive y, ← parseOptional parseLogChange f, ← parseOptional parseLogChange u,
    ← parseOptional parseLogChange d, ← parseOptional parseLogChange c⟩

def Visit.hasEarly (r : Visit) : Bool :=
  r.baseline.isSome && r.early.isSome && r.nefa.isSome && r.insulin.isSome

def Visit.hasLipids (r : Visit) : Bool := r.hasEarly && r.dag.isSome && r.ceramide.isSome

def Visit.noNearZero (r : Visit) : Bool :=
  (r.baseline.any (· > 0.01)) && (r.early.any (· > 0.01)) && r.observed > 0.01

inductive Model where
  | copyBaseline | baseline | copyWeek2 | week2 | prior | nefa | insulin | blood | lipids | bloodLipids
  deriving BEq, Inhabited

def Model.label : Model → String
  | .copyBaseline => "copy_baseline_M"
  | .baseline => "calibrated_baseline_M"
  | .copyWeek2 => "copy_week2_M"
  | .week2 => "calibrated_week2_M"
  | .prior => "calibrated_prior_M"
  | .nefa => "prior_M_plus_NEFA_change"
  | .insulin => "prior_M_plus_insulin_change"
  | .blood => "prior_M_plus_NEFA_and_insulin_changes"
  | .lipids => "prior_M_plus_DAG_and_ceramide_changes"
  | .bloodLipids => "prior_M_plus_blood_and_muscle_lipid_changes"

def Model.copy (m : Model) : Bool := m == .copyBaseline || m == .copyWeek2

def Model.anchor (m : Model) (r : Visit) : Option Float :=
  if m == .copyBaseline || m == .baseline then r.baseline else r.early

def Model.extras (m : Model) (r : Visit) : Option (Array Float) := do
  match m with
  | .nefa => return #[← r.nefa]
  | .insulin => return #[← r.insulin]
  | .blood => return #[← r.nefa, ← r.insulin]
  | .lipids => return #[← r.dag, ← r.ceramide]
  | .bloodLipids => return #[← r.nefa, ← r.insulin, ← r.dag, ← r.ceramide]
  | _ => return #[]

def Model.features (m : Model) (r : Visit) : Option (Array Float) := do
  let anchor ← m.anchor r
  let x := #[1, anchor.log]
  if m == .baseline || m == .week2 then return x
  return x ++ #[(anchor / (← r.baseline)).log] ++ (← m.extras r)

/-- Fit change in log M from the model's anchor. Ridge penalizes slopes on
the mean squared-error scale, leaving the intercept unpenalized. The anchor
sets the persistence reference, and all fitted quantities use training rows. -/
def forecast (model : Model) (training : Array Visit) (target : Visit) : Option Float := do
  let anchor ← model.anchor target
  if model.copy then return anchor
  guard (!training.isEmpty && training.all fun r => r.week == target.week && r.person != target.person)
  let inputs ← training.mapM fun r => do
    let x ← model.features r
    let start ← model.anchor r
    return VascularRisk.Row.mk x ((r.observed / start).log) 1
  let beta ← VerifiedLinear.fit inputs (0.1 * inputs.size.toFloat)
  let x ← model.features target
  let estimate := anchor * (beta.zipWith (· * ·) x).sum.exp
  guard (estimate.isFinite && estimate > 0)
  return estimate

def predictHeldOut (model : Model) (data : Array Visit) : Option (Array Float) :=
  data.mapM fun target => forecast model (data.filter (·.person != target.person)) target

def checked {α : Type} (value : Option α) (message : String) : IO α :=
  match value with
  | some x => pure x
  | none => throw (IO.userError message)

abbrev mean := NutriForm.Statistics.mean

def absErrors (data : Array Visit) (predicted : Array Float) : Array Float :=
  data.zipWith (fun r y => (y - r.observed).abs) predicted

def reportRow (sample : String) (data : Array Visit) (model : Model)
    (predicted copy prior : Array Float) : String :=
  let errors := data.zipWith (fun r y => y - r.observed) predicted
  let abs := errors.map Float.abs
  let mae := mean abs
  let rmse := (mean (errors.map fun e => e * e)).sqrt
  let absLog := mean (data.zipWith (fun r y => (y / r.observed).log.abs) predicted)
  let pairedDelta := mae - mean prior
  let wins := (abs.zipWith (fun a b => decide (a < b)) prior).countP id
  s!"{sample},{data[0]!.week},{data.size},{model.label},{mae},{rmse},{mean errors},{absLog}," ++
    s!"{mae - mean copy},{pairedDelta},{wins}"

def baselineModels : Array Model := #[.copyBaseline, .baseline]

def earlyModels : Array Model :=
  baselineModels ++ #[.copyWeek2, .week2, .prior, .nefa, .insulin, .blood]

def lipidModels : Array Model := earlyModels ++ #[.lipids, .bloodLipids]

def report (sample : String) (data : Array Visit) (models : Array Model)
    (copyModel priorModel : Model) : IO (Array String) := do
  unless data.size > 2 do
    throw (IO.userError s!"Too few records for surgery forecast {sample}")
  let predict := fun model => checked (predictHeldOut model data)
    s!"Failed held-out surgery forecast for {sample} / {model.label}"
  let copy := absErrors data (← predict copyModel)
  let prior := absErrors data (← predict priorModel)
  models.mapM fun model => do
    return reportRow sample data model (← predict model) copy prior

def writeReport (path header : String) (rows : Array String) : IO Unit :=
  NutriForm.Paths.writeReport path (String.intercalate "\n" (header :: rows.toList) ++ "\n")

def run : IO UInt32 := do
  let lines ← IO.FS.lines (← NutriForm.Paths.data "build/surgery-ir/forecasts.tsv")
  unless lines[0]? == some header do
    throw (IO.userError "Invalid surgery clamp TSV header")
  let records ← (lines.extract 1 lines.size).mapIdxM fun k line =>
    checked (parse line) s!"Invalid surgery clamp record at TSV line {k+2}"
  let keys := records.map fun r => (r.person, r.week)
  unless keys.toList.eraseDups.length == records.size do
    throw (IO.userError "Duplicate surgery clamp visit")
  let mut result := #[]
  let mut coverage := #[]
  for (week, expected) in #[(12, #[42, 41, 34, 33, 7, 6]), (24, #[40, 40, 33, 32, 7, 6]),
      (52, #[40, 40, 33, 32, 7, 6])] do
    let observed := records.filter (·.week == week)
    let baseline := observed.filter (·.baseline.isSome)
    let early := observed.filter Visit.hasEarly
    let earlySensitivity := early.filter Visit.noNearZero
    let lipid := early.filter Visit.hasLipids
    let lipidSensitivity := lipid.filter Visit.noNearZero
    let availableWeek2 := observed.countP (·.early.isSome)
    let sizes := #[observed.size, baseline.size, early.size, earlySensitivity.size, lipid.size,
      lipidSensitivity.size]
    unless sizes == expected && availableWeek2 == early.size do
      throw (IO.userError s!"Unexpected surgery clamp coverage at week {week}")
    coverage := coverage.push (s!"{week},{observed.size},{baseline.size},{availableWeek2},{early.size}," ++
      s!"{earlySensitivity.size},{lipid.size},{lipidSensitivity.size}")
    for (sample, data, models, reference, priorModel) in #[
        ("baseline_available", baseline, baselineModels, Model.copyBaseline, .baseline),
        ("week2_complete", early, earlyModels, .copyWeek2, .prior),
        ("week2_complete_M_above_0.01", earlySensitivity, earlyModels, .copyWeek2, .prior),
        ("muscle_lipids_available", lipid, lipidModels, .copyWeek2, .prior),
        ("muscle_lipids_available_M_above_0.01", lipidSensitivity, lipidModels, .copyWeek2, .prior)] do
      result := result ++ (← report sample data models reference priorModel)
  writeReport "surgery-ir.csv"
    ("sample,held_out_week,people,model,mae_M,rmse_M,bias_M,mae_log_M," ++
      "delta_mae_vs_copy,delta_mae_vs_calibrated_prior_M,people_with_lower_error_than_prior") result
  writeReport "surgery-ir-coverage.csv"
    ("week,observed_M,baseline_M_available,week2_M_available,week2_complete," ++
      "week2_complete_M_above_0_01,muscle_lipids_available,muscle_lipids_available_M_above_0_01") coverage
  IO.println s!"Surgery M forecasts evaluated over {records.size} observed follow-up visits."
  return 0

end NutriForm.Validation.SurgeryIR
