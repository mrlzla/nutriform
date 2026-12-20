module
public import NutriForm.Validation.InputTable
public import NutriForm.Paths
public import NutriForm.Validation.SensorPanel
import NutriForm.Validation.ChallengeCheck

/-! Whole-cohort transfer of a glucose-driven C-peptide response during oral challenges. -/
public section
namespace NutriForm.Validation.ChallengeDynamics

open SensorPanel (number measured)

structure Sample where
  study : String
  person : Nat
  minute : Nat
  glucose : Float
  peptide : Option Float

def parse (line : String) : Option Sample := do
  let [study, person, minute, glucose, peptide] := line.splitOn "\t" | none
  let person ← person.toNat?
  let minute ← minute.toNat?
  let glucose ← number glucose
  let peptide ← measured peptide
  guard (person > 0 && minute ≤ 120 && glucose > 0 && peptide.all (· > 0))
  return ⟨study, person, minute, glucose, peptide⟩

structure Basis where
  fast : Float := 0
  slow : Float := 0

/-- A central injection has response `f exp(-a t) + (1-f) exp(-b t)`.
    Integrate each exponential exactly for a constant source over one step. -/
private def Basis.advance (z : Basis) (a b input step : Float) : Basis :=
  let ea := (-a * step).exp
  let eb := (-b * step).exp
  ⟨z.fast * ea + input * (1 - ea) / a, z.slow * eb + input * (1 - eb) / b⟩

private def Basis.central (z : Basis) : Float := 0.76 * z.fast + 0.24 * z.slow

structure Response where
  level : Float := 0
  rate : Float := 0

structure State where
  delay : Float := 0
  level : Basis := {}
  rate : Basis := {}

/-- Static drive approaches positive glucose excursion with time constant 20 min.
    The dynamic drive is the positive slope of linearly interpolated glucose. -/
private def advance (z : State) (gb : Float) (left right : Sample) (kineticScale : Float) : State := Id.run do
  let steps := (right.minute - left.minute) * 4
  let span := Float.ofNat (right.minute - left.minute)
  let rate := (right.glucose - left.glucose) / span
  let a := 2.0.log / 4.95 * kineticScale
  let b := 2.0.log / 32.2 * kineticScale
  let step : Float := 0.25
  let halfDecay := (-step / 40).exp
  let mut state := z
  for j in [0:steps] do
    let drive := max 0 (left.glucose + rate * (Float.ofNat j + 0.5) * step - gb)
    let delayMid := drive + (state.delay - drive) * halfDecay
    let delayEnd := drive + (delayMid - drive) * halfDecay
    state := ⟨delayEnd, state.level.advance a b delayMid step,
      state.rate.advance a b (max 0 rate) step⟩
  return state

structure Example where
  person : Nat
  minute : Nat
  observed : Float
  currentGlucose : Float
  basis : Response

private def examples (rows : Array Sample) (allowed : List Nat) (scale : Float) : Option (List Example) := do
  let mut result := []
  for person in (rows.toList.map (·.person)).eraseDups do
    let profile := (rows.filter fun r => r.person == person && allowed.contains r.minute).qsort
      (fun a b => a.minute < b.minute)
    let basal ← profile[0]?
    let cp ← basal.peptide
    guard (basal.minute == 0)
    let mut previous := basal
    let mut state : State := {}
    for r in profile.drop 1 do
      guard (r.minute > previous.minute)
      state := advance state basal.glucose previous r scale
      if let some measurement := r.peptide then
        result := ⟨person, r.minute, measurement - cp, max 0 (r.glucose - basal.glucose),
          ⟨state.level.central, state.rate.central⟩⟩ :: result
      previous := r
  return result.reverse

structure Fit where
  level : Float
  rate : Float

private def Fit.predict (f : Fit) (r : Example) : Float := f.level * r.basis.level + f.rate * r.basis.rate

private def sumBy (rows : List Example) (f : Example → Float) : Float :=
  rows.foldl (fun total r => total + f r) 0

private def slope (rows : List Example) (f : Example → Float) : Float :=
  let ss := sumBy rows fun r => f r * f r
  if ss > 0 then max 0 (sumBy rows (fun r => f r * r.observed) / ss) else 0

/-- Numerical two-column NNLS candidate from the unconstrained system and the two boundary fits. -/
private def fit (rows : List Example) : Fit :=
  let ll := sumBy rows fun r => r.basis.level * r.basis.level
  let dd := sumBy rows fun r => r.basis.rate * r.basis.rate
  let ld := sumBy rows fun r => r.basis.level * r.basis.rate
  let ly := sumBy rows fun r => r.basis.level * r.observed
  let dy := sumBy rows fun r => r.basis.rate * r.observed
  let determinant := ll * dd - ld * ld
  let levelOnly : Fit := ⟨slope rows (·.basis.level), 0⟩
  let rateOnly : Fit := ⟨0, slope rows (·.basis.rate)⟩
  let boundary := if sumBy rows (fun r => (levelOnly.predict r - r.observed)^2) ≤
      sumBy rows (fun r => (rateOnly.predict r - r.observed)^2) then levelOnly else rateOnly
  if determinant > 1e-12 * ll * dd then
    let f : Fit := ⟨(ly * dd - dy * ld) / determinant, (dy * ll - ly * ld) / determinant⟩
    if f.level ≥ 0 && f.rate ≥ 0 then f else boundary
  else boundary

