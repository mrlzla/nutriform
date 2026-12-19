module
public import NutriForm.Numbers

/-! Published crossover contrasts for mean interstitial glucose over the two
hours after a meal. Each publication contributes one equally weighted group. -/
public section
namespace NutriForm.Validation.ExerciseTiming

structure Walk where
  startMin : Nat
  durationMin : Nat
  deriving Repr

structure Contrast where
  walk : Walk
  inactiveMmolL : Rat
  activeMmolL : Rat
  deriving Repr

structure Study where
  name : String
  contrasts : List Contrast
  deriving Repr

/-- The glucose-specific mass conversion, in mg/dL per mmol/L. -/
def mgDlPerMmolL : Rat := 18.0156

private def Contrast.reference (row : Contrast) : Rat :=
  row.inactiveMmolL * mgDlPerMmolL

private def Contrast.observed (row : Contrast) : Rat :=
  (row.activeMmolL - row.inactiveMmolL) * mgDlPerMmolL

-- Solomon et al., Figure 3b digitized to 0.01 mmol/L. The drink had to be
-- finished within 10 minutes. The two starts use the interval midpoints.
-- Li et al., Medical Science Monitor, Table 3. Start timed from first bite.
def studies : List Study :=
  [⟨"solomon2020", [⟨⟨5, 30⟩, 5.63, 5.16⟩, ⟨⟨35, 30⟩, 5.63, 5.61⟩]⟩,
   ⟨"li2018_no_walk", [⟨⟨30, 20⟩, 8.9, 8.2⟩]⟩]

inductive Model where
  | noEffect | fixedDelta | referenceScaled | duration | startAndDuration
  | referenceAndDuration | referenceStartAndDuration
  deriving Repr, DecidableEq

private def Model.name : Model → String
  | .noEffect => "no_effect"
  | .fixedDelta => "fixed_delta"
  | .referenceScaled => "reference_scaled"
  | .duration => "duration"
  | .startAndDuration => "start_and_duration"
  | .referenceAndDuration => "reference_and_duration"
  | .referenceStartAndDuration => "reference_start_and_duration"

private def models : List Model :=
  [.noEffect, .fixedDelta, .referenceScaled, .duration, .startAndDuration,
   .referenceAndDuration, .referenceStartAndDuration]

private def Model.feature (model : Model) (referenceMgDl : Rat) (walk : Walk) : Rat :=
  let duration : Rat := (walk.durationMin : Rat) / 30
  let remainingWindow := max 0 (1 - (walk.startMin : Rat) / 120)
  match model with
  | .noEffect => 0
  | .fixedDelta => 1
  | .referenceScaled => referenceMgDl
  | .duration => duration
  | .startAndDuration => duration * remainingWindow
  | .referenceAndDuration => referenceMgDl * duration
  | .referenceStartAndDuration => referenceMgDl * duration * remainingWindow

/-- One least-squares coefficient. The arms in a publication share its total
weight. The zero-effect model has no free coefficient. -/
private def fit (model : Model) (training : List Study) : Rat := Id.run do
  let mut numerator : Rat := 0
  let mut denominator : Rat := 0
  for study in training do
    let weight : Rat := 1 / (study.contrasts.length : Rat)
    for row in study.contrasts do
      let x := model.feature row.reference row.walk
      numerator := numerator + weight * x * row.observed
      denominator := denominator + weight * x * x
  return if denominator == 0 then 0 else numerator / denominator

private def fittedDelta (model : Model) (training : List Study) (referenceMgDl : Rat)
    (walk : Walk) : Rat :=
  fit model training * model.feature referenceMgDl walk

structure Prediction where
  referenceMgDl : Rat
  deltaMgDl : Rat
  meanMgDl : Rat
  deriving Repr

