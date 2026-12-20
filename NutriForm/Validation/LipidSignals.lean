module
public import NutriForm.Validation.VerifiedLinear
public import NutriForm.Paths
public import NutriForm.Validation.ProcessingCohort

/-! Paired human muscle biopsies and insulin resistance. The model tests two
monotone response terms using measured changes in muscle lipids. Pharmacological
activities and causal effects are not inferred from these observational fits. -/
@[expose] public section
namespace NutriForm.Validation.LipidSignals

inductive Study where
  | gancheva | misty
  deriving BEq, Inhabited

def Study.label : Study → String
  | .gancheva => "Gancheva2019"
  | .misty => "MISTY2024"

def Study.endpoint : Study → String
  | .gancheva => "inverse_clamp_M"
  | .misty => "HOMA2_IR"

structure Pair where
  study : Study
  person : Nat
  group : String
  week : Nat
  resistance : Float
  dag : Float
  ceramide : Float
  nefa : Float
  tag : Option Float
  pkc : Option Float
  downstream : Option Float
  nearZeroClamp : Bool
  deriving Inhabited

def header := "study\tparticipant_index\tgroup\tweek\tresistance_log_micro\tdag_log_micro" ++
  "\tcer_log_micro\tnefa_log_micro\ttag_log_micro\tpkc_log_micro\tdownstream_log_micro\tnear_zero_clamp_m"

def parseChange (str : String) : Option Float := do
  let value ← str.toInt?
  guard (value.natAbs ≤ 20000000)
  return value.toFloat / 1000000

def parseOptional (str : String) : Option (Option Float) :=
  if str.isEmpty then some none else some <$> parseChange str

def parse (line : String) : Option Pair := do
  let [s, id, group, w, y, d, c, f, t, p, a, near] := line.splitOn "\t" | none
  let study ← #[Study.gancheva, .misty].find? (·.label == s)
  let person ← id.toNat?
  let week ← w.toNat?
  let tag ← parseOptional t
  let pkc ← parseOptional p
  let downstream ← parseOptional a
  guard (near == "0" || (near == "1" && study == .gancheva))
  let valid : Bool := match study with
    | .gancheva => 0 < person && person ≤ 49 && group == "surgery" &&
        #[2, 12, 24, 52].contains week && tag.isNone
    | .misty => 0 < person && person ≤ 56 &&
        ((week == 4 && group == "detraining_athletes") || (week == 8 && group == "training_t2d")) && tag.isSome && pkc.isNone
  guard valid
  return ⟨study, person, group, week, ← parseChange y, ← parseChange d, ← parseChange c,
    ← parseChange f, tag, pkc, downstream, near == "1"⟩

/-- Nonnegative elasticities for the two measured lipid responses. This implies
a multiplicative change in resistance when both lipid pools change. -/
structure Signal where
  dagElasticity : Float
  ceramideElasticity : Float
  deriving Inhabited

def Signal.logResistance (signal : Signal) (logDagChange logCeramideChange : Float) : Float :=
  signal.dagElasticity * logDagChange + signal.ceramideElasticity * logCeramideChange

inductive Model where
  | unchanged | mean | nefa | dag | ceramide | lipids | nefaLipids | tag | tagLipids
  deriving BEq, Inhabited

def Model.label : Model → String
  | .unchanged => "no_change"
  | .mean => "training_mean"
  | .nefa => "NEFA"
  | .dag => "DAG"
  | .ceramide => "ceramide"
  | .lipids => "DAG_ceramide"
  | .nefaLipids => "NEFA_DAG_ceramide"
  | .tag => "muscle_TAG"
  | .tagLipids => "muscle_TAG_DAG_ceramide"

def Model.permitsDag (m : Model) : Bool :=
  #[Model.dag, .lipids, .nefaLipids, .tagLipids].contains m

def Model.permitsCeramide (m : Model) : Bool :=
  #[Model.ceramide, .lipids, .nefaLipids, .tagLipids].contains m

def Model.usesTag (m : Model) : Bool := m == .tag || m == .tagLipids

