module
public import NutriForm.Validation.Sensitivity
public import NutriForm.Paths
public import NutriForm.Validation.SensorPanel
public import NutriForm.Validation.StudyRegistry
meta import NutriForm.Validation.StudyRegistry

/-! Glucose-conditional longitudinal C-peptide and insulin changes. The
    oral concentration ratio and the intravenous dose response are distinct. -/
public section
namespace NutriForm.Validation.PancreasTransfer

open SensorPanel (number)

private structure AssayGroup where
  study : String
  phase : String
  interval : String
  people : Nat
  frozenSource : Bool
  personHoldout : Bool

private def AssayGroup.key (a : AssayGroup) := (a.study,a.phase,a.interval)

private def assayRegistry : Except String (List AssayGroup) := do
  let name := "pancreas-assays.tsv"
  let groups ← StudyRegistry.read name (include_str "../../data/curated/studies/pancreas-assays.tsv")
    ["study","phase","interval","people","frozen_source","person_holdout"] fun fields => do
      let [s,p,i,n,f,h] := fields | none
      let people ← n.toNat?
      let source ← StudyRegistry.flag f
      let held ← StudyRegistry.flag h
      guard (StudyRegistry.token s && StudyRegistry.token p && people ≥ 2 &&
        ["entry-first","entry-second","first-second"].contains i &&
        (!source || (p == "fasting" && i == "entry-first")))
      return ⟨s,p,i,people,source,held⟩
  let frozen := groups.filter (·.frozenSource)
  unless StudyRegistry.unique groups AssayGroup.key && frozen.length ≥ 2 do
    throw s!"{name}: duplicate assay group or fewer than two frozen training cohorts"
  for a in groups do
    let base := fun (b : AssayGroup) => b.study == a.study && b.phase == a.phase && b.interval == "entry-first"
    unless groups.any (fun b => base b && b.personHoldout == a.personHoldout) &&
        (a.personHoldout || (a.phase == "fasting" && frozen.any (·.study == a.study))) do
      throw s!"{name}: invalid calibration group for {a.study} {a.phase}"
    if a.personHoldout && a.interval == "entry-first" then
      unless a.people ≥ 3 && groups.any (fun b => b.study == a.study && b.phase == a.phase &&
          b.interval != a.interval) do
        throw s!"{name}: missing training or later visits for {a.study} {a.phase}"
  return groups

private structure ClampGroup where
  study : String
  visit : String
  people : Nat
  doseIncrement : Nat

private def ClampGroup.key (a : ClampGroup) := (a.study,a.visit)

private def clampRegistry : Except String (List ClampGroup) := do
  let name := "pancreas-clamps.tsv"
  let groups ← StudyRegistry.read name (include_str "../../data/curated/studies/pancreas-clamps.tsv")
    ["study","visit","people","dose_increment"] fun fields => do
      let [s,v,n,d] := fields | none
      let [people,dose] ← [n,d].mapM String.toNat? | none
      guard (StudyRegistry.token s && ["entry","second","third"].contains v && people > 0 && dose > 0)
      return ⟨s,v,people,dose⟩
  let entries := groups.filter (·.visit == "entry")
  unless StudyRegistry.unique groups ClampGroup.key && entries.length == 2 do
    throw s!"{name}: duplicate visit or missing entry cohort"
  for a in groups do
    unless entries.any (fun b => b.study == a.study && b.people ≥ a.people &&
        b.doseIncrement == a.doseIncrement) do
      throw s!"{name}: invalid entry cohort or dose for {a.study} {a.visit}"
  for a in entries do
    unless groups.any (fun b => b.study == a.study && b.visit != "entry") do
      throw s!"{name}: missing follow-up for {a.study}"
  return groups

private structure OxfordGroup where
  panel : String
  group : String
  session : String
  stage : String
  people : Nat
  linked : Nat

private def OxfordGroup.key (a : OxfordGroup) := (a.panel,a.group,a.session,a.stage)