/-- Check the fit on the actual binary64 basis and response used by this report. -/
private def verifiedFit (rows : List Example) : Option Fit := do
  let f := fit rows
  let inputs := rows.map fun r => (⟨r.basis.level, r.basis.rate, r.observed⟩ : ChallengeNNLS.Row Float)
  let _ ← ChallengeNNLS.verify inputs ⟨f.level, f.rate⟩
  return f

private def verifiedSlope (rows : List Example) (feature : Example → Float) : Option Float := do
  let a := slope rows feature
  let inputs := rows.map fun r => (⟨feature r, 0, r.observed⟩ : ChallengeNNLS.Row Float)
  let _ ← ChallengeNNLS.verify inputs ⟨a, 0⟩
  return a

private def cosine (rows : List Example) : Float :=
  (sumBy rows fun r => r.basis.level * r.basis.rate) /
    ((sumBy rows fun r => r.basis.level^2) * (sumBy rows fun r => r.basis.rate^2)).sqrt

private def mean (rows : List Example) (f : Example → Float) : Float :=
  sumBy rows f / Float.ofNat rows.length

private def calibrationLine (train : String) (scale : Float) (rows : List Example)
    (f : Fit) : Option String := do
  let ids := (rows.map (·.person)).eraseDups
  let leaveOne ← ids.mapM fun person => verifiedFit (rows.filter (·.person != person))
  let bounds := fun (select : Fit → Float) =>
    leaveOne.foldl (fun (lo, hi) x => (min lo (select x), max hi (select x))) (select f, select f)
  let (levelMin, levelMax) := bounds (·.level)
  let (rateMin, rateMax) := bounds (·.rate)
  return s!"{train},{scale},{ids.length},{f.level},{f.rate},{cosine rows},{levelMin},{levelMax},{rateMin},{rateMax}"

private def scoreLines (train test schedule : String) (scale : Float) (source target : List Example)
    (f : Fit) (pooled : Bool := true) : Option (Array String) := do
  let levelOnly : Fit := ⟨← verifiedSlope source (·.basis.level), 0⟩
  let currentSlope ← verifiedSlope source (·.currentGlucose)
  let sourceMean := fun row : Example => mean (source.filter (·.minute == row.minute)) (·.observed)
  let models : List (String × (Example → Float)) := [
    ("fasting", fun _ => 0), ("source-time-mean", sourceMean),
    ("current-glucose", fun r => currentSlope * r.currentGlucose),
    ("filtered-level", levelOnly.predict), ("filtered-level+rate", f.predict)]
  let mut output := #[]
  let times := (target.map (·.minute)).eraseDups
  for minute in (if pooled then 0 :: times else times) do
    let rows := if minute == 0 then target else target.filter (·.minute == minute)
    for (model, predict) in models do
      -- Training has 30 and 120 min outcomes. The dense 60 min check has no same-time source mean.
      if model == "source-time-mean" && rows.any (fun r => !(source.any (·.minute == r.minute))) then
        continue
      let error := fun r => predict r - r.observed
      let mae := mean rows fun r => (error r).abs
      let rmse := (mean rows fun r => (error r)^2).sqrt
      let bias := mean rows error
      let n := (rows.map (·.person)).eraseDups.length
      let time := if minute == 0 then "all" else toString minute
      output := output.push s!"{train},{test},{schedule},{scale},{model},{time},{n},{rows.length},{mae},{rmse},{bias}"
  return output

structure TimeHoldout where
  observed : Float
  previous : Float
  levelOnly : Float
  full : Float
  gains : Fit

/-- Fit individual gains at 30 and 60 min, then assess the unseen 120 min
    measurement. Each person's later measured glucose still drives the model. -/
private def bathTimeHoldout (dense : List Example) (scale : Float) : Option (Array String) := do
  let mut results := #[]
  for person in (dense.map (·.person)).eraseDups do
    let rows := dense.filter (·.person == person)
    let [early, previous, target] := rows | continue
    unless early.minute == 30 && previous.minute == 60 && target.minute == 120 do continue
    let training := [early, previous]
    let f ← verifiedFit training
    let levelOnly : Fit := ⟨← verifiedSlope training (·.basis.level), 0⟩
    results := results.push (⟨target.observed, previous.observed, levelOnly.predict target,
      f.predict target, f⟩ : TimeHoldout)
  if results.isEmpty then return #[]
  let n := results.size
  let levelZero := (results.filter (·.gains.level == 0)).size
  let rateZero := (results.filter (·.gains.rate == 0)).size
  let average := fun (f : TimeHoldout → Float) => results.foldl (fun acc r => acc + f r) 0 / Float.ofNat n
  let models : List (String × (TimeHoldout → Float)) := [
    ("fasting", fun _ => 0), ("previous-measured-60", (·.previous)),
    ("individual-filtered-level", (·.levelOnly)), ("individual-filtered-level+rate", (·.full))]
  return models.toArray.map fun (name, predict) =>
    let error := fun r => predict r - r.observed
    let mae := average fun r => (error r).abs
    let rmse := (average fun r => (error r)^2).sqrt
    let bias := average error
    let boundary := if name == "individual-filtered-level+rate" then s!"{levelZero},{rateZero}" else ","
    s!"{scale},{name},{n},{mae},{rmse},{bias},{boundary}"

