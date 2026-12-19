module
public import NutriForm.Validation.TrainingResponseData
public import NutriForm.Validation.DiabetesLong
public import NutriForm.Validation.Beverage
public import NutriForm.Validation.Interactions
meta import NutriForm.Validation.TrainingResponseData
meta import NutriForm.Validation.Beverage
meta import NutriForm.Validation.DiabetesLong
meta import NutriForm.Validation.Interactions

/-! Participant-level transport of relative VO₂peak response across adult
exercise studies. Units are mL/kg/min unless specified. -/
@[expose] public section
namespace NutriForm.Validation.TrainingResponse

structure VisitPair where
  baseline : Rat
  followup : Rat
  deriving Repr

def VisitPair.change (p : VisitPair) : Rat := p.followup - p.baseline

def mean (xs : List Rat) : Rat := xs.sum / xs.length

def sampleVariance (xs : List Rat) : Rat :=
  let center := mean xs
  (xs.map (fun x => (x-center)^2)).sum / (xs.length-1)

def scaled (n : Nat) : Rat := (n : Rat) / 100

def bonafigliaSprint : List VisitPair :=
  bonafigliaReadings.map fun r => ⟨scaled r.sitPre, scaled r.sitPost⟩

def bonafigliaEndurance : List VisitPair :=
  bonafigliaReadings.map fun r => ⟨scaled r.endurancePre, scaled r.endurancePost⟩

def RandomizedReadings.paired (r : RandomizedReadings) : Option VisitPair := do
  let pre := [r.preFirst, r.preSecond].filterMap (·.map scaled)
  guard (!pre.isEmpty)
  return ⟨mean pre, (scaled r.postFirst + scaled r.postSecond) / 2⟩

def renwickArm (assignedSprint : Bool) : List VisitPair :=
  (renwickReadings.filter fun r => r.assignedSprint == assignedSprint).filterMap
    RandomizedReadings.paired

def renwickSprint := renwickArm true

def renwickControl := renwickArm false

inductive Model where
  | noChange | commonChange | baselineAdjusted
  deriving Repr, DecidableEq

def Model.label : Model → String
  | .noChange => "no_change"
  | .commonChange => "common_change"
  | .baselineAdjusted => "baseline_adjusted"

def models : List Model := [.noChange, .commonChange, .baselineAdjusted]

/-- Predict change using a persistence comparator, the observed mean training
change, or an intercept and baseline slope fit only on the training cohort. -/
def fit (m : Model) (train : List VisitPair) : Option (Rat → Rat) := do
  guard (!train.isEmpty)
  match m with
  | .noChange => return fun _ => 0
  | .commonChange => return fun _ => mean (train.map VisitPair.change)
  | .baselineAdjusted =>
    let line ← Beverage.fitLine (train.map fun p => ⟨p.baseline,p.change⟩)
    return fun baseline => line.intercept + line.slope * baseline

/-- Nearest-rank 80th percentile of training-cohort absolute prediction errors,
with a fresh fit leaving out the person whose error is measured. -/
def errorRadius (m : Model) (train : List VisitPair) : Option Rat := do
  let errors ← train.zipIdx.mapM fun (p,i) => do
    let predict ← fit m (train.eraseIdx i)
    return (predict p.baseline - p.change).abs
  let rank := (4 * errors.length + 4) / 5
  (errors.mergeSort (· ≤ ·))[rank-1]?

structure Study where
  label : String
  participants : List VisitPair

def bonafiglia : Study := ⟨"Bonafiglia 2016 SIT", bonafigliaSprint⟩
def renwick : Study := ⟨"Renwick 2025 LVSIT", renwickSprint⟩
def endurance : Study := ⟨"Bonafiglia 2016 endurance", bonafigliaEndurance⟩
def controls : Study := ⟨"Renwick 2025 control", renwickControl⟩

def TreadmillReadings.paired (r : TreadmillReadings) : VisitPair :=
  ⟨scaled r.baseline,scaled r.followup⟩

def treadmillGroup (arm : TreadmillArm) (label : String) : Study :=
  ⟨label,(deLannoyReadings.filter fun r => r.arm == arm).map TreadmillReadings.paired⟩

def treadmillControl := treadmillGroup .control "de Lannoy 2017 control"
def treadmillLow := treadmillGroup .lowAmount "de Lannoy 2017 low amount low intensity"
def treadmillHigh := treadmillGroup .highAmount "de Lannoy 2017 high amount low intensity"
def treadmillIntense := treadmillGroup .highIntensity "de Lannoy 2017 high amount high intensity"

def groups : List Study := [bonafiglia,endurance,renwick,controls,treadmillControl,
  treadmillLow,treadmillHigh,treadmillIntense]

def transferPairs : List (Study × Study) := [(bonafiglia,renwick),(renwick,bonafiglia),
  (bonafiglia,treadmillIntense),(renwick,treadmillIntense)]

structure Score where
  train : String
  test : String
  model : Model
  n : Nat
  meanObserved : Rat
  meanPredicted : Rat
  bias : Rat
  mae : Rat
  mse : Rat
  radius : Rat
  hits : Nat
  outsideBaselineRange : Nat
  deriving Repr