private def oxfordRegistry : Except String (List OxfordGroup) := do
  let name := "pancreas-oxford.tsv"
  let groups ← StudyRegistry.read name (include_str "../../data/curated/studies/pancreas-oxford.tsv")
    ["panel","group","session","stage","people","linked_people"] fun fields => do
      let [p,g,s,t,n,l] := fields | none
      let [people,linked] ← [n,l].mapM String.toNat? | none
      guard (StudyRegistry.token g && ["basal","low","high"].contains t && people > 0)
      guard ((p == "reference" && s == "paired" && linked == 0) ||
        (p == "weight" && ["day","night"].contains s && linked > 0 && linked ≤ people))
      return ⟨p,g,s,t,people,linked⟩
  let reference := groups.filter (·.panel == "reference")
  let weight := groups.filter (·.panel == "weight")
  unless StudyRegistry.unique groups OxfordGroup.key && !reference.isEmpty &&
      (weight.map (·.group)).eraseDups.length == 1 do
    throw s!"{name}: duplicate group, missing reference or ambiguous follow-up cohort"
  for a in weight do
    unless reference.any (fun b => b.group == a.group && b.stage == a.stage) do
      throw s!"{name}: missing reference for {a.group} {a.stage}"
  return groups

#guard assayRegistry.isOk
#guard clampRegistry.isOk
#guard oxfordRegistry.isOk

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
  let change := (b / a).log
  guard change.isFinite
  return change

private def parseAssay (line : String) : Option AssayChange := do
  let [study, person, phase, interval, g₀, c₀, i₀, g₁, c₁, i₁] := line.splitOn "\t" | none
  let person ← person.toNat?
  guard (person > 0)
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
def numericalGains (source : Array AssayChange) : Gains := Id.run do
  let studies := (source.toList.map (·.study)).eraseDups
  let groups := studies.toArray.map fun s => source.filter (·.study == s)
  let moment := fun f => average groups (fun rows => average rows f)
  let gg := moment fun r => r.glucose^2
  if gg == 0 then return ⟨0, 0⟩
  let slope := fun (f : AssayChange → Float) => (moment fun r => r.glucose * f r) / gg
  return ⟨max 0 (slope (·.peptide)), slope (·.ratio)⟩

structure Moments where
  gg : Rat
  gc : Rat
  gr : Rat

/-- All studies receive the same total weight. The common division by
    the number of studies cancels between numerator and denominator. -/
@[expose] def moments (source : Array AssayChange) : Option Moments := do
  let studies := (source.toList.map (·.study)).eraseDups
  let groups ← studies.mapM fun name => do
    let rows ← (source.filter (·.study == name)).toList.mapM fun r => do
      let g ← Sensitivity.binary64 r.glucose
      let c ← Sensitivity.binary64 r.peptide
      let i ← Sensitivity.binary64 r.insulin
      return Moments.mk (g*g) (g*c) (g*(c-i))
    guard (!rows.isEmpty)
    let avg := fun f => (rows.map f).sum / (rows.length : Rat)
    return Moments.mk (avg Moments.gg) (avg Moments.gc) (avg Moments.gr)
  return ⟨(groups.map Moments.gg).sum,(groups.map Moments.gc).sum,(groups.map Moments.gr).sum⟩

/-- Accept the original two slopes only after checking them against
    the exact through-origin fits on the decoded log measurements. -/
@[expose] def calibrate (source : Array AssayChange) : Option Gains := do
  let m ← moments source
  guard (m.gg > 0)
  let f := numericalGains source
  let a ← Sensitivity.binary64 f.peptide
  let b ← Sensitivity.binary64 f.ratio
  let u := max 0 (m.gc / m.gg)
  let v := m.gr / m.gg
  guard (0 ≤ a ∧ -1/100000000 ≤ a-u ∧ a-u ≤ 1/100000000 ∧
    -1/100000000 ≤ b-v ∧ b-v ≤ 1/100000000)
  return f

structure AssayPrediction where
  observed : AssayChange
  gains : Gains
  means : Gains

private def AssayPrediction.c (x : AssayPrediction) : Float :=
  x.gains.peptide * x.observed.glucose

private def AssayPrediction.r (x : AssayPrediction) : Float :=
  x.gains.ratio * x.observed.glucose

