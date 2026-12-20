module
public import NutriForm.Validation.Longitudinal
public import NutriForm.Validation.DiabetesLong
public import NutriForm.Validation.ResistanceLong
public import NutriForm.Validation.CardioLong

@[expose] public section
namespace CLI.IR.LongReport
open NutriForm.Validation Longitudinal

def usage := "nutriform ir validate longitudinal [resistance|diabetes|cardio|csv]"
def fmt6 := DiabetesLong.decimal 6

def specification (r : Result) : String :=
  if r.dense then "6 samples in test" else if r.quadratic then "quadratic AUC" else "matched grid"

def line (r : Result) : String :=
  let ns := s!"{r.training}/{r.testing}"
  let scores := [r.internal.1,r.internal.2,r.external.1,r.external.2].map fmt6
  String.intercalate " | " ([r.endpoint.label ++ " (" ++ specification r ++ ")",ns] ++ scores)

def csv (rs : List Result) : String :=
  let header := "endpoint,specification,loss,train_n,test_n,train_events,test_events,loo_auc,loo_plus_peak,test_constant,test_auc,test_plus_peak,paired_gain,paired_se,closer_n,omit_min_gain,omit_max_gain,peak_coefficient_per_10mgdl,hc3_se"
  let lines := rs.map fun r =>
    let counts := match r.events with
      | none => ["",""]
      | some (a,b) => [toString a,toString b]
    let metric := if r.endpoint == .diabetesRange then "Brier" else "MAE"
    let cells := [r.endpoint.label,specification r,metric,toString r.training,toString r.testing] ++ counts
    let scores := [r.internal.1,r.internal.2,r.meanForecastLoss,r.external.1,r.external.2,
      r.external.1-r.external.2,r.pairedSE,r.wins,r.minGain,r.maxGain,r.slope,r.hc3]
    String.intercalate "," (cells ++ scores.map (DiabetesLong.decimal 9))
  String.intercalate "\n" (header :: lines)

def direct (rs : List Result) : Option String := do
  let some r := rs.find? (fun row => row.endpoint == .resistance && !row.dense && !row.quadratic) | none
  let some event := rs.find? (·.endpoint == .diabetesRange) | none
  let (n,m) ← event.events
  return String.intercalate "\n" ([
    "Mitsuke kidney transplant cohort → excluded Godwin walking study. Different follow-up intervals.",
    "Both models use fasting glucose and 0–120 min glucose AUC, plus baseline resistance for that outcome.",
    "Outcome | train/test | leave-one-out AUC | + peak | external AUC | + peak"
    ] ++ rs.map line ++ [
    "Errors are MAE for continuous outcomes and Brier score for the glucose flag. Lower is better.",
    s!"Resistance is the fasting glucose × insulin product relative to the cohort's baseline mean.",
    s!"Peak slope per 10 mg/dL {fmt6 r.slope}, HC3 SE {fmt6 r.hc3}.",
    s!"External MAE reduction {fmt6 (r.external.1-r.external.2)}, paired SE {fmt6 r.pairedSE}, closer for {r.wins}/{r.testing}.",
    s!"Omitting one test loss at a time gives {fmt6 r.minGain} to {fmt6 r.maxGain}.",
    s!"Diabetes-range two-hour readings: {n} training, {m} excluded. A case-free test cannot establish discrimination.",
    "Spikes are sampled OGTT rises. The three-point grid can miss the actual peak."])

def main (args : List String) : IO UInt32 := do
  if ![[],["resistance"],["diabetes"],["cardio"],["csv"]].contains args then
    IO.eprintln usage
    return 2
  if args == ["cardio"] then
    IO.println CardioLong.summary
    return 0
  let some results := checks () | do
    IO.eprintln "Cannot fit the Mitsuke-to-Godwin longitudinal glucose comparison. Check matched OGTT measurements, paired follow-up endpoints and sufficient training variation."
    return 1
  if args == ["csv"] then
    IO.println (csv results)
    return 0
  let some report := direct results | do
    IO.eprintln "Cannot summarize the direct comparison of longitudinal glucose models."
    return 1
  IO.println report
  if args.isEmpty || args == ["resistance"] then IO.println ("\n" ++ ResistanceLong.summary)
  if args.isEmpty || args == ["diabetes"] then
    IO.println "\nSouthwestern Indigenous American mixed-meal cohort, 169 incident cases in 501 participants."
    IO.println "Peak glucose adjusted HR 1.28 per SD (1.03–1.61). The model omitted glucose AUC."
    IO.println DiabetesLong.summary
  if args.isEmpty then IO.println ("\n" ++ CardioLong.summary)
  return 0

end CLI.IR.LongReport
