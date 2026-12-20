module
public import NutriForm.Paths
public import NutriForm.Validation.SensorPanel

/-! Glucose-conditional longitudinal C-peptide and insulin changes. The
    oral concentration ratio and the intravenous dose response are distinct. -/
public section
namespace NutriForm.Validation.PancreasTransfer

open SensorPanel (number)

structure AssayChange where
  study : String
  person : Nat
  phase : String
  interval : String
  glucose : Float
  peptide : Float
  insulin : Float

/-- Change in the log concentration ratio. Concentration units cancel within
    each assay's visit pair. This has no absolute clearance units. -/
def AssayChange.ratio (r : AssayChange) : Float := r.peptide - r.insulin

private def positive (s : String) : Option Float := do
  let value ← number s
  guard (value > 0)
  return value

private def logChange (start finish : String) : Option Float := do
  let a ← positive start
  let b ← positive finish
  return (b / a).log

private def parseAssay (line : String) : Option AssayChange := do
  let [study, person, phase, interval, g₀, c₀, i₀, g₁, c₁, i₁] := line.splitOn "\t" | none
  let person ← person.toNat?
  let g ← logChange g₀ g₁
  let c ← logChange c₀ c₁
  let i ← logChange i₀ i₁
  return ⟨study, person, phase, interval, g, c, i⟩

private def average (rows : Array α) (value : α → Float) : Float :=
  rows.foldl (fun total r => total + value r) 0 / Float.ofNat rows.size

structure Gains where
  peptide : Float
  ratio : Float

/-- Fit through the origin. Equal study weights keep a larger training
    cohort from dominating either of the two slopes. -/
private def calibrate (source : Array AssayChange) : Gains := Id.run do
  let studies := (source.toList.map (·.study)).eraseDups
  let groups := studies.toArray.map fun s => source.filter (·.study == s)
  let moment := fun f => average groups (fun rows => average rows f)
  let gg := moment fun r => r.glucose^2
  if gg == 0 then return ⟨0, 0⟩
  let slope := fun (f : AssayChange → Float) => (moment fun r => r.glucose * f r) / gg
  return ⟨max 0 (slope (·.peptide)), slope (·.ratio)⟩

structure AssayPrediction where
  observed : AssayChange
  gains : Gains
  means : Gains

private def AssayPrediction.c (x : AssayPrediction) : Float :=
  x.gains.peptide * x.observed.glucose

private def AssayPrediction.r (x : AssayPrediction) : Float :=
  x.gains.ratio * x.observed.glucose

private def load (file header : String) (parse : String → Option α) : IO (Array α) := do
  let lines ← IO.FS.lines file
  unless lines[0]? == some header do
    throw <| IO.userError s!"Unexpected header in {file}"
  let mut rows := #[]
  for line in lines.drop 1 do
    let some r := parse line
      | throw <| IO.userError s!"Invalid input in {file}, row {rows.size + 2}"
    rows := rows.push r
  return rows

/-- Freeze both fasting slopes on the original four cohorts only. No
    outcomes or assignments from the new placebo trial enter calibration. -/
def sourceGains : IO (Option Gains) := do
  let rows ← load (← NutriForm.Paths.data "build/pancreas/assays.tsv")
    "study\tperson\tphase\tinterval\tglucose_start\tpeptide_start\tinsulin_start\tglucose_end\tpeptide_end\tinsulin_end" parseAssay
  let train := rows.filter fun r => r.phase == "fasting" && r.interval == "entry-first"
  let names := ["Bath","UPF","LCLF","Luukkonen"]
  unless train.size == 93 && train.all (fun r => names.contains r.study) &&
      names.all (fun s => train.any (·.study == s)) &&
      (train.map fun r => (r.study,r.person)).toList.eraseDups.length == train.size do return none
  return some (calibrate train)

private def statistics (rows : Array α) (observed : α → Float) (predict : α → Float) :
    Float × Float × Float × Float := Id.run do
  let error := fun row => predict row - observed row
  return (average rows observed, average rows (fun row => (error row).abs),
    (average rows fun row => (error row)^2).sqrt, average rows error)

