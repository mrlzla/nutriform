module
public import NutriForm.Validation.VerifiedLinear
public import NutriForm.Paths
public import NutriForm.Validation.ClampTransfer

/-! Transfers for paired hepatic and intramyocellular lipid and resistance measures.
Fasting HOMA1, HOMA2, tracer suppression, basal tracer flux, and clamp Si remain
separate. Baseline forecasts use entry values. Co-change uses the final scan. -/
@[expose] public section
namespace NutriForm.Validation.EctopicTransfer
open ClampTransfer (mean spearman)

inductive Endpoint where
  | liverHoma | liverSuppression | liverSi | liverBasalEgp | muscleHoma | muscleSatHoma
  deriving BEq, Inhabited

def Endpoint.label : Endpoint → String
  | .liverHoma => "liver_homa1"
  | .liverSuppression => "liver_egp_suppression"
  | .liverSi => "liver_clamp_si"
  | .liverBasalEgp => "liver_basal_egp"
  | .muscleHoma => "muscle_homa2"
  | .muscleSatHoma => "muscle_saturation_homa2"

def endpoints : Array Endpoint :=
  #[.liverHoma, .liverSuppression, .liverSi, .liverBasalEgp, .muscleHoma, .muscleSatHoma]

def Endpoint.raw : Endpoint → Bool
  | .liverSuppression | .liverSi => true
  | _ => false

def Endpoint.unit : Endpoint → String
  | .liverSuppression => "pp_decrease"
  | .liverSi => "published_Si_decrease"
  | .liverBasalEgp => "log_ratio_of_basal_EGP"
  | _ => "log_ratio_of_HOMA"

structure Record where
  study : String
  arm : String
  endpoint : Endpoint
  pairNumber : Nat
  lipidBefore : Float
  lipidAfter : Float
  responseBefore : Float
  responseAfter : Float
  deriving Inhabited

def header := "study\tarm\tendpoint\tpair_number\tfat_before_nano\tfat_after_nano\t" ++
  "response_before_nano\tresponse_after_nano"

def parse (line : String) : Option Record := do
  let [study, arm, name, link, x0, x1, y0, y1] := line.splitOn "\t" | none
  let endpoint ← endpoints.find? (·.label == name)
  let validStudy : Bool := match study with
    | "Hall2019" => endpoint == .liverHoma && (arm == "PROC" || arm == "UNPROC")
    | "Hall2021" => endpoint == .liverHoma && (arm == "LC" || arm == "LF")
    | "Remie2021" => arm == "cold" && #[Endpoint.liverHoma, .liverSuppression, .liverSi].contains endpoint
    | "Luukkonen2020" => arm == "ketogenic" && #[Endpoint.liverHoma, .liverBasalEgp].contains endpoint
    | "Mezincescu2024" => (arm == "athlete_deconditioning" || arm == "diabetes_training") &&
        #[Endpoint.muscleHoma, .muscleSatHoma].contains endpoint
    | _ => false
  guard validStudy
  let pairNumber ← link.toNat?
  guard (if study == "Remie2021" || study == "Luukkonen2020" then pairNumber > 0 else pairNumber == 0)
  let x ← [x0, x1, y0, y1].mapM fun value => do
    let n ← value.toInt?
    return n.toFloat / 1000000000
  let [lipidBefore, lipidAfter, responseBefore, responseAfter] := x | none
  guard (x.all Float.isFinite && lipidBefore > 0 && lipidAfter > 0 &&
    (endpoint.raw || responseBefore > 0 && responseAfter > 0))
  return ⟨study, arm, endpoint, pairNumber, lipidBefore, lipidAfter, responseBefore, responseAfter⟩

def Record.lipidChange (r : Record) : Float := (r.lipidAfter/r.lipidBefore).log

def Record.responseChange (r : Record) : Float :=
  if r.endpoint.raw then r.responseBefore-r.responseAfter
  else (r.responseAfter/r.responseBefore).log

inductive Model where
  | zero | source | baseline | baselineLipid | lipidChange | baselineAndChange
  deriving Inhabited

def Model.label : Model → String
  | .zero => "no_change"
  | .source => "source_mean_change"
  | .baseline => "entry_homa"
  | .baselineLipid => "entry_homa_and_lipid"
  | .lipidChange => "observed_lipid_change"
  | .baselineAndChange => "entry_homa_and_lipid_plus_observed_lipid_change"

def Model.timing : Model → String
  | .lipidChange | .baselineAndChange => "cochange"
  | _ => "baseline_forecast"