private def load (file header : String) (parse : String → Option α) : IO (Array α) := do
  unless ← System.FilePath.pathExists file do
    throw <| IO.userError s!"{file}: missing pancreas panel. Run scripts/prepare_pancreas.py"
  let lines ← IO.FS.lines file
  unless lines[0]? == some header do
    throw <| IO.userError s!"{file}:1: expected TSV columns {header}"
  let mut rows := #[]
  for line in lines.drop 1 do
    let some r := parse line
      | throw <| IO.userError s!"{file}:{rows.size + 2}: invalid identifier, label or assay value"
    rows := rows.push r
  return rows

private def checked (result : Except String α) : IO α :=
  match result with
  | .error msg => throw (IO.userError msg)
  | .ok value => pure value

private def AssayChange.key (a : AssayChange) := (a.study,a.phase,a.interval)

private def loadAssays (groups : List AssayGroup) : IO (Array AssayChange) := do
  let path ← NutriForm.Paths.data "build/pancreas/assays.tsv"
  let rows ← load path
    "study\tperson\tphase\tinterval\tglucose_start\tpeptide_start\tinsulin_start\tglucose_end\tpeptide_end\tinsulin_end" parseAssay
  unless StudyRegistry.unique rows.toList (fun r => (r.key,r.person)) do
    throw <| IO.userError s!"{path}: duplicate participant within an assay group"
  checked (StudyRegistry.validateGroups path rows AssayChange.key
    (groups.map fun a => (a.key,a.people)))
  return rows

private def frozenRows (groups : List AssayGroup) (rows : Array AssayChange) :=
  rows.filter (fun r => groups.any (fun a => a.frozenSource && a.key == r.key))

/-- Freeze both fasting slopes on the original cohorts. The registry marks
    the eligible source rows before fitting. -/
def sourceGains : IO (Option Gains) := do
  let groups ← checked assayRegistry
  let rows ← loadAssays groups
  let some gains := calibrate (frozenRows groups rows) | do
    IO.eprintln "Pancreas fasting fit failed. Check glucose variation and numerical coefficient bounds."
    return none
  return some gains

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

private def assayTables (rows : Array AssayChange) (groups : List AssayGroup) :
    Except String (Array String × Array String) := do
  let studies := (groups.filter (·.frozenSource)).map (·.study)
  let baseline := frozenRows groups rows
  let mut scores := #["design,train,test,phase,interval,outcome,model,people,mean_observed_log_change,mae_log,rmse_log,bias_log,gain_vs_persistence,paired_se"]
  let mut gains := #["design,train,test,phase,training_interval,training_people_min,training_people_max,peptide_gain_min,peptide_gain_max,ratio_gain_min,ratio_gain_max"]
  for test in studies do
    let names := String.intercalate "+" (studies.filter (· != test))
    let source := baseline.filter (·.study != test)
    let some f := calibrate source
      | throw s!"{test}: excluded-study fasting fit lacks glucose variation or failed the gain check"
    gains := gains.push s!"excluded-study,{names},{test},fasting,entry-first,{source.size},{source.size},{f.peptide},{f.peptide},{f.ratio},{f.ratio}"
    let means := trainingMeans source
    for a in groups.filter (fun a => a.study == test && a.phase == "fasting") do
      let target := rows.filter (·.key == a.key)
      scores := scores ++ scoreAssays (target.map fun r => ⟨r, f, means⟩)
        "excluded-study" names test a.phase a.interval
  for a in groups.filter (fun a => a.personHoldout && a.interval == "entry-first") do
    let study := a.study
    let phase := a.phase
    let pool := rows.filter fun r => r.study == study && r.phase == phase
    let source := pool.filter (·.key == a.key)
    let train := fun person => source.filter (·.person != person)
    let some leftOut := source.mapM (fun r => calibrate (train r.person))
      | throw s!"{study} {phase}: leave-one-out gain check failed"
    let some full := calibrate source | throw s!"{study} {phase}: pooled gain check failed"
    let hasFull := pool.any fun r => r.interval != "entry-first" && !(source.any (·.person == r.person))
    let variants := if hasFull then leftOut.push full else leftOut
    let bounds := fun (f : Gains → Float) =>
      (variants.foldl (fun v g => min v (f g)) (1.0 / 0.0),
        variants.foldl (fun v g => max v (f g)) (-1.0 / 0.0))
    let (cLow, cHigh) := bounds (·.peptide)
    let (rLow, rHigh) := bounds (·.ratio)
    let least := source.size - 1
    let most := if hasFull then source.size else least
    gains := gains.push s!"held-out-person-and-visit,{study},{study},{phase},entry-first,{least},{most},{cLow},{cHigh},{rLow},{rHigh}"
    for followup in groups.filter (fun b => b.study == study && b.phase == phase && b.interval != a.interval) do
      let target := pool.filter (·.key == followup.key)
      let predictions := target.map fun r =>
        let other := train r.person
        let gains := ((source.zip leftOut).find? fun pair => pair.1.person == r.person).map Prod.snd
        (⟨r, gains.getD full, trainingMeans other⟩ : AssayPrediction)
      scores := scores ++ scoreAssays predictions "held-out-person-and-visit" study study phase followup.interval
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
  guard (person > 0)
  let dose ← positive dose
  let low ← positive low
  let high ← positive high
  guard (high > low)
  return ⟨study, person, visit, dose, low, high⟩