private def scoreAssays (rows : Array AssayPrediction) (design train test phase interval : String) :
    Array String := Id.run do
  let peptide := fun (x : AssayPrediction) => x.observed.peptide
  let ratio := fun (x : AssayPrediction) => x.observed.ratio
  let insulin := fun (x : AssayPrediction) => x.observed.insulin
  let meanC := fun (x : AssayPrediction) => x.means.peptide
  let meanR := fun (x : AssayPrediction) => x.means.ratio
  let models : List (String × (AssayPrediction → Float) × List (String × (AssayPrediction → Float))) := [
    ("peptide", peptide, [("persistence", fun _ => 0), ("training-mean-change", meanC),
      ("glucose-response", AssayPrediction.c)]),
    ("peptide-to-insulin", ratio, [("persistence", fun _ => 0), ("training-mean-change", meanR),
      ("glucose-response", AssayPrediction.r)]),
    ("insulin", insulin, [("persistence", fun _ => 0),
      ("training-mean-change", fun x => meanC x - meanR x),
      ("predicted-peptide-fixed-ratio", AssayPrediction.c),
      ("predicted-peptide-predicted-ratio", fun x => x.c - x.r),
      ("observed-peptide-fixed-ratio", peptide),
      ("observed-peptide-predicted-ratio", fun x => peptide x - x.r)])]
  let mut lines := #[]
  for (outcome, observed, models) in models do
    for (model, predict) in models do
      let (mean, mae, rmse, bias) := statistics rows observed predict
      let gain := fun r => (observed r).abs - (predict r - observed r).abs
      let avgGain := average rows gain
      let se := ((average rows (fun r => (gain r - avgGain)^2)) /
        Float.ofNat (rows.size - 1)).sqrt
      lines := lines.push s!"{design},{train},{test},{phase},{interval},{outcome},{model},{rows.size},{mean},{mae},{rmse},{bias},{avgGain},{se}"
  return lines

private def trainingMeans (rows : Array AssayChange) : Gains :=
  let studies := (rows.toList.map (·.study)).eraseDups
  let groups := studies.toArray.map fun s => rows.filter (·.study == s)
  ⟨average groups (fun group => average group (·.peptide)),
    average groups (fun group => average group AssayChange.ratio)⟩

private def assayTables (rows : Array AssayChange) : Array String × Array String := Id.run do
  let studies := ["Bath", "UPF", "LCLF", "Luukkonen"]
  let intervals := ["entry-first", "entry-second", "first-second"]
  let baseline := rows.filter fun r => r.phase == "fasting" && r.interval == "entry-first"
  let mut scores := #["design,train,test,phase,interval,outcome,model,people,mean_observed_log_change,mae_log,rmse_log,bias_log,gain_vs_persistence,paired_se"]
  let mut gains := #["design,train,test,phase,training_interval,training_people_min,training_people_max,peptide_gain_min,peptide_gain_max,ratio_gain_min,ratio_gain_max"]
  for test in studies do
    let names := String.intercalate "+" (studies.filter (· != test))
    let source := baseline.filter (·.study != test)
    let f := calibrate source
    gains := gains.push s!"excluded-study,{names},{test},fasting,entry-first,{source.size},{source.size},{f.peptide},{f.peptide},{f.ratio},{f.ratio}"
    let means := trainingMeans source
    for interval in intervals do
      let target := rows.filter fun r => r.study == test && r.phase == "fasting" && r.interval == interval
      if target.isEmpty then continue
      scores := scores ++ scoreAssays (target.map fun r => ⟨r, f, means⟩)
        "excluded-study" names test "fasting" interval
  for phase in ["fasting", "meal-0-30", "meal-0-120"] do
    let pool := rows.filter fun r => r.study == "Bath" && r.phase == phase
    let source := pool.filter (·.interval == "entry-first")
    let train := fun person => source.filter (·.person != person)
    let leftOut := source.map fun r => calibrate (train r.person)
    let full := calibrate source
    let hasFull := pool.any fun r => r.interval != "entry-first" && !(source.any (·.person == r.person))
    let variants := if hasFull then leftOut.push full else leftOut
    let bounds := fun (f : Gains → Float) =>
      (variants.foldl (fun v g => min v (f g)) (1.0 / 0.0),
        variants.foldl (fun v g => max v (f g)) (-1.0 / 0.0))
    let (cLow, cHigh) := bounds (·.peptide)
    let (rLow, rHigh) := bounds (·.ratio)
    let least := source.size - 1
    let most := if hasFull then source.size else least
    gains := gains.push s!"held-out-person-and-visit,Bath,Bath,{phase},entry-first,{least},{most},{cLow},{cHigh},{rLow},{rHigh}"
    for interval in ["entry-second", "first-second"] do
      let target := pool.filter (·.interval == interval)
      let predictions := target.map fun r =>
        let other := train r.person
        (⟨r, calibrate other, trainingMeans other⟩ : AssayPrediction)
      scores := scores ++ scoreAssays predictions "held-out-person-and-visit" "Bath" "Bath" phase interval
  return (scores, gains)

