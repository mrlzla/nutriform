module
public import NutriForm.Validation.AdaptiveGlucose

/-! Participant-disjoint calibration for hierarchical forecasts. An outer study
    is excluded from fitting, tuning, and calibration. Updating within a test or
    calibration recording uses only completed meal outcomes from that recording. -/
public section
namespace NutriForm.Validation.AdaptiveBands
open PersonalTransfer (Panel Target)
open PersonalGlucose (Input Outcome)
open VascularRisk (Vec)

/-- Use every fourth sorted person in each source study for calibration. All
    recordings of those people go together. The split uses no outcomes. -/
def split (src : Panel) (names : List String) : Option (Panel × Panel) := do
  guard (src.all (fun r => names.contains r.study))
  let mut selected : Std.HashSet (String × Nat) := {}
  for name in names do
    let ids := src.foldl (fun (ids : Std.HashSet Nat) r =>
      if r.study == name then ids.insert r.person else ids) {}
    guard (ids.size ≥ 2)
    let sorted := ids.toArray.qsort (· < ·)
    for i in [:sorted.size] do
      if i % 4 == 0 then selected := selected.insert (name,sorted[i]!)
  return (src.filter (fun r => !selected.contains (r.study,r.person)),
    src.filter (fun r => selected.contains (r.study,r.person)))

structure Residual where
  person : Nat
  history : Nat
  frozen : Float
  hierarchical : Float
  scale : Float
  deriving Inhabited

/-- Combine pre-meal coefficient leverage and the running absolute forecast
    error, smoothed with ten source observations. The scale is dimensionless. -/
def forecastScale (sourceLoss leverage : Float) (history : Nat) (pastError : Float) : Float :=
  (1 + max 0 leverage).sqrt * (10 + pastError/sourceLoss) / (10 + Float.ofNat history)

def residuals (target : Target) (data : Panel) (fit : AdaptiveGlucose.Fit) (baseline : Vec) :
    Option (Array Residual) := do
  guard (fit.sourceLoss.isFinite && fit.sourceLoss > 0)
  let personal ← AdaptiveGlucose.replay target data fit
  let frozen ← MealHistory.sequence (PersonalTransfer.reference data target) baseline
  guard (personal.size == frozen.size)
  (personal.zip frozen).mapM fun (p,f) => do
    guard (p.person == f.id.2 && p.history == f.memory.n && p.observed == f.observed)
    let h := (p.estimate-p.observed).abs
    let b := (f.expected-f.observed).abs
    let s := forecastScale fit.sourceLoss p.leverage p.history p.pastError
    guard (h.isFinite && b.isFinite && s.isFinite && s > 0)
    return ⟨p.person,p.history,b,h,s⟩

private def personSizes (group : Array Residual) : Std.HashMap Nat Nat :=
  group.foldl (fun sizes p => sizes.insert p.person (1+sizes.getD p.person 0)) {}

/-- A weighted empirical 0.8 quantile. Source studies receive equal total
    weight, as do people within a study and meals within a person. -/
def quantile (groups : List (Array Residual)) (error : Residual → Float) : Option Float := do
  guard (!groups.isEmpty && groups.all (fun g => !g.isEmpty))
  let mut pairs : Array (Float × Float) := #[]
  for group in groups do
    let sizes := personSizes group
    for p in group do
      let e := error p
      guard (e.isFinite && e ≥ 0)
      pairs := pairs.push (e,1 / Float.ofNat (groups.length * sizes.size * sizes[p.person]!))
  let mut total := 0.0
  for (e,w) in pairs.qsort (fun a b => a.1 < b.1) do
    total := total + w
    if total ≥ 0.8 then return e
  none

structure Calibrated where
  model : AdaptiveGlucose.Fit
  fixedRadius : Float
  adaptiveQuantile : Float
  deriving Inhabited

structure Comparison where
  forecast : Calibrated
  baseline : Vec
  baselineRadius : Float
  deriving Inhabited

def train (target : Target) (excluded : String) (training calibration : Panel) : Option Comparison := do
  let names := MealHistory.studies.filter (· != excluded)
  guard (excluded == "deployment" || MealHistory.studies.contains excluded)
  let keys := training.foldl (fun (ks : Std.HashSet (String × Nat)) r =>
    ks.insert (r.study,r.person)) {}
  guard (calibration.all (fun r => names.contains r.study && !keys.contains (r.study,r.person)))
  let model ← AdaptiveGlucose.fit training excluded target
  let baseline ← MealHistory.fit (PersonalTransfer.reference training target) excluded
  let groups ← names.mapM fun name => residuals target (calibration.filter (·.study == name)) model baseline
  let fixed ← quantile groups Residual.hierarchical
  let adaptive ← quantile groups (fun p => p.hierarchical/p.scale)
  let frozen ← quantile groups Residual.frozen
  guard (fixed > 0 && adaptive > 0 && frozen > 0)
  return ⟨⟨model,fixed,adaptive⟩,baseline,frozen⟩

