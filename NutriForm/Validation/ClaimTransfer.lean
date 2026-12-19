module
public import NutriForm.ClaimLibrary

/-! Retrospective forecasting from specific human comparisons. A family
    explicitly declares the extrapolation. Reviews stay outside these fits.
    A claim decision and a prediction of a different trial are separate. -/
@[expose] public section
namespace NutriForm.Validation.ClaimTransfer
open Evidence ClaimEvaluation

structure Family where
  id : String
  topic : Topic
  endpoint : String
  outcome : Outcome
  scale : Scale
  training : List String
  excluded : List String
  assumption : String
  deriving Repr

def families : List Family := [
  ⟨"sugar",.insulin,"Glucose / fructose fasting insulin",.marker,.meanRatio,
    ["fasting-aeberli"],["fasting-kuzma"],
    "Assume the ratio transfers from 3 weeks to 8 days at a different dose. Fasting insulin cannot establish clamp resistance."⟩,
  ⟨"fat-type",.insulin,"SFA minus MUFA insulin sensitivity change",.marker,.percentagePoints,
    ["kanwu"],["risck"],
    "Transfer between different populations, menus and durations. RISCK high-GI contrast uses displayed Table 2 arm means."⟩,
  ⟨"lifestyle",.insulin,"Combined lifestyle / control diabetes incidence",.event,.rateRatio,
    ["dps"],["dpp","da-qing"],
    "Ratios of unadjusted reported rates. Different intervention packages, populations and follow-up. Da Qing randomized clinics."⟩,
  ⟨"walking",.insulin,"Walking breaks / sitting glucose iAUC",.marker,.meanRatio,
    ["walk-dunstan"],["walk-dempsey"],
    "Same fraction of time walking. Meals, windows and diabetes status differ."⟩,
  ⟨"sleep",.insulin,"Short / normal sleep clamp glucose production",.marker,.meanRatio,
    ["sleep-donga"],["sleep-rao"],
    "Direct one-night ratio transferred to five nights. Clamp protocols and normal sleep windows differ."⟩,
  ⟨"heart",.cardiovascular,"Modified fat / usual diet coronary death risk",.event,.riskRatio,
    ["oslo-chd"],["sydney-chd"],
    "Stress test across different intervention packages and follow-up periods after coronary events. No trial review enters the fit."⟩,
  ⟨"spf",.sunlight,"Day-one excess worse sunburn on SPF 50+ side",.skin,.percentagePoints,
    ["vail-spf"],["beach-spf"],
    "Same two formulations. Mountain to beach, different exposure, body sites and application. Ratings include ties."⟩,
  ⟨"meat",.meat,"Plant alternatives minus animal meat LDL-C",.marker,.mgDL,
    ["swap-meat"],["toh","food-1"],
    "Compare phase-end differences with a difference in changes. Products, background diet and duration differ."⟩,
  ⟨"plants",.plants,"Vegan minus comparison diet LDL-C change",.marker,.mgDL,
    ["vegan-diabetes","vegan-habitual"],["vegan-med","twins-ldl"],
    "Different active and habitual comparators, energy changes, medications and durations. A diet-package test."⟩,
  ⟨"macros",.macros,"Low-fat minus low-carb 12-month weight change",.weight,.kg,
    ["stern","bazzano"],["dietfits"],
    "Diets specified different targets and energy advice. Twelve-month weight is the sole objective in this test."⟩,
  ⟨"keto",.keto,"Very-low-carb high-SFA minus control LDL-C",.marker,.mmolL,
    ["brinkworth"],["buren"],
    "From a one-year weight-loss program to a four-week crossover. Different cohorts, adherence and comparators. No ketosis or event inference."⟩
]

structure Observation where
  id : String
  cohort : String
  value : Rat
  deriving Repr

/-- Only LDL-C is converted. Use 0.0259 mmol/L per mg/dL per the Kahleova
    report. Family membership is curated, not inferred from matching units. -/
def observation (f : Family) (id : String) : Option Observation := do
  let e ← ClaimEvaluation.find? id
  let r := e.record
  guard (e.valid && r.topic == f.topic && e.outcome == f.outcome &&
    (r.source.design == .trial || r.source.design == .crossover))
  let v := r.estimate.value
  if r.scope.scale == f.scale then return ⟨id,e.cohort,v⟩
  guard (["toh","vegan-habitual"].contains id && f.scale == .mgDL && r.scope.scale == .mmolL)
  return ⟨id,e.cohort,v*10000/259⟩

structure Fit where
  nullValue : Rat
  average : Rat
  cautious : Rat
  train : List String
  deriving Repr