private def clampTable (visits : Array ClampVisit) (groups : List ClampGroup) : Array String := Id.run do
  let entry := visits.filter (·.visit == "entry")
  let mut lines := #["train,test,visit,model,people,source_entry_gain,mean_entry_gain,mean_visit_gain,mean_high_pmol_l,mae_pmol_l,rmse_pmol_l,bias_pmol_l"]
  let studies := (groups.filter (·.visit == "entry")).map (·.study)
  for test in studies do
    let train := String.intercalate "+" (studies.filter (· != test))
    let source := entry.filter (·.study == train)
    let prior := entry.filter (·.study == test)
    let meanGain := average source ClampVisit.gain
    let meanHigh := average source (·.high)
    for group in groups.filter (fun g => g.study == test && g.visit != "entry") do
      let visit := group.visit
      let target := visits.filter fun r => r.study == test && r.visit == visit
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
  person : Nat
  stage : String
  peptide : Float
  secretion : Float
  insulin : Float
  clearance : Float
  inverseDoseGain : Float

private def parseOxfordStage (line : String) : Option OxfordStage := do
  let [group, person, stage, c₀, c₁, s₀, s₁, i₀, i₁, k₀, k₁, d₀, d₁] := line.splitOn "\t" | none
  let person ← person.toNat?
  guard (person > 0)
  let c ← logChange c₀ c₁
  let s ← logChange s₀ s₁
  let i ← logChange i₀ i₁
  let k ← logChange k₀ k₁
  let d ← logChange d₁ d₀
  return ⟨group, person, stage, c, s, i, k, d⟩

private def oxfordStages (rows : Array OxfordStage) (groups : List OxfordGroup) : Array String := Id.run do
  let mut result := #["group,stage,people,mean_c_peptide_log_change,mean_isr_log_change,mean_insulin_log_change,mean_clearance_log_change,mean_ratio_log_change,persistence_mae_log,ratio_mae_log,inverse_dose_gain_mae_log"]
  for g in groups.filter (·.panel == "reference") do
    let group := g.group
    let stage := g.stage
    let rs := rows.filter fun r => r.group == group && r.stage == stage
    let ratio := fun (r : OxfordStage) => r.peptide - r.insulin
    let mae := fun (f : OxfordStage → Float) => average rs (fun r => (f r - r.clearance).abs)
    result := result.push s!"{group},{stage},{rs.size},{average rs (·.peptide)},{average rs (·.secretion)},{average rs (·.insulin)},{average rs (·.clearance)},{average rs ratio},{mae (fun _ => 0)},{mae ratio},{mae (·.inverseDoseGain)}"
  return result

structure OxfordWeight where
  person : Nat
  session : String
  stage : String
  linked : Bool
  secretion : Float
  insulin : Float

private def parseOxfordWeight (line : String) : Option OxfordWeight := do
  let [person, session, stage, linked, s₀, s₁, i₀, i₁] := line.splitOn "\t" | none
  let person ← person.toNat?
  guard (person > 0 && (linked == "0" || linked == "1"))
  let s ← logChange s₀ s₁
  let i ← logChange i₀ i₁
  return ⟨person, session, stage, linked == "1", s, i⟩

