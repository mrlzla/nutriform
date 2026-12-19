module
public import NutriForm.Insulin.Matrix

/-! Held-out glucose contrasts for added orange pomace fiber. Predictions are
endpoint-specific and conditional on the specified carbohydrate exposure. -/
@[expose] public section
namespace NutriForm.Validation.FiberInteraction

open NutriForm.Insulin

inductive Endpoint where
  | peak | area2h
  deriving Repr, DecidableEq

/-- Arm means in a matched-serving crossover. Glucose concentrations are in
mg/dL and 2-hour glucose iAUC is in mg·min/dL. -/
structure Glucose where
  pomacePeak : Rat
  controlPeak : Rat
  pomaceArea2h : Rat
  controlArea2h : Rat
  deriving Repr, DecidableEq

def Glucose.contrast (g : Glucose) : Endpoint → Rat
  | .peak => g.pomacePeak - g.controlPeak
  | .area2h => g.pomaceArea2h - g.controlArea2h

structure JuiceStudy where
  name : String
  registry : String
  completers : Nat
  availableCarbGrams : Rat
  addedPomaceFiberGrams : Rat
  glucose : Glucose
  deriving Repr, DecidableEq

/-- Guzman et al. (2021), PMID 33704466, Tables 1 and 3 and Results. Study 1
used serum. The authors use 19.3 g of sugars to estimate available carbohydrate. -/
def training : JuiceStudy :=
  ⟨"Guzman Study 1", "NCT04369716", 17, Matrix.trainPomace.grams, 5,
    ⟨Matrix.trainPomace.armMgDl, Matrix.trainPomace.controlMgDl, 825, 920⟩⟩

/-- Guzman et al. (2021), Tables 1 and 3 and Results. Study 2 used plasma
from different participants at a different site. -/
def guzmanHoldout : JuiceStudy :=
  ⟨"Guzman Study 2", "NCT03685201", 45, 193/10, 5, ⟨128, 136, 892, 974⟩⟩

/-- Huang et al. (2019), PMID 31462629, Table 1 and Results. A separate
plasma study whose iAUC data informed the Guzman Study 1 sample size. -/
def huangHoldout : JuiceStudy :=
  let mgDlPerMmolL : Rat := 180156/10000
  ⟨"Huang 2019", "NCT02962375", 10, Matrix.huangHoldout.grams, 5,
    ⟨Matrix.huangHoldout.armMgDl, Matrix.huangHoldout.controlMgDl,
      (135/10) * mgDlPerMmolL, (485/10) * mgDlPerMmolL⟩⟩

def juiceHoldouts : List JuiceStudy := [guzmanHoldout, huangHoldout]

/-- A one-parameter family anchored to the endpoint's Guzman Study 1
contrast. Weight 0 is additive fiber; weight 1 is fiber × carbohydrate.
Weights in [0,1] represent nonnegative shares of these two mechanisms in
an attenuation model. The observed anchor alone leaves the weight free. -/
def predict (endpoint : Endpoint) (doseWeight carbGrams addedFiberGrams : Rat) : Rat :=
  training.glucose.contrast endpoint * (addedFiberGrams / training.addedPomaceFiberGrams) *
    ((1 - doseWeight) + doseWeight * carbGrams / training.availableCarbGrams)

def JuiceStudy.forecast (s : JuiceStudy) (endpoint : Endpoint) (doseWeight : Rat) : Rat :=
  predict endpoint doseWeight s.availableCarbGrams s.addedPomaceFiberGrams

def absoluteError (prediction observed : Rat) : Rat :=
  max (prediction - observed) (observed - prediction)

/-- An empty collection has no MAE. Each supplied study contributes one
within-cohort contrast for the chosen endpoint. -/
def mae (rows : List JuiceStudy) (endpoint : Endpoint)
    (forecast : JuiceStudy → Rat) : Option Rat :=
  if rows.isEmpty then none else
    some ((rows.map fun row => absoluteError (forecast row) (row.glucose.contrast endpoint)).sum /
      rows.length)

/-- Chen et al. (2017), PMID 28208806, §2.3 and Tables 1 and 3. Both arms
come from the same NCT02112851 crossover (34 completers), with one placebo
mean. The carbohydrate quantities below are the paper's reported totals. -/
structure ChenArm where
  addedPomaceFiberGrams : Rat
  peakMgDl : Rat
  deriving Repr, DecidableEq

def chenLow : ChenArm := ⟨255/100, 1321/10⟩
def chenHigh : ChenArm := ⟨548/100, 1273/10⟩
def chenPlaceboPeakMgDl : Rat := 1366/10

def ChenArm.contrast (arm : ChenArm) : Rat := arm.peakMgDl - chenPlaceboPeakMgDl

def chenBeverageCarbGrams : Rat := 612/100
def chenBreakfastWithBeverageCarbGrams : Rat := 7012/100

/-- Three peak forecasts form a meal-transfer sensitivity check. The two
proportional curves use different exposures, substituting reported carbohydrate
in the absence of matched available-carbohydrate measurements. -/
def ChenArm.forecasts (arm : ChenArm) : List Rat :=
  [predict .peak 0 chenBeverageCarbGrams arm.addedPomaceFiberGrams,
   predict .peak 1 chenBeverageCarbGrams arm.addedPomaceFiberGrams,
   predict .peak 1 chenBreakfastWithBeverageCarbGrams arm.addedPomaceFiberGrams]

def formatNumbers (values : List Rat) : String :=
  String.intercalate " / " (values.map Matrix.reportNumber)

def juiceScore (endpoint : Endpoint) (label : String) : String :=
  let rows := juiceHoldouts.map fun row =>
    let forecasts := formatNumbers
      [row.glucose.contrast endpoint, row.forecast endpoint 0, row.forecast endpoint 1]
    s!"  {row.name} ({Matrix.reportNumber row.availableCarbGrams} g carb) {forecasts}"
  let errors := [mae juiceHoldouts endpoint (fun _ => 0),
    mae juiceHoldouts endpoint (fun row => row.forecast endpoint 0),
    mae juiceHoldouts endpoint (fun row => row.forecast endpoint 1)]
  let score := String.intercalate " / " (errors.map fun e =>
    e.elim "n/a" Matrix.reportNumber)
  s!"{label}, observed / additive / proportional\n" ++ String.intercalate "\n" rows ++
    s!"\n  Holdout MAE, zero effect / additive / proportional: {score}"

def summary : String :=
  let chenResults := [chenLow, chenHigh].map fun arm =>
    s!"  {Matrix.reportNumber arm.addedPomaceFiberGrams} g fiber " ++
      formatNumbers (arm.contrast :: arm.forecasts)
  "Orange pomace × carbohydrate, pomace arm minus matched control\n" ++
    "Calibrated on Guzman Study 1 (19.30 g carb, 5 g added pomace fiber).\n" ++
    juiceScore .peak "Glucose Cmax (mg/dL)" ++ "\n" ++
    juiceScore .area2h "Glucose 0–2 h iAUC (mg·min/dL)" ++ "\n" ++
    "Chen mixed-meal Cmax transfer (mg/dL), observed / additive / proportional " ++
    "(beverage) / proportional (whole breakfast). Both arms share one cohort and placebo.\n" ++
    String.intercalate "\n" chenResults ++ "\n" ++
    "Only Huang varies carbohydrate among the juice holdouts, across cohorts. " ++
    "The interaction is unidentified by the calibration and lacks a within-cohort dose test."

end NutriForm.Validation.FiberInteraction