/-- Unit study weights and one extra unit of weight at the scale's null.
    This is fixed regularization. No held-out values determine its strength. -/
def fit (nullValue : Rat) (rows : List Observation) : Option Fit := do
  let ids := rows.map (·.cohort)
  guard (!ids.isEmpty && ids.eraseDups.length == ids.length && !ids.contains "")
  let total := (rows.map (·.value)).sum
  return ⟨nullValue,total / rows.length,(total+nullValue)/(rows.length+1),ids⟩

structure Forecast where
  model : Fit
  test : Observation
  deriving Repr

def held (model : Fit) (test : List Observation) : Option (List Forecast) := do
  let ids := test.map (·.cohort)
  guard (!ids.isEmpty && ids.eraseDups.length == ids.length &&
    !(ids.any model.train.contains) && !ids.contains "")
  return test.map (Forecast.mk model)

def evaluateFamily (f : Family) (rotation := false) : Option (List Forecast) := do
  guard (families.any fun known => known.id == f.id && known.training == f.training &&
    known.excluded == f.excluded && known.endpoint == f.endpoint && known.scale == f.scale)
  let train ← f.training.mapM (observation f)
  let m ← fit f.scale.nullValue train
  let test ← f.excluded.mapM (observation f)
  let fixed ← held m test
  if !rotation then return fixed
  let all := train ++ test
  let folds ← all.mapM fun t => do
    let model ← fit f.scale.nullValue (all.filter (·.cohort != t.cohort))
    held model [t]
  return folds.flatten

structure Metrics where
  n : Nat
  nullMAE : Rat
  averageMAE : Rat
  cautiousMAE : Rat
  wins : Nat
  ties : Nat
  sameSign : Nat
  deriving Repr

def score (rows : List Forecast) : Option Metrics := do
  guard (!rows.isEmpty)
  let err := fun (f : Fit → Rat) (row : Forecast) => (f row.model - row.test.value).abs
  let mae := fun which => (rows.map (err which)).sum / rows.length
  let wins := rows.filter fun r => err Fit.cautious r < err Fit.average r
  let ties := rows.filter fun r => err Fit.cautious r == err Fit.average r
  let signs := rows.filter fun r =>
    (r.model.cautious-r.model.nullValue)*(r.test.value-r.model.nullValue) > 0
  return ⟨rows.length,mae Fit.nullValue,mae Fit.average,mae Fit.cautious,
    wins.length,ties.length,signs.length⟩

/-- Shared participants cannot occupy opposite sides of the primary split,
    even across families. Rotations are repeated analyses of these same data. -/
def splitValid : Bool := Id.run do
  let some rows := families.mapM (fun t => evaluateFamily t) | return false
  let training := rows.flatten.flatMap (·.model.train)
  let test := rows.flatten.map (·.test.cohort)
  return validLibrary && (families.map (·.id)).eraseDups.length == families.length &&
    topics.all (fun t => families.any (·.topic == t)) &&
    test.eraseDups.length == test.length && !(test.any training.contains)

/-- Family-level transport diagnostic. Compare all estimates and published
    intervals on the same oriented scale. No pooled effect or CI is inferred. -/
structure Agreement where
  direction : Direction
  studies : Nat
  same : Nat
  intervals : Nat
  separated : Nat
  status : String
  deriving Repr

def agreement (f : Family) (margin : Rat := 0) : Option Agreement := do
  guard (margin ≥ 0)
  let forecasts ← evaluateFamily f
  let m := (← forecasts.head?).model
  guard (m.average != m.nullValue)
  let d := if m.average < m.nullValue then Direction.lower else Direction.higher
  let ids := f.training ++ f.excluded
  let rows ← ids.mapM fun id => do
    let a ← ClaimEvaluation.find? id
    let r := a.record
    let coefficient : Rat := if r.scope.scale == f.scale then 1 else 10000/259
    let result := evaluate a ⟨r.scope,d,.randomized,margin/coefficient,0⟩
    let shift ← result.shift
    return (coefficient*shift,result.status)
  let same := (rows.filter (·.1 > margin)).length
  let intervals := (rows.filter (·.2 != .pointOnly)).length
  let separated := (rows.filter (·.2 == .supports)).length
  let status := if rows.any (·.1 < 0) then "direction reverses across studies"
    else if same < rows.length then "at least one estimate does not clear the margin"
    else if separated == rows.length then "all entered intervals clear the margin"
    else if separated < intervals then "estimates agree but interval evidence is mixed or inconclusive"
    else "estimates agree but contrast intervals are missing"
  return ⟨d,rows.length,same,intervals,separated,status⟩

end NutriForm.Validation.ClaimTransfer