def intervalScore (error radius : Float) : Float :=
  2*radius + 10*max 0 (error-radius)

structure Metrics where
  coverage : Float := 0
  width : Float := 0
  score : Float := 0
  deriving Inhabited

private def Metrics.add (a b : Metrics) : Metrics :=
  ⟨a.coverage+b.coverage,a.width+b.width,a.score+b.score⟩

private def Metrics.div (a : Metrics) (n : Nat) : Metrics :=
  let w := Float.ofNat n
  ⟨a.coverage/w,a.width/w,a.score/w⟩

private def metrics (rows : Array Residual) (error radius : Residual → Float) : Option Metrics := do
  guard (!rows.isEmpty)
  let mut sums : Std.HashMap Nat (Nat × Metrics) := {}
  for p in rows do
    let (n,s) := sums.getD p.person (0,{})
    let e := error p
    let r := radius p
    let score : Metrics := ⟨if e ≤ r then 1 else 0,2*r,intervalScore e r⟩
    sums := sums.insert p.person (n+1,s.add score)
  let total := sums.toArray.foldl (fun (s : Metrics) (_,n,m) => s.add (m.div n)) {}
  return total.div sums.size

private def people (data : Panel) : Nat :=
  (data.foldl (fun (s : Std.HashSet (String × Nat)) r => s.insert (r.study,r.person)) {}).size

private def reportHeader := "study,target,history,method,train_people,train_meals,calibration_people,calibration_meals,test_people,test_meals,coverage80,mean_width,mean_interval_score"

def report (data : Panel) : Option (Array String) := do
  guard (data.all (fun p => MealHistory.studies.contains p.study))
  let mut out := #[reportHeader]
  for study in MealHistory.studies do
    let (training,calibration) ← split (data.filter (·.study != study)) (MealHistory.studies.filter (· != study))
    let test := data.filter (·.study == study)
    let ns := s!"{people training},{training.size},{people calibration},{calibration.size}"
    for target in [Target.average,.peak] do
      let fitted ← train target study training calibration
      let rs ← residuals target test fitted.forecast.model fitted.baseline
      for (label,rows) in [("all",rs),("first",rs.filter (·.history == 0)),
                           ("updated",rs.filter (·.history > 0))] do
        let methods : List (String × (Residual → Float) × (Residual → Float)) :=
          [("frozen",Residual.frozen,fun _ => fitted.baselineRadius),
          ("hierarchical_fixed",Residual.hierarchical,fun _ => fitted.forecast.fixedRadius),
          ("hierarchical_adaptive",Residual.hierarchical,fun p => fitted.forecast.adaptiveQuantile*p.scale)]
        for (method,error,radius) in methods do
          let m ← metrics rows error radius
          out := out.push s!"{study},{target.label},{label},{method},{ns},{(personSizes rows).size},{rows.size},{m.coverage},{m.width},{m.score}"
  return out

def run : IO UInt32 := do
  let some data ← PersonalTransfer.loadPanel | return 2
  let some result := report data | do
    IO.eprintln "Could not fit, calibrate, or evaluate the prediction bands."
    return 1
  for line in result do IO.println line
  return 0

private def modelFile := "data/curated/studies/hier-bands.tsv"
private def modelHeader := "target\tshift_precision\tslope_precision\tcontext_precision\tsource_mae\tfixed_radius\tadaptive_quantile\tpopulation_coefficients"

def exportModel (target : Target) (m : Calibrated) : String :=
  let coef := String.intercalate "," (m.model.population.toList.map toString)
  String.intercalate "\t" ([target.label] ++
    [m.model.prior.shift,m.model.prior.slopes,m.model.prior.context,m.model.sourceLoss,
     m.fixedRadius,m.adaptiveQuantile].map toString ++ [coef])

def calibrate : IO UInt32 := do
  let some data ← PersonalTransfer.loadPanel | return 2
  let some (training,calibration) := split data MealHistory.studies | return 1
  let some fitted := [Target.average,.peak].mapM (fun t => do
    let result ← train t "deployment" training calibration
    return exportModel t result.forecast) | do
    IO.eprintln "Could not fit or calibrate the deployment model."
    return 1
  IO.println modelHeader
  for row in fitted do IO.println row
  return 0

private def parseModel (target : Target) (line : String) : Option Calibrated := do
  let [label,a,b,c,s,f,q,coef] := line.splitOn "\t" | none
  guard (label == target.label)
  let [shift,slopes,context,sourceLoss,fixedRadius,adaptiveQuantile] ←
    [a,b,c,s,f,q].mapM MealHistory.scalar | none
  guard ([shift,slopes,context,sourceLoss,fixedRadius,adaptiveQuantile].all (· > 0))
  let population ← (coef.splitOn ",").mapM MealHistory.scalar
  let model : AdaptiveGlucose.Fit := ⟨population.toArray,⟨shift,slopes,context⟩,sourceLoss⟩
  let _ ← AdaptiveGlucose.Profile.start model
  return ⟨model,fixedRadius,adaptiveQuantile⟩