private def scheduleError : IO UInt32 := do
  IO.eprintln "Expected complete 0/30/120 min profiles in both cohorts"
  return 2

private def fitError : IO UInt32 := do
  IO.eprintln "C-peptide nonnegative least-squares certificate failed"
  return 2

def run : IO UInt32 := do
  let input : System.FilePath := (← NutriForm.Paths.data "build/challenge-dynamics/curves.tsv")
  unless ← input.pathExists do
    IO.eprintln "Prepare the measured challenges with python3 -B scripts/prepare_challenge_dynamics.py"
    return 2
  let some rows ← InputTable.read input "study\tperson\tminute\tglucose\tc_peptide" parse
      "invalid challenge study, participant, time or assay value" | return 2
  let bath := rows.filter (·.study == "bath-meal")
  let hall := rows.filter (·.study == "hall-ogtt")
  unless bath.size + hall.size == rows.size do
    IO.eprintln s!"{input}: expected only bath-meal and hall-ogtt observations"
    return 2
  let mut scores := #["train,test,glucose_schedule,kinetic_rate_scale,model,minute,people,n,mae_pmol_l,rmse_pmol_l,bias_pmol_l"]
  let mut fits := #["train,kinetic_rate_scale,people,level_gain,rate_gain,feature_cosine,loo_level_min,loo_level_max,loo_rate_min,loo_rate_max"]
  let mut future := #["kinetic_rate_scale,model,people,mae_pmol_l,rmse_pmol_l,bias_pmol_l,level_at_zero,rate_at_zero"]
  let common := [0, 30, 120]
  let denseTimes := [0, 15, 30, 45, 60, 90, 120]
  let complete := (bath.toList.map (·.person)).eraseDups.filter fun person =>
    denseTimes.all fun t => bath.any (fun r => r.person == person && r.minute == t)
  let dense := bath.filter (fun r => complete.contains r.person)
  for scale in [1.0, 0.75, 1.25] do
    let some hallExamples := examples hall common scale | return ← scheduleError
    let some bathExamples := examples bath common scale | return ← scheduleError
    unless hallExamples.length == 2 * (hall.toList.map (·.person)).eraseDups.length &&
        bathExamples.length == 2 * (bath.toList.map (·.person)).eraseDups.length &&
        hallExamples.length ≥ 4 && bathExamples.length ≥ 4 do return ← scheduleError
    let some hallFit := verifiedFit hallExamples | return ← fitError
    let some bathFit := verifiedFit bathExamples | return ← fitError
    let some hallCalibration := calibrationLine "hall-ogtt" scale hallExamples hallFit | return ← fitError
    let some bathCalibration := calibrationLine "bath-meal" scale bathExamples bathFit | return ← fitError
    fits := (fits.push hallCalibration).push bathCalibration
    let some hallScores := scoreLines "hall-ogtt" "bath-meal" "common" scale
      hallExamples bathExamples hallFit | return ← fitError
    let some bathScores := scoreLines "bath-meal" "hall-ogtt" "common" scale
      bathExamples hallExamples bathFit | return ← fitError
    scores := scores ++ hallScores ++ bathScores
    let some denseExamples := examples dense denseTimes scale | return ← scheduleError
    let some timeScores := bathTimeHoldout denseExamples scale | return ← fitError
    future := future ++ timeScores
    if scale == 1 then
      let pairedSparse := bathExamples.filter (fun r => complete.contains r.person)
      let pairedDense := denseExamples.filter (·.minute != 60)
      let minute60 := denseExamples.filter (·.minute == 60)
      let some sparseScores := scoreLines "hall-ogtt" "bath-meal" "paired-common" scale
        hallExamples pairedSparse hallFit | return ← fitError
      let some denseScores := scoreLines "hall-ogtt" "bath-meal" "paired-dense" scale
        hallExamples pairedDense hallFit | return ← fitError
      let some minute60Scores := scoreLines "hall-ogtt" "bath-meal" "dense-60" scale
        hallExamples minute60 hallFit false | return ← fitError
      scores := scores ++ sparseScores ++ denseScores ++ minute60Scores
  unless future.size > 1 do
    IO.eprintln "Expected dense Bath profiles with measured C-peptide at 30, 60 and 120 min"
    return 2
  NutriForm.Paths.writeReport "challenge-dynamics-scores.csv" (String.intercalate "\n" scores.toList ++ "\n")
  NutriForm.Paths.writeReport "challenge-dynamics-fits.csv" (String.intercalate "\n" fits.toList ++ "\n")
  NutriForm.Paths.writeReport "challenge-dynamics-time-holdout.csv" (String.intercalate "\n" future.toList ++ "\n")
  return 0

end NutriForm.Validation.ChallengeDynamics