def Model.features (m : Model) (r : Record) : Array Float :=
  match m with
  | .zero | .source => #[1]
  | .baseline => #[1, r.responseBefore.log]
  | .baselineLipid => #[1, r.responseBefore.log, r.lipidBefore.log]
  | .lipidChange => #[1, r.lipidChange]
  | .baselineAndChange => #[1, r.responseBefore.log, r.lipidBefore.log, r.lipidChange]

/-- The ridge parameter is fixed at 1 on log scales. A source study contributes
unit total weight, even when its number of available individuals differs. -/
def predict (m : Model) (train test : Array Record) : Option (Array Float) := do
  if let .zero := m then return Array.replicate test.size 0
  let rows := train.map fun r =>
    let n := train.countP (·.study == r.study)
    VascularRisk.Row.mk (m.features r) r.responseChange (1/n.toFloat)
  let beta ← VerifiedLinear.fit rows 1
  test.mapM fun r => do
    let prediction := (beta.zipWith (· * ·) (m.features r)).sum
    guard prediction.isFinite
    return prediction

def standardError (x : Array Float) : Float :=
  let center := mean x
  let variance := (x.map fun v => (v-center)*(v-center)).sum / (x.size-1).toFloat
  (variance/x.size.toFloat).sqrt

def loss (prediction observed : Array Float) : Array Float :=
  prediction.zipWith (fun p y => (p-y).abs) observed

def formatMetric : Option Float → String := fun x => (x.map toString).getD "NA"

def studyLabels (rows : Array Record) : String :=
  String.intercalate "+" ((rows.toList.map (·.study)).eraseDups)

def transfer (variant split target : String) (train test : Array Record) : IO (Array String) := do
  let failure := IO.userError s!"Invalid ectopic transfer split {target}"
  let some r := test[0]? | throw failure
  let sameEndpoint := fun s : Record => s.endpoint == r.endpoint && !s.endpoint.raw
  unless !train.isEmpty && test.size ≥ 2 && train.all sameEndpoint && test.all sameEndpoint do
    throw failure
  if split == "study" then
    unless test.all (·.study == target) && !train.any (·.study == target) do throw failure
  else
    unless studyLabels train == studyLabels test && test.all (·.arm == target) &&
        !train.any (·.arm == target) do throw failure
  let observed := test.map Record.responseChange
  let noChange := loss (Array.replicate test.size 0) observed
  let some base := predict .baseline train test | throw failure
  let some baseLipid := predict .baselineLipid train test | throw failure
  let mut result := #[]
  for model in #[Model.zero, .source, .baseline, .baselineLipid, .lipidChange, .baselineAndChange] do
    let some predictions := predict model train test | throw failure
    let errors := loss predictions observed
    let gainZero := noChange.zipWith (· - ·) errors
    let comparison := match model with
      | .baselineLipid => some ("entry_homa", base)
      | .baselineAndChange => some ("entry_homa_and_lipid", baseLipid)
      | _ => none
    let incremental := match comparison with
      | some (name, ref) =>
        let gains := (loss ref observed).zipWith (· - ·) errors
        s!"{name},{mean gains},{standardError gains}"
      | none => "NA,NA,NA"
    let rmse := (mean (errors.map fun e => e*e)).sqrt
    let bias := mean predictions-mean observed
    result := result.push s!"{variant},{r.endpoint.label},{split},{studyLabels train},{target},\
      {train.size},{test.size},{model.timing},{model.label},{mean errors},{rmse},{bias},\
      {formatMetric (spearman predictions observed)},{mean gainZero},{standardError gainZero},{incremental}"
  return result

/-- Use fasting HOMA scores to rank independently measured tracer and clamp
changes in the excluded study. Spearman correlation needs no scale conversion. -/
def directRanking (liver records : Array Record) : IO (Array String) := do
  let mut out := #["training_studies,held_out,endpoint,training_n,test_n,timing,score,spearman_direct_change"]
  for endpoint in #[Endpoint.liverSuppression, .liverSi, .liverBasalEgp] do
    let direct := records.filter (·.endpoint == endpoint)
    let (study, n) := if endpoint == .liverBasalEgp then ("Luukkonen2020", 8)
      else ("Remie2021", if endpoint == .liverSi then 7 else 8)
    let failure := IO.userError s!"Unexpected pairs for {endpoint.label}"
    let train := liver.filter (·.study != study)
    unless direct.size == n && direct.all (·.study == study) &&
        (direct.toList.map (·.pairNumber)).eraseDups.length == n do throw failure
    let test ← direct.mapM fun r => do
      let linkedRows := liver.filter fun f => f.study == study && f.pairNumber == r.pairNumber
      let some linked := linkedRows[0]? | throw failure
      unless linkedRows.size == 1 && linked.lipidBefore == r.lipidBefore && linked.lipidAfter == r.lipidAfter do
        throw failure
      return linked
    let observed := direct.map Record.responseChange
    let foldFields := s!"{studyLabels train},{study},{endpoint.label},{train.size},{test.size}"
    for model in #[Model.baseline, .baselineLipid, .lipidChange, .baselineAndChange] do
      let some p := predict model train test | throw failure
      out := out.push s!"{foldFields},{model.timing},{model.label},{formatMetric (spearman p observed)}"
    let fasting := test.map Record.responseChange
    out := out.push s!"{foldFields},cochange,observed_homa_change,{formatMetric (spearman fasting observed)}"
  return out