private def historyHeader := "minute\tpre\ttrend\tcarbs\tclock\tactivity\tsleep\tbolus\tchange\tpeak"

private def parseHistory (line : String) : Option (Input × Option Outcome) := do
  let [m,a,b,c,t,u,v,w,y,z] := line.splitOn "\t" | none
  let [pre,trend,carbs] ← [a,b,c].mapM MealHistory.scalar | none
  let input := Input.mk (← m.toNat?) pre trend carbs (← t.toNat?) (← PersonalTransfer.optional u)
    (← PersonalTransfer.optional v) (← PersonalTransfer.optional w)
  guard input.valid
  if y == "NA" && z == "NA" then return (input,none)
  let outcome := Outcome.mk (← MealHistory.scalar y) (← MealHistory.scalar z)
  guard outcome.valid
  return (input,some outcome)

/-- First ten forecasts use the source scale. Thereafter use the empirical
    rank ceil(0.8*(n+1)). No exchangeability guarantee for a time series. -/
def cutoff (initial : Float) (past : Vec) : Float :=
  if past.size < 10 then initial
  else
    let sorted := past.qsort (· < ·)
    sorted[(4*(past.size+1)+4)/5-1]?.getD initial

#guard cutoff 20 #[1,8,7,6,5,4,3,2,9] == 20
#guard cutoff 20 #[1,8,7,6,5,4,3,2,9,10] == 9

structure Estimate where
  population : Float
  point : Float
  radius : Float
  pastRadius : Option Float
  deriving Repr

def predict (target : Target) (m : Calibrated) (rows : Array (Input × Option Outcome)) : Option Estimate := do
  let (next,pending) ← rows.back?
  guard (pending.isNone && m.model.sourceLoss.isFinite && m.model.sourceLoss > 0)
  let mut profile ← AdaptiveGlucose.Profile.start m.model
  let mut pastError := 0.0
  let mut scores : Vec := #[]
  for (x,y) in rows.pop do
    let y ← y
    guard y.valid
    let observed := if target == .average then y.meanRise else y.peakRise
    let p ← profile.next x
    let scale := forecastScale m.model.sourceLoss (AdaptiveGlucose.leverage p) scores.size pastError
    let error := (p.estimate-observed).abs
    guard (scale.isFinite && scale > 0 && error.isFinite)
    scores := scores.push (error/scale)
    pastError := pastError + error
    profile := {profile with state := ← PersonalGlucose.observe p observed}
  let p ← profile.next next
  let s := forecastScale m.model.sourceLoss (AdaptiveGlucose.leverage p) profile.state.count pastError
  let radius := m.adaptiveQuantile*s
  guard (radius.isFinite && radius > 0 && (p.estimate-radius).isFinite && (p.estimate+radius).isFinite)
  let localWidth := cutoff m.adaptiveQuantile scores * s
  guard (localWidth.isFinite && localWidth ≥ 0)
  return ⟨p.population,p.estimate,radius,if scores.size ≥ 10 then some localWidth else none⟩

private def fileLines (path : String) : IO (List String) := do
  return ((← IO.FS.readFile path).trimAscii.toString.splitOn "\n").map (·.trimAscii.toString)

private def describe (name : String) (r : Estimate) : String :=
  let extra := match r.pastRadius with
    | none => ""
    | some w => s!"\nExploratory 80% band from this recording’s past errors {r.point-w} to {r.point+w} mg/dL"
  s!"{name} predicted change {r.point} mg/dL (population {r.population}, empirical 80% band {r.point-r.radius} to {r.point+r.radius} mg/dL){extra}"

def scenario (file : String) : IO UInt32 := do
  unless ← System.FilePath.pathExists modelFile do
    IO.eprintln "Run from the nutriform directory with the packaged hierarchy model present."
    return 2
  let [header,meanRow,peakRow] ← fileLines modelFile | return 1
  unless header == modelHeader do return 1
  let some avg := parseModel .average meanRow | return 1
  let some peak := parseModel .peak peakRow | return 1
  unless ← System.FilePath.pathExists file do
    IO.eprintln "Missing local meal history."
    return 2
  let heading :: data ← fileLines file | return 2
  unless heading == historyHeader do
    IO.eprintln s!"Expected TSV columns {historyHeader}"
    return 2
  let some rows := data.mapM parseHistory | do IO.eprintln "Invalid meal input."; return 2
  let some a := predict .average avg rows.toArray | do
    IO.eprintln "Use one recording with completed meals at least 120 minutes apart, ending in one pending meal."
    return 2
  let some b := predict .peak peak rows.toArray | return 2
  IO.println s!"Research forecast after {rows.length-1} completed meals. Changes relative to the pre-meal mean."
  IO.println (describe "Two-hour mean" a)
  IO.println (describe "Sampled peak" b)
  if b.point < a.point then
    IO.println "The independently fitted meal endpoints disagree on their expected ordering."
  IO.println "Coverage varies across studies. Research use only."
  return 0

end NutriForm.Validation.AdaptiveBands