/-- External baseline values enter the frozen prediction. Follow-up values
are used only for scoring. Every participant contributes one error. -/
def score (train test : Study) (m : Model) : Option Score := do
  let predict ← fit m train.participants
  let radius ← errorRadius m train.participants
  let xs := train.participants.map VisitPair.baseline
  let low ← xs.min?
  let high ← xs.max?
  guard (!test.participants.isEmpty)
  let observed := test.participants.map VisitPair.change
  let predicted := test.participants.map (predict ∘ VisitPair.baseline)
  let errors := List.zipWith (· - ·) predicted observed
  let outside := test.participants.countP fun p => p.baseline < low || high < p.baseline
  return ⟨train.label,test.label,m,errors.length,mean observed,mean predicted,
    mean errors,mean (errors.map Rat.abs),mean (errors.map (·^2)),radius,
    errors.countP (fun e => e.abs ≤ radius),outside⟩

def transfers : List Score := transferPairs.flatMap fun (train,test) =>
  models.filterMap (score train test)

structure DemographicScore where
  n : Nat
  baselineMAE : Rat
  adjustedMAE : Rat
  baselineMSE : Rat
  adjustedMSE : Rat
  deriving Repr

/-- Compare the protocol and baseline model with the same model plus age,
recorded sex and baseline accelerometry. The design includes only pre-training
measurements and randomized allocation. Both models use identical cases. -/
def demographicScores : Option DemographicScore := do
  let eligible := (deLannoyReadings.filter (fun r => r.arm != .control)).filterMap fun r =>
    r.activityEpochs.map fun activity => (r,activity)
  let features (adjusted : Bool) (row : TreadmillReadings × Nat) : List Rat :=
    let (r, activity) := row
    let standard := [1,scaled r.baseline/10,
      if r.arm == .highAmount then 1 else 0, if r.arm == .highIntensity then 1 else 0]
    if adjusted then standard ++ [((r.ageYears : Rat)-50)/10,
      if r.female then 1 else 0,(activity : Rat)/100] else standard
  let outcome (row : TreadmillReadings × Nat) : Rat := row.1.paired.change
  let errors (adjusted : Bool) : Option (List Rat) := do
    let folds ← (List.range 5).mapM fun k => do
      let fitRows := (eligible.zipIdx.filter fun p => p.2 % 5 != k).map Prod.fst
      let testRows := (eligible.zipIdx.filter fun p => p.2 % 5 == k).map Prod.fst
      let coeff ← Interactions.leastSquares (fitRows.map (features adjusted)) (fitRows.map outcome)
      return testRows.map fun r => Interactions.dot coeff (features adjusted r) - outcome r
    return folds.flatten
  let baseline ← errors false
  let adjusted ← errors true
  return ⟨eligible.length,mean (baseline.map Rat.abs),mean (adjusted.map Rat.abs),
    mean (baseline.map (·^2)),mean (adjusted.map (·^2))⟩

def renwickControlAdjustedChange : Rat :=
  mean (renwickSprint.map VisitPair.change) - mean (renwickControl.map VisitPair.change)

/-- Signed difference of observed change variances. It can be negative.
Equal control and active background variance would be needed to interpret
its magnitude as treatment-related excess variance. -/
def renwickExcessVariance : Rat :=
  sampleVariance (renwickSprint.map VisitPair.change) -
    sampleVariance (renwickControl.map VisitPair.change)

/-- Duplicate-test disagreement estimates single-test measurement variance
under independent and identically distributed visit-level measurement errors.
The variance of change between two two-test means has the same scale. -/
def renwickDuplicateVariance : Rat :=
  let pre := renwickReadings.filterMap fun r => do
    let a ← r.preFirst
    let b ← r.preSecond
    return scaled a - scaled b
  let post := renwickReadings.map fun r => scaled r.postFirst - scaled r.postSecond
  mean (pre ++ post |>.map (·^2)) / 2

/-- Square root on a 0.0001 grid, for display only. -/
def root (x : Rat) : Rat :=
  let units := Nat.sqrt (x.num.natAbs * 100000000 / x.den)
  (units : Rat) / 10000

def crossoverCorrelation : Rat :=
  let a := bonafigliaSprint.map VisitPair.change
  let b := bonafigliaEndurance.map VisitPair.change
  let x := mean a
  let y := mean b
  let covariance := mean (List.zipWith (fun p q => (p-x)*(q-y)) a b)
  let va := mean (a.map fun p => (p-x)^2)
  let vb := mean (b.map fun q => (q-y)^2)
  let magnitude := root (covariance^2 / (va * vb))
  if covariance < 0 then -magnitude else magnitude

def fmt (x : Rat) := DiabetesLong.decimal 3 x

def sd (variance : Rat) : String := fmt (root variance)