private def oxfordWeight (rows : Array OxfordWeight) (groups : List OxfordGroup) : Array String := Id.run do
  let mut result := #["sample,session,stage,people,mean_isr_log_change,mean_insulin_log_change,mean_basal_apparent_clearance_log_change,insulin_persistence_mae_log,insulin_fixed_basal_clearance_mae_log"]
  for (sample, select) in [("all-figure-7", fun (_ : OxfordWeight) => true),
      ("linked-to-figure-5", (·.linked))] do
    for g in groups.filter (·.panel == "weight") do
      let session := g.session
      let stage := g.stage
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
  let assayGroups ← checked assayRegistry
  let clampGroups ← checked clampRegistry
  let oxfordGroups ← checked oxfordRegistry
  let assays ← loadAssays assayGroups
  let clampFile ← NutriForm.Paths.data "build/pancreas/clamps.tsv"
  let stageFile ← NutriForm.Paths.data "build/pancreas/oxford-stages.tsv"
  let weightFile ← NutriForm.Paths.data "build/pancreas/oxford-weight.tsv"
  let clamps ← load clampFile
    "study\tperson\tvisit\tdose_increment\tlow_insulin\thigh_insulin" parseClamp
  let stages ← load stageFile
    "group\tperson\tstage\tpeptide_day\tpeptide_night\tisr_day\tisr_night\tinsulin_day\tinsulin_night\tclearance_day\tclearance_night\tgain_day\tgain_night" parseOxfordStage
  let weight ← load weightFile
    "person\tsession\tstage\tlinked\tisr_before\tisr_after\tinsulin_before\tinsulin_after" parseOxfordWeight
  let clampKey := fun (r : ClampVisit) => (r.study,r.visit)
  let stageKey := fun (r : OxfordStage) => (r.group,r.stage)
  let weightKey := fun (r : OxfordWeight) => (r.session,r.stage)
  unless StudyRegistry.unique clamps.toList (fun r => (clampKey r,r.person)) do
    throw <| IO.userError s!"{clampFile}: duplicate participant within a clamp visit"
  unless StudyRegistry.unique stages.toList (fun r => (stageKey r,r.person)) do
    throw <| IO.userError s!"{stageFile}: duplicate participant within a stage"
  unless StudyRegistry.unique weight.toList (fun r => (weightKey r,r.person)) do
    throw <| IO.userError s!"{weightFile}: duplicate participant within a session and stage"
  checked (StudyRegistry.validateGroups clampFile clamps clampKey
    (clampGroups.map fun a => (a.key,a.people)))
  for visit in clamps do
    unless clampGroups.any (fun a => a.key == clampKey visit &&
        a.doseIncrement.toFloat == visit.doseIncrement) do
      throw <| IO.userError s!"{clampFile}: {visit.study} {visit.visit}: unexpected insulin dose increment"
    unless clamps.any (fun entry => entry.study == visit.study && entry.person == visit.person &&
        entry.visit == "entry") do
      throw <| IO.userError s!"{clampFile}: {visit.study} participant {visit.person}: missing entry clamp"
  let reference := oxfordGroups.filter (·.panel == "reference")
  let followup := oxfordGroups.filter (·.panel == "weight")
  checked (StudyRegistry.validateGroups stageFile stages stageKey
    (reference.map fun a => ((a.group,a.stage),a.people)))
  checked (StudyRegistry.validateGroups weightFile weight weightKey
    (followup.map fun a => ((a.session,a.stage),a.people)))
  checked (StudyRegistry.validateGroups s!"{weightFile} linked profiles" (weight.filter (·.linked))
    weightKey (followup.map fun a => ((a.session,a.stage),a.linked)))
  for r in weight do
    unless weight.all (fun visit => visit.person != r.person || visit.linked == r.linked) do
      throw <| IO.userError s!"{weightFile}: participant {r.person}: inconsistent linkage across sessions"
  let (scores, gains) ← checked (assayTables assays assayGroups)
  for (path, lines) in [("pancreas-assays.csv", scores), ("pancreas-gains.csv", gains),
      ("pancreas-clamps.csv", clampTable clamps clampGroups),
      ("pancreas-oxford-clearance.csv", oxfordStages stages oxfordGroups),
      ("pancreas-oxford-weight-loss.csv", oxfordWeight weight oxfordGroups)] do
    NutriForm.Paths.writeReport path (String.intercalate "\n" lines.toList ++ "\n")
  return 0

end NutriForm.Validation.PancreasTransfer