def summary (group : String) (rows : Array Record) : String :=
  let r := rows[0]!
  let x := rows.map Record.lipidChange
  let y := rows.map Record.responseChange
  let dx := mean x
  let dy := mean y
  s!"{r.study},{group},{r.endpoint.label},{r.endpoint.unit},{rows.size},{mean (rows.map (·.lipidBefore))},\
    {mean (rows.map (·.lipidAfter))},{dx},{mean (rows.map (·.responseBefore))},\
    {mean (rows.map (·.responseAfter))},{dy},{standardError y},{formatMetric (spearman x y)}"

def liverStudies := #["Hall2019", "Hall2021", "Remie2021", "Luukkonen2020"]
def muscleArms := #["athlete_deconditioning", "diabetes_training"]

def run : IO UInt32 := do
  let lines ← IO.FS.lines (← NutriForm.Paths.data "build/ectopic/paired.tsv")
  unless lines[0]? == some header do throw (IO.userError "Invalid ectopic TSV header")
  let records ← (lines.extract 1 lines.size).mapIdxM fun k line => do
    let some r := parse line | throw (IO.userError s!"Invalid ectopic record at TSV line {k+2}")
    return r
  let liver := records.filter (·.endpoint == .liverHoma)
  unless (liverStudies.map fun name => liver.countP (·.study == name)) == #[12,12,8,8] do
    throw (IO.userError "Unexpected liver HOMA coverage")
  let mut results := #["analysis,endpoint,split,training_studies,held_out,training_n,test_n,timing,model,\
    mae,rmse,bias,spearman,mae_gain_vs_no_change,paired_se_vs_no_change,incremental_reference,\
    incremental_mae_gain,incremental_paired_se"]
  for (variant, eligible) in #[("all_sources", liverStudies),
      ("confirmed_ids", liverStudies.filter (· != "Luukkonen2020"))] do
    for target in eligible do
      let train := liver.filter fun r => eligible.contains r.study && r.study != target
      let test := liver.filter (·.study == target)
      results := results ++ (← transfer variant "study" target train test)
  for endpoint in #[Endpoint.muscleHoma, .muscleSatHoma] do
    let rows := records.filter (·.endpoint == endpoint)
    unless rows.size == 43 do throw (IO.userError "Unexpected paired MISTY coverage")
    for target in muscleArms do
      results := results ++ (← transfer "misty_arms" "intervention_arm" target
        (rows.filter (·.arm != target)) (rows.filter (·.arm == target)))
  let mut summaries := #["study,group,endpoint,response_change_unit,n,mean_lipid_before,mean_lipid_after,\
    mean_log_lipid_change,mean_response_before,mean_response_after,mean_response_change,\
    se_response_change,spearman_lipid_change_response_change"]
  for endpoint in endpoints do
    let rows := records.filter (·.endpoint == endpoint)
    if #[Endpoint.muscleHoma, .muscleSatHoma].contains endpoint then
      for arm in muscleArms do
        summaries := summaries.push (summary arm (rows.filter (·.arm == arm)))
    else
      for study in liverStudies do
        let eligible := rows.filter (·.study == study)
        unless eligible.isEmpty do
          summaries := summaries.push (summary "all" eligible)
  let direct ← directRanking liver records
  NutriForm.Paths.writeReport "ectopic-direct-rank.csv" (String.intercalate "\n" direct.toList ++ "\n")
  NutriForm.Paths.writeReport "ectopic-transfer.csv" (String.intercalate "\n" results.toList ++ "\n")
  NutriForm.Paths.writeReport "ectopic-paired.csv" (String.intercalate "\n" summaries.toList ++ "\n")
  IO.println s!"Ectopic transfer completed over {liver.size} liver HOMA pairs and 43 MISTY pairs."
  return 0

#guard (parse "Hall2019\tcold\tliver_homa1\t0\t1\t2\t3\t4").isNone
#guard (parse "Remie2021\tcold\tliver_clamp_si\t1\t1000000000\t2000000000\t10000000\t-10000000").isSome

end NutriForm.Validation.EctopicTransfer