structure ClampVisit where
  study : String
  person : Nat
  visit : String
  doseIncrement : Float
  low : Float
  high : Float

/-- Incremental insulin concentration per increment of exogenous infusion.
    Endogenous secretion can differ between stages, so this is a measured
    dose response under this protocol, not a pure clearance estimate. -/
def ClampVisit.gain (r : ClampVisit) : Float := (r.high - r.low) / r.doseIncrement

private def parseClamp (line : String) : Option ClampVisit := do
  let [study, person, visit, dose, low, high] := line.splitOn "\t" | none
  let person ← person.toNat?
  let dose ← positive dose
  let low ← positive low
  let high ← positive high
  guard (high > low)
  return ⟨study, person, visit, dose, low, high⟩

private def clampTable (visits : Array ClampVisit) : Array String := Id.run do
  let entry := visits.filter (·.visit == "entry")
  let mut lines := #["train,test,visit,model,people,source_entry_gain,mean_entry_gain,mean_visit_gain,mean_high_pmol_l,mae_pmol_l,rmse_pmol_l,bias_pmol_l"]
  for test in ["Maastricht", "Oxford"] do
    let train := if test == "Oxford" then "Maastricht" else "Oxford"
    let source := entry.filter (·.study == train)
    let prior := entry.filter (·.study == test)
    let meanGain := average source ClampVisit.gain
    let meanHigh := average source (·.high)
    for visit in ["second", "third"] do
      let target := visits.filter fun r => r.study == test && r.visit == visit
      if target.isEmpty then continue
      let rows := target.filterMap fun current => do
        let first ← prior.find? (·.person == current.person)
        return (first, current)
      let ownEntry := average rows (fun r => r.1.gain)
      let ownVisit := average rows (fun r => r.2.gain)
      let models : List (String × ((ClampVisit × ClampVisit) → Float)) := [
        ("other-study-high-mean", fun _ => meanHigh), ("carry-entry-high", fun (first, _) => first.high),
        ("other-study-dose-gain", fun (_, r) => r.low + meanGain * r.doseIncrement),
        ("carry-entry-dose-gain", fun (first, r) => r.low + first.gain * r.doseIncrement)]
      for (model, predict) in models do
        let (mean, mae, rmse, bias) := statistics rows (fun r => r.2.high) predict
        lines := lines.push s!"{train},{test},{visit},{model},{rows.size},{meanGain},{ownEntry},{ownVisit},{mean},{mae},{rmse},{bias}"
  return lines

structure OxfordStage where
  group : String
  stage : String
  peptide : Float
  secretion : Float
  insulin : Float
  clearance : Float
  inverseDoseGain : Float

private def parseOxfordStage (line : String) : Option OxfordStage := do
  let [group, _, stage, c₀, c₁, s₀, s₁, i₀, i₁, k₀, k₁, d₀, d₁] := line.splitOn "\t" | none
  let c ← logChange c₀ c₁
  let s ← logChange s₀ s₁
  let i ← logChange i₀ i₁
  let k ← logChange k₀ k₁
  let d ← logChange d₁ d₀
  return ⟨group, stage, c, s, i, k, d⟩