def Model.context (m : Model) (r : Pair) : Option (Array Float) :=
  if m.usesTag then (fun x => #[x]) <$> r.tag
  else if m == .nefa || m == .nefaLipids then some #[r.nefa]
  else some #[]

structure Fit where
  model : Model
  intercept : Float
  context : Array Float
  signal : Signal
  deriving Inhabited

def Fit.predict (fit : Fit) (r : Pair) : Option Float := do
  let x ← fit.model.context r
  let prediction := fit.intercept + (fit.context.zipWith (· * ·) x).sum +
    fit.signal.logResistance r.dag r.ceramide
  guard prediction.isFinite
  return prediction

def weights (pairs : Array Pair) : Array Float :=
  pairs.map fun r => 1.0 / (pairs.countP fun s => s.study == r.study && s.person == r.person).toFloat

def weightedMean (values weights : Array Float) : Float :=
  (values.zipWith (· * ·) weights).sum / weights.sum

def squared (x : Float) : Float := x * x

def penalty : Float := 0.1

def fitFace (model : Model) (training : Array Pair) (ws : Array Float)
    (activateDag activateCer : Bool) : Option (Fit × Float) := do
  let rows ← (training.zip ws).mapM fun (r, w) => do
    let x ← model.context r
    return VascularRisk.Row.mk
      (#[1] ++ x ++ (if activateDag then #[r.dag] else #[]) ++
        (if activateCer then #[r.ceramide] else #[])) r.resistance w
  let beta ← VerifiedLinear.fit rows (penalty * rows.size.toFloat)
  let start := 1 + (← model.context training[0]!).size
  let d := if activateDag then beta[start]! else 0
  let c := if activateCer then beta[beta.size - 1]! else 0
  guard (d ≥ 0 && c ≥ 0)
  let fit : Fit := ⟨model, beta[0]!, beta.extract 1 start, ⟨d, c⟩⟩
  let predictions ← training.mapM fit.predict
  let errors := predictions.zipWith (fun p r => squared (p - r.resistance)) training
  let loss := weightedMean errors ws + penalty * (beta.extract 1 beta.size |>.map squared).sum
  return (fit, loss)

/-- Search the four possible sets of active lipid slopes. Each active set has
a weighted ridge solution and inactive slopes equal zero. Case weights give
the same total weight to each participant regardless of repeat count. -/
def calibrate (model : Model) (training : Array Pair) : Option Fit := do
  guard (!training.isEmpty && training.all (·.study == training[0]!.study))
  if model == .unchanged then return ⟨model, 0, #[], ⟨0, 0⟩⟩
  let ws := weights training
  let mut best ← fitFace model training ws false false
  for (useD, useC) in #[(true, false), (false, true), (true, true)] do
    if (!useD || model.permitsDag) && (!useC || model.permitsCeramide) then
      if let some fit := fitFace model training ws useD useC then
        if fit.2 < best.2 then best := fit
  return best.1

def people (data : Array Pair) : Nat := (data.map (·.person)).toList.eraseDups.length

def Model.common : Array Model :=
  #[.unchanged, .mean, .nefa, .dag, .ceramide, .lipids, .nefaLipids]

def fullCalibrations (study : Study) : Array Model :=
  Model.common ++ if study == .misty then #[.tag, .tagLipids] else #[]

def participantHeldOut (model : Model) (pairs : Array Pair) : Option (Array Float) :=
  pairs.mapM fun r => do
    let fit ← calibrate model (pairs.filter (·.person != r.person))
    fit.predict r

def checked {α : Type} (value : Option α) (message : String) : IO α :=
  match value with
  | some x => pure x
  | none => throw (IO.userError message)

def analysisHeader := "analysis,training_study,test_study,test_endpoint,training_people,test_people," ++
  "test_pairs,model,mae_log_resistance,rmse_log_resistance,bias_log_resistance," ++
  "intercept,dag_elasticity,ceramide_elasticity,context_elasticity"

def analysisRow (analysis : String) (train test : Array Pair) (fit : Fit)
    (predictions : Array Float) : String :=
  let ws := weights test
  let errors := predictions.zipWith (fun p r => p - r.resistance) test
  let mae := weightedMean (errors.map Float.abs) ws
  let rmse := (weightedMean (errors.map squared) ws).sqrt
  let bias := weightedMean errors ws
  let bs := if analysis == "held_out_participant" then "NA,NA,NA,NA"
    else s!"{fit.intercept},{fit.signal.dagElasticity},{fit.signal.ceramideElasticity}," ++
      (fit.context[0]?.map toString).getD "NA"
  let nTrain := people train - (if analysis == "held_out_participant" then 1 else 0)
  s!"{analysis},{train[0]!.study.label},{test[0]!.study.label},{test[0]!.study.endpoint}," ++
    s!"{nTrain},{people test},{test.size},{fit.model.label},{mae},{rmse},{bias},{bs}"

def reportWithin (pairs : Array Pair) : IO (Array String) := do
  let mut report := #[]
  for model in fullCalibrations pairs[0]!.study do
    let fit ← checked (calibrate model pairs) s!"Lipid model failed for {model.label}"
    let training ← checked (pairs.mapM fit.predict) s!"Fit diagnostics failed for {model.label}"
    let validation ← checked (participantHeldOut model pairs) s!"Participant fold failed for {model.label}"
    report := report.push (analysisRow "calibration" pairs pairs fit training)
    report := report.push (analysisRow "held_out_participant" pairs pairs fit validation)
  return report

def reportBetween (train test : Array Pair) : IO (Array String) := do
  unless train[0]!.study != test[0]!.study do
    throw (IO.userError "Lipid transfer requires disjoint source and target studies")
  Model.common.mapM fun model => do
    let fit ← checked (calibrate model train) s!"Source-only lipid fit failed: {model.label}"
    let testPrediction ← checked (test.mapM fit.predict) s!"Lipid study holdout failed: {model.label}"
    return analysisRow "held_out_study_assay_endpoint_transfer" train test fit testPrediction

/-- Dubé et al. 2011 Tables 2–3 and Abstract, rounded study-arm mean percentage
changes from 16 weeks of diet-induced weight loss or aerobic exercise. The
calibration studies did not contain these arms. -/
structure Aggregate where
  arm : String
  dSpeciesPercent : Float
  cSpeciesPercent : Float
  dTotalPercent : Float
  cTotalPercent : Float
  rdPercent : Float

def dube : Array Aggregate :=
  #[⟨"diet_weight_loss", -22.8, 20.8, -12.4, 1.6, 20.6⟩,
    ⟨"aerobic_exercise", -64.1, -45.1, -40.9, -36.1, 19.2⟩]

def logPercentChange (percent : Float) : Float := (1 + percent / 100).log

def reportDube (train : Array Pair) : IO (Array String) := do
  let study := train[0]!.study
  let models := #[Model.unchanged, .mean, .dag, .ceramide, .lipids]
  let mut rows := #[]
  for model in models do
    let fit ← checked (calibrate model train) s!"Dubé source-only fit failed: {model.label}"
    for data in dube do
      let (dag, cer, assay) := if study == .gancheva then
          (data.dSpeciesPercent, data.cSpeciesPercent, "whole_muscle_species")
        else (data.dTotalPercent, data.cTotalPercent, "whole_muscle_totals")
      let observed := -(logPercentChange data.rdPercent)
      let predicted := fit.intercept + fit.signal.logResistance (logPercentChange dag) (logPercentChange cer)
      rows := rows.push (s!"{study.label},{study.endpoint},Dube2011,{data.arm},clamp_Rd,8,{assay}," ++
        s!"{model.label},{dag},{cer},{data.rdPercent},{observed},{predicted},{(predicted-observed).abs}")
  return rows

def reportTrajectories (train : Array Pair) : IO (Array String) := do
  let model := Model.nefaLipids
  let test ← checked (participantHeldOut model train) "Lipid trajectory fold failed"
  let mut rows := #[]
  let timePoints := (train.toList.map fun r => (r.group, r.week)).eraseDups
  for (group, week) in timePoints.mergeSort (fun a b => a.2 ≤ b.2) do
    let subset := (train.zip test).filter fun (r, _) => r.group == group && r.week == week
    let data := subset.map Prod.fst
    let mean := fun f => weightedMean (data.map f) (weights data)
    let observed := mean Pair.resistance
    let predicted := weightedMean (subset.map Prod.snd) (weights data)
    rows := rows.push (s!"{train[0]!.study.label},{train[0]!.study.endpoint},{group},{week}," ++
      s!"{people data},{model.label},{mean Pair.dag},{mean Pair.ceramide},{mean Pair.nefa},{observed},{predicted}")
  return rows

def signalingRow (name : String) (x : Pair → Float) (y : Pair → Option Float)
    (data : Array Pair) : String :=
  let subset := data.filterMap fun r => (fun observed => (r, observed)) <$> y r
  let rs := subset.map Prod.fst
  let ws := weights rs
  let xs := rs.map x
  let ys := subset.map Prod.snd
  let dx := xs.map (· - weightedMean xs ws)
  let dy := ys.map (· - weightedMean ys ws)
  let norm := (weightedMean (dx.map squared) ws * weightedMean (dy.map squared) ws).sqrt
  let correlation := if norm > 0 then toString (weightedMean (dx.zipWith (· * ·) dy) ws / norm)
    else "NA"
  s!"{data[0]!.study.label},{name},{people rs},{rs.size},{correlation}"

def writeReport (path header : String) (rows : Array String) : IO Unit :=
  NutriForm.Paths.writeReport path (String.intercalate "\n" (header :: rows.toList) ++ "\n")

def withSample (sample : String) (rows : Array String) : Array String :=
  rows.map (sample ++ "," ++ ·)

def run : IO UInt32 := do
  let lines ← IO.FS.lines (← NutriForm.Paths.data "build/lipid-signals/pairs.tsv")
  unless lines[0]? == some header do
    throw (IO.userError "Invalid lipid signal TSV header")
  let records ← (lines.extract 1 lines.size).mapIdxM fun k line =>
    checked (parse line) s!"Invalid lipid signal record at TSV line {k+2}"
  let a := records.filter (·.study == .gancheva)
  let b := records.filter (·.study == .misty)
  let sensitivity := a.filter (!·.nearZeroClamp)
  let keys := records.map fun r => (r.study.label, r.person, r.week)
  unless a.size == 25 && people a == 7 && b.size == 20 && people b == 20 &&
      sensitivity.size == 21 && people sensitivity == 6 &&
      keys.toList.eraseDups.length == records.size do
    throw (IO.userError "Unexpected lipid signal study coverage")
  let fits := (← reportWithin a) ++ (← reportWithin b) ++ (← reportBetween a b) ++ (← reportBetween b a)
  let external := (← reportDube a) ++ (← reportDube b)
  let trajectory := (← reportTrajectories a) ++ (← reportTrajectories b)
  let sample := "clamp_M_above_0.01"
  let trimmedFits := (← reportWithin sensitivity) ++ (← reportBetween sensitivity b) ++ (← reportBetween b sensitivity)
  let trimmedExternal ← reportDube sensitivity
  let trimmedTrajectory ← reportTrajectories sensitivity
  writeReport "lipid-signals.csv" ("sample," ++ analysisHeader)
    (withSample "all" fits ++ withSample sample trimmedFits)
  writeReport "lipid-signals-dube.csv"
    ("sample,training_study,training_endpoint,held_out_study,arm,held_out_endpoint,arm_n,assay,model," ++
      "DAG_pct_change,ceramide_pct_change,clamp_Rd_pct_change,observed_log_resistance," ++
      "predicted_log_resistance,abs_error") (withSample "all" external ++ withSample sample trimmedExternal)
  writeReport "lipid-signals-trajectories.csv"
    ("sample,study,endpoint,group,week,people,held_out_participant_model,mean_log_DAG_change," ++
      "mean_log_ceramide_change,mean_log_NEFA_change,mean_observed_log_resistance,mean_predicted_log_resistance")
    (withSample "all" trajectory ++ withSample sample trimmedTrajectory)
  writeReport "lipid-signals-markers.csv" "study,marker_comparison,people,pairs,weighted_pearson"
    #[signalingRow "DAG_vs_PKCtheta_membrane_over_cytosol" Pair.dag Pair.pkc a,
      signalingRow "ceramide_vs_pJNK_over_tJNK" Pair.ceramide Pair.downstream a,
      signalingRow "ceramide_vs_pAKT_over_total_AKT" Pair.ceramide Pair.downstream b]
  IO.println s!"Lipid signals completed over {records.size} paired comparisons from {people a + people b} participants."
  return 0

end NutriForm.Validation.LipidSignals