/-- Scenario for a single light-to-moderate walk after a meal, anchored to a
matched no-walk 0–120 minute CGM mean. The selected model pools walks within
study support since the timing-and-duration model lost on held-out studies. -/
def predict (referenceMeanMgDl : Rat) (startMinutesAfterFirstBite durationMinutes : Nat) :
    Option Prediction := do
  guard (101.43 ≤ referenceMeanMgDl ∧ referenceMeanMgDl ≤ 160.34)
  guard (startMinutesAfterFirstBite ≤ 40 ∧ 20 ≤ durationMinutes ∧ durationMinutes ≤ 30)
  let delta := fittedDelta .referenceScaled studies referenceMeanMgDl
    ⟨startMinutesAfterFirstBite, durationMinutes⟩
  return ⟨referenceMeanMgDl, delta, referenceMeanMgDl + delta⟩

private def decimal := CLI.IR.fmt

private def abs (value : Rat) : Rat := max value (-value)

private def scoredRow (kind study : String) (model : Model) (start duration : String)
    (observed predicted : Rat) : String :=
  s!"{kind},{study},{model.name},{start},{duration},{decimal observed},{decimal predicted}," ++
    decimal (abs (predicted - observed))

/-- Leave out each entire publication in turn. The timing-only comparison is
from the same lab as Li et al.'s no-walk trial, so exclude both Li papers
when checking the +60 vs +30 minute contrast. -/
def run : IO UInt32 := do
  IO.println "analysis,study,model,start_min_from_first_bite,duration_min,observed_delta_mg_dl,predicted_delta_mg_dl,mae_mg_dl"
  for model in models do
    let mut studyMAESum : Rat := 0
    for heldOut in studies do
      let training := studies.filter (·.name != heldOut.name)
      let mut absoluteError : Rat := 0
      for row in heldOut.contrasts do
        let y := fittedDelta model training row.reference row.walk
        absoluteError := absoluteError + abs (y - row.observed)
        IO.println (scoredRow "held_out_vs_inactive" heldOut.name model
          (toString row.walk.startMin) (toString row.walk.durationMin) row.observed y)
      studyMAESum := studyMAESum + absoluteError / (heldOut.contrasts.length : Rat)
    IO.println s!"study_weighted_summary,all,{model.name},,,,,{decimal (studyMAESum / (studies.length : Rat))}"
    -- Li et al., J South Med Univ, Table 4. Both timings had active walking.
    let training := studies.filter (·.name == "solomon2020")
    let ref := 7.8 * mgDlPerMmolL
    let earlier := fittedDelta model training ref ⟨30, 30⟩
    let later := fittedDelta model training ref ⟨60, 30⟩
    IO.println (scoredRow "held_out_60_vs_30" "li2018_timing" model "60" "30"
      ((7.6 - 7.8) * mgDlPerMmolL) (later - earlier))
  return 0

private def scenarioHelp : String :=
  "Usage: nutriform personal exercise MEAN_MG_DL START_MIN DURATION_MIN\n" ++
  "Use a matched no-walk 0–120 min CGM mean within 101.43–160.34 mg/dL. " ++
  "Start is 0–40 minutes from the first bite and duration is 20–30 minutes."

def scenario (args : List String) : IO UInt32 := do
  let [reference, start, duration] := args | do
    IO.eprintln scenarioHelp
    return 2
  let some prediction := do
    let mean ← CLI.parseRat reference
    let startMin ← start.toNat?
    let durationMin ← duration.toNat?
    predict mean startMin durationMin
    | do
      IO.eprintln scenarioHelp
      return 2
  IO.println "reference_mean_mg_dl,predicted_walk_mean_mg_dl,delta_mg_dl,start_min_from_first_bite,duration_min,model"
  IO.println s!"{decimal prediction.referenceMgDl},{decimal prediction.meanMgDl},{decimal prediction.deltaMgDl},{start},{duration},reference_scaled"
  IO.eprintln "The estimate transfers an average trial effect to your matched reference. All supported schedules share this estimate because including timing and duration increased held-out error."
  return 0

end NutriForm.Validation.ExerciseTiming
