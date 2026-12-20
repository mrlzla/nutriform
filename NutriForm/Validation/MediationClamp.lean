module
public import NutriForm.Validation.VerifiedLinear
public import NutriForm.Paths
public import NutriForm.Validation.SurgeryIR

/-! Adjacent-visit lipid changes and future whole-body clamp sensitivity after surgery.
The analysis examines a temporally ordered observational association. -/
@[expose] public section
namespace NutriForm.Validation.MediationClamp

open SurgeryIR (checked mean parseLogChange parseOptional parsePositive writeReport)

structure Window where
  person : Nat
  startWeek : Nat
  markerWeek : Nat
  outcomeWeek : Nat
  startM : Float
  markerM : Float
  outcomeM : Float
  nefa : Option Float
  insulin : Option Float
  dag : Option Float
  ceramide : Option Float
  deriving Inhabited

def header := "participant_index\tstart_week\tmarker_week\toutcome_week\tm_start_micro\t" ++
  "m_marker_micro\tm_outcome_micro\tnefa_change_log_micro\tinsulin_change_log_micro\t" ++
  "dag_change_log_micro\tceramide_change_log_micro"

def parse (line : String) : Option Window := do
  let [i, a, b, c, m0, m1, m2, f, u, d, l] := line.splitOn "\t" | none
  let person ← i.toNat?
  let startWeek ← a.toNat?
  let markerWeek ← b.toNat?
  let outcomeWeek ← c.toNat?
  guard (0 < person && person ≤ 49 &&
    #[(0, 2, 12), (2, 12, 24), (12, 24, 52)].contains (startWeek, markerWeek, outcomeWeek))
  return ⟨person, startWeek, markerWeek, outcomeWeek, ← parsePositive m0, ← parsePositive m1,
    ← parsePositive m2, ← parseOptional parseLogChange f, ← parseOptional parseLogChange u,
    ← parseOptional parseLogChange d, ← parseOptional parseLogChange l⟩

def Window.noNearZero (r : Window) : Bool :=
  r.startM > 0.01 && r.markerM > 0.01

inductive Marker where
  | nefa | insulin | dag | ceramide
  deriving Inhabited

def Marker.label : Marker → String
  | .nefa => "NEFA"
  | .insulin => "insulin"
  | .dag => "membrane_DAG_18_1_18_1"
  | .ceramide => "droplet_ceramide_18_0"

def Marker.change : Marker → Window → Option Float
  | .nefa => Window.nefa
  | .insulin => Window.insulin
  | .dag => Window.dag
  | .ceramide => Window.ceramide

def predictors (markers : Array Marker) (r : Window) : Option (Array Float) := do
  return #[r.markerM.log, (r.markerM / r.startM).log] ++ (← markers.mapM (·.change r))

structure Fit where
  centers : Array Float
  scales : Array Float
  coefficients : Array Float
  deriving Inhabited

def scalePredictors (x centers scales : Array Float) : Array Float :=
  #[1] ++ (x.zipWith (· - ·) centers).zipWith (· / ·) scales

/-- Fit the subsequent log clamp ratio, with scaling learned from training
participants and an L2 slope penalty of 0.1 on the mean squared error scale. -/
def fit (markers : Array Marker) (training : Array Window) : Option Fit := do
  guard (training.size > 2)
  let inputs ← training.mapM (predictors markers)
  let centers := (Array.range (2 + markers.size)).map fun j => mean (inputs.map fun x => x[j]!)
  let scales := centers.mapIdx fun j center =>
    let sd := (mean (inputs.map fun x =>
      let residual := x[j]! - center
      residual * residual)).sqrt
    if sd > 0.00000001 then sd else 1
  let rows := training.zipWith (fun r x =>
    VascularRisk.Row.mk (scalePredictors x centers scales) ((r.outcomeM / r.markerM).log) 1) inputs
  let coefficients ← VerifiedLinear.fit rows (0.1 * rows.size.toFloat)
  return ⟨centers, scales, coefficients⟩

def forecast (markers : Array Marker) (training : Array Window) (target : Window) : Option Float := do
  guard (training.all (·.person != target.person))
  let model ← fit markers training
  let x := scalePredictors (← predictors markers target) model.centers model.scales
  let estimate := target.markerM * (model.coefficients.zipWith (· * ·) x).sum.exp
  guard (estimate.isFinite && estimate > 0)
  return estimate

def predictHeldOut (markers : Array Marker) (training testing : Array Window) : Option (Array Float) :=
  testing.mapM fun r => forecast markers (training.filter (·.person != r.person)) r

def predictionRow (sample : String) (training testing : Array Window)
    (label : String) (estimates reference : Array Float) : String := Id.run do
  let predictionError := testing.zipWith (fun r y => y - r.outcomeM) estimates
  let abs := predictionError.map Float.abs
  let count := testing.map fun r => (training.filter (·.person != r.person)).size
  let trainWeek := training[0]!.outcomeWeek
  let testWindow := testing[0]!
  let split := if trainWeek == testWindow.outcomeWeek then "participant" else "participant_and_later_window"
  let pairedWins := (abs.zipWith (fun a b => decide (a < b)) reference).countP id
  let pairedLosses := (abs.zipWith (fun a b => decide (a > b)) reference).countP id
  let rmse := (mean (predictionError.map fun e => e * e)).sqrt
  let absLog := mean (testing.zipWith (fun r y => (y / r.outcomeM).log.abs) estimates)
  return s!"{sample},{split},{trainWeek},{testWindow.startWeek},{testWindow.markerWeek}," ++
    s!"{testWindow.outcomeWeek},{count.foldl min training.size},{count.foldl max 0},{testing.size}," ++
    s!"{label},{mean abs},{rmse},{mean predictionError},{absLog},{mean abs - mean reference}," ++
    s!"{pairedWins},{pairedLosses}"

def predictionReport (sample : String) (training testing : Array Window) (markers : Array Marker) :
    Option (Array String) := do
  guard (training.size > 3 && !testing.isEmpty)
  let first := testing[0]!
  let trainWeek := training[0]!.outcomeWeek
  guard ((trainWeek == first.markerWeek || trainWeek == first.outcomeWeek) &&
    training.all (·.outcomeWeek == trainWeek) && testing.all (·.outcomeWeek == first.outcomeWeek))
  let prior ← predictHeldOut #[] training testing
  let reference := testing.zipWith (fun r y => (y - r.outcomeM).abs) prior
  let row := fun label estimates => predictionRow sample training testing label estimates reference
  let mut rows := #[row "persistence" (testing.map Window.markerM), row "prior_M" prior]
  for marker in markers do
    rows := rows.push (row ("prior_M_plus_" ++ marker.label)
      (← predictHeldOut #[marker] training testing))
  rows := rows.push (row "prior_M_plus_both_markers" (← predictHeldOut markers training testing))
  return rows

/-- Jointly adjusted, within-window ridge slopes on the original log-change scale,
with participant-deletion ranges as an influence diagnostic. -/
def associationReport (sample : String) (windows : Array Window) (markers : Array Marker) :
    Option (Array String) := do
  let fullFit ← fit markers windows
  let deletedFits ← windows.mapM fun r => fit markers (windows.filter (·.person != r.person))
  let r := windows[0]!
  return markers.mapIdx fun index marker =>
    let slope := fun (model : Fit) => model.coefficients[index + 3]! / model.scales[index + 2]!
    let beta := slope fullFit
    let deleted := deletedFits.map slope
    let lower := deleted.foldl min deleted[0]!
    let upper := deleted.foldl max deleted[0]!
    s!"{sample},{r.startWeek},{r.markerWeek},{r.outcomeWeek},{windows.size},{marker.label}," ++
      s!"{beta},{lower},{upper}"

def run : IO UInt32 := do
  let lines ← IO.FS.lines (← NutriForm.Paths.data "build/mediation-clamp/windows.tsv")
  unless lines[0]? == some header do
    throw (IO.userError "Invalid serial clamp TSV header")
  let windows ← (lines.extract 1 lines.size).mapIdxM fun k line =>
    checked (parse line) s!"Invalid serial clamp record at TSV line {k+2}"
  let keys := windows.map fun r => (r.person, r.outcomeWeek)
  unless keys.toList.eraseDups.length == windows.size do
    throw (IO.userError "Duplicate serial clamp window")
  let mut forecasts := #[]
  let mut associations := #[]
  let mut coverage := #[]
  for week in #[12, 24, 52] do
    let all := windows.filter (·.outcomeWeek == week)
    let r := all[0]!
    let mut counts := #[]
    for (sample, markers, restrict) in
        #[("blood", #[.nefa, .insulin], true), ("muscle", #[.dag, .ceramide], true),
          ("blood_all_positive", #[.nefa, .insulin], false),
          ("muscle_all_positive", #[.dag, .ceramide], false)] do
      let available := fun (w : Window) =>
        (markers.all fun marker => (marker.change w).isSome) && (!restrict || w.noNearZero)
      let matched := all.filter available
      counts := counts.push matched.size
      associations := associations ++ (← checked (associationReport sample matched markers)
        s!"Failed serial clamp slope fit for {sample} at week {week}")
      for trainWeek in if week == 12 then #[week] else #[week, r.markerWeek] do
        let training := windows.filter fun w => w.outcomeWeek == trainWeek && available w
        forecasts := forecasts ++ (← checked (predictionReport sample training matched markers)
          s!"Failed serial clamp forecast for {sample}, week {trainWeek} training and week {week} testing")
    coverage := coverage.push (s!"{r.startWeek},{r.markerWeek},{week},{all.size}," ++
      String.intercalate "," (counts.toList.map toString))
  writeReport "mediation-clamp.csv"
    ("sample,split,training_outcome_week,test_start_week,test_marker_week,test_outcome_week," ++
      "n_train_min,n_train_max,n_test,model,mae,rmse,mean_error,mean_absolute_log_error," ++
      "mae_minus_prior_m,paired_wins_vs_prior_m,paired_losses_vs_prior_m") forecasts
  writeReport "mediation-clamp-associations.csv"
    ("sample,start_week,marker_week,outcome_week,n,marker,log_ratio_slope," ++
      "delete_one_min,delete_one_max") associations
  writeReport "mediation-clamp-coverage.csv"
    "start_week,marker_week,outcome_week,observed_clamp_triples,blood,muscle,blood_all_positive,muscle_all_positive"
    coverage
  return 0

end NutriForm.Validation.MediationClamp