private def oxfordStages (rows : Array OxfordStage) : Array String := Id.run do
  let mut result := #["group,stage,people,mean_c_peptide_log_change,mean_isr_log_change,mean_insulin_log_change,mean_clearance_log_change,mean_ratio_log_change,persistence_mae_log,ratio_mae_log,inverse_dose_gain_mae_log"]
  for group in ["MASLD", "Ctrl"] do
    for stage in ["basal", "low", "high"] do
      let rs := rows.filter fun r => r.group == group && r.stage == stage
      let ratio := fun (r : OxfordStage) => r.peptide - r.insulin
      let mae := fun (f : OxfordStage → Float) => average rs (fun r => (f r - r.clearance).abs)
      result := result.push s!"{group},{stage},{rs.size},{average rs (·.peptide)},{average rs (·.secretion)},{average rs (·.insulin)},{average rs (·.clearance)},{average rs ratio},{mae (fun _ => 0)},{mae ratio},{mae (·.inverseDoseGain)}"
  return result

structure OxfordWeight where
  session : String
  stage : String
  linked : Bool
  secretion : Float
  insulin : Float

private def parseOxfordWeight (line : String) : Option OxfordWeight := do
  let [_, session, stage, linked, s₀, s₁, i₀, i₁] := line.splitOn "\t" | none
  guard (linked == "0" || linked == "1")
  let s ← logChange s₀ s₁
  let i ← logChange i₀ i₁
  return ⟨session, stage, linked == "1", s, i⟩

private def oxfordWeight (rows : Array OxfordWeight) : Array String := Id.run do
  let mut result := #["sample,session,stage,people,mean_isr_log_change,mean_insulin_log_change,mean_basal_apparent_clearance_log_change,insulin_persistence_mae_log,insulin_fixed_basal_clearance_mae_log"]
  for (sample, select) in [("all-figure-7", fun (_ : OxfordWeight) => true),
      ("linked-to-figure-5", (·.linked))] do
    for session in ["day", "night"] do
      for stage in ["basal", "low", "high"] do
        let rs := rows.filter fun r => r.session == session && r.stage == stage && select r
        let sr := average rs (·.secretion)
        let i := average rs (·.insulin)
        let mae := average rs (fun r => r.insulin.abs)
        let diff := if stage == "basal" then toString (sr - i) else ""
        let fixed := if stage == "basal" then
          toString (average rs (fun r => (r.secretion - r.insulin).abs)) else ""
        result := result.push s!"{sample},{session},{stage},{rs.size},{sr},{i},{diff},{mae},{fixed}"
  return result

def run : IO UInt32 := do
  let assays ← load (← NutriForm.Paths.data "build/pancreas/assays.tsv")
    "study\tperson\tphase\tinterval\tglucose_start\tpeptide_start\tinsulin_start\tglucose_end\tpeptide_end\tinsulin_end" parseAssay
  let clamps ← load (← NutriForm.Paths.data "build/pancreas/clamps.tsv")
    "study\tperson\tvisit\tdose_increment\tlow_insulin\thigh_insulin" parseClamp
  let stages ← load (← NutriForm.Paths.data "build/pancreas/oxford-stages.tsv")
    "group\tperson\tstage\tpeptide_day\tpeptide_night\tisr_day\tisr_night\tinsulin_day\tinsulin_night\tclearance_day\tclearance_night\tgain_day\tgain_night" parseOxfordStage
  let weight ← load (← NutriForm.Paths.data "build/pancreas/oxford-weight.tsv")
    "person\tsession\tstage\tlinked\tisr_before\tisr_after\tinsulin_before\tinsulin_after" parseOxfordWeight
  let assayKeys := assays.toList.map fun r => (r.study, r.person, r.phase, r.interval)
  let clampKeys := clamps.toList.map fun r => (r.study, r.person, r.visit)
  unless assays.size == 499 && clamps.size == 72 && stages.size == 72 && weight.size == 66 &&
      assayKeys.eraseDups.length == assays.size && clampKeys.eraseDups.length == clamps.size do
    throw <| IO.userError "Unexpected pancreas study counts or duplicate records"
  let (scores, gains) := assayTables assays
  let oral := "pancreas-assays.csv"
  let fit := "pancreas-gains.csv"
  let iv := "pancreas-clamps.csv"
  let reference := "pancreas-oxford-clearance.csv"
  let followup := "pancreas-oxford-weight-loss.csv"
  for (path, lines) in [(oral, scores), (fit, gains), (iv, clampTable clamps),
      (reference, oxfordStages stages), (followup, oxfordWeight weight)] do
    NutriForm.Paths.writeReport path (String.intercalate "\n" lines.toList ++ "\n")
  return 0

end NutriForm.Validation.PancreasTransfer