def Score.line (s : Score) : String :=
  s!"  {s.train} → {s.test} | {s.model.label} | n={s.n}, mean predicted {fmt s.meanPredicted}, " ++
  s!"observed {fmt s.meanObserved}, MAE {fmt s.mae}, RMSE {sd s.mse}, bias {fmt s.bias}, " ++
  s!"80th-percentile residual band ±{fmt s.radius}, {s.hits}/{s.n} inside, " ++
  s!"{s.outsideBaselineRange} outside training baseline range"

def observedLine (study : Study) : String :=
  let ys := study.participants.map VisitPair.change
  s!"  {study.label} | n={ys.length}, mean {fmt (mean ys)}, SD {sd (sampleVariance ys)}, " ++
  s!"range {fmt (ys.min?.getD 0)} to {fmt (ys.max?.getD 0)}"

def summaryLines : List String :=
  ["Aerobic training and pre/post relative peak oxygen uptake (mL/kg/min)",
   "Observed participant changes"] ++ groups.map observedLine ++
  [s!"  Bonafiglia within-person SIT/endurance change correlation {fmt crossoverCorrelation}",
   s!"  Renwick sprint minus control mean change {fmt renwickControlAdjustedChange}, " ++
   s!"signed excess variance {fmt renwickExcessVariance} (squared units), " ++
   s!"duplicate-test noise SD {sd renwickDuplicateVariance}",
   "Whole-study holdout forecasts, including the 24-week treadmill stress test"] ++ transfers.map Score.line ++
  (demographicScores.toList.map fun d =>
    s!"  de Lannoy 5-fold (n={d.n}) | baseline + arm MAE {fmt d.baselineMAE}, RMSE {sd d.baselineMSE}; " ++
    s!"with age, sex and baseline activity MAE {fmt d.adjustedMAE}, RMSE {sd d.adjustedMSE}") ++
  ["  External folds omit the entire receiving study. Protocol dose and training background differ.",
   "  Age, sex and baseline activity are linked only in de Lannoy. Lifetime training histories are unavailable.",
   "  Observed spread includes test error and day-to-day variation. See docs/TRAINING_RESPONSE.md."]

def reportCsv : String :=
  let header := "kind,train,test,model,n,observed_mean,predicted_mean,observed_sd,observed_min,observed_max,bias,mae,rmse,residual_radius,residual_hits,outside_baseline_range,diagnostic_value"
  let observed := groups.map fun study =>
    let ys := study.participants.map VisitPair.change
    String.intercalate "," ["observed","",study.label,"",toString ys.length,fmt (mean ys),"",
      sd (sampleVariance ys),fmt (ys.min?.getD 0),fmt (ys.max?.getD 0),"","","","","","",""]
  let scores := transfers.map fun s =>
    String.intercalate "," ["transport",s.train,s.test,s.model.label,toString s.n,
      fmt s.meanObserved,fmt s.meanPredicted,"","","",fmt s.bias,fmt s.mae,sd s.mse,
      fmt s.radius,toString s.hits,toString s.outsideBaselineRange,""]
  let demographic := demographicScores.toList.flatMap fun d =>
    [("baseline_and_arm",d.baselineMAE,d.baselineMSE),
     ("baseline_arm_age_sex_activity",d.adjustedMAE,d.adjustedMSE)].map fun (model,mae,mse) =>
      String.intercalate "," (["within_study_cv","de Lannoy 2017","de Lannoy 2017",model,
        toString d.n] ++ List.replicate 6 "" ++ [fmt mae,sd mse] ++ List.replicate 4 "")
  let diagnostics := [
    ("Bonafiglia 2016 crossover","sit_endurance_change_correlation",fmt crossoverCorrelation),
    ("Renwick 2025 randomized","sprint_minus_control_mean_change",fmt renwickControlAdjustedChange),
    ("Renwick 2025 randomized","sprint_minus_control_variance",fmt renwickExcessVariance),
    ("Renwick 2025 randomized","duplicate_test_noise_sd",sd renwickDuplicateVariance)]
  let rows := diagnostics.map fun (study,key,value) =>
    String.intercalate "," (["diagnostic","",study,key] ++ List.replicate 12 "" ++ [value])
  String.intercalate "\n" ([header] ++ observed ++ scores ++ demographic ++ rows) ++ "\n"

#guard bonafigliaSprint.length == 21 && bonafigliaEndurance.length == 21
#guard (bonafigliaReadings.countP (·.sitFirst)) == 9
#guard renwickSprint.length == 17 && renwickControl.length == 20
#guard (renwickReadings.countP fun r => r.preFirst.isNone || r.preSecond.isNone) == 1
#guard (treadmillControl.participants.length,treadmillLow.participants.length,
  treadmillHigh.participants.length,treadmillIntense.participants.length) == (42,53,56,41)
#guard (deLannoyReadings.countP fun r => r.arm != .control && r.activityEpochs.isSome) == 137
#guard transfers.length == 12
#guard (transfers.filter (·.model == .baselineAdjusted)).map (·.hits) == [10,9,20,25]
#guard transfers.all fun x => x.train != x.test && x.hits ≤ x.n && 0 < x.radius
#guard decide (49/10 < renwickControlAdjustedChange ∧ renwickControlAdjustedChange < 5)

end NutriForm.Validation.TrainingResponse
