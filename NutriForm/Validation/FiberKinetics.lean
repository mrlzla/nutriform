module
public import NutriForm.Insulin.FiberKinetics
public import NutriForm.Validation.FiberInteraction

@[expose] public section
namespace NutriForm.Validation.FiberKinetics

open NutriForm.Insulin
open NutriForm.Insulin.FiberKinetics
open FiberInteraction (Endpoint JuiceStudy)

structure OatArm where
  name : String
  viscosityCp : Rat
  halfMinutes : Rat
  deriving Repr, DecidableEq

/-- Wolever 2020 Tables 1 and 4. Both arms were excluded from the fit
and come from the same crossover as the two calibration arms. -/
def oatExcluded : List OatArm := [⟨"Cream of rice", 36, 105⟩, ⟨"2 g oat β-glucan", 1080, 130⟩]

def OatArm.predictedHalfSquared (x : OatArm) : Rat :=
  halfTimeSquared oatLowHalfTime (viscosityIndex x.viscosityCp)

def endpointMass (endpoint : Endpoint) (a : Matrix.Absorption) : Rat :=
  match endpoint with
  | .peak => a.bins.headD 0
  | .area2h => a.bins.sum

def massContrast (s : Settings) (endpoint : Endpoint) (row : Matrix.PeakContrast) : Rat :=
  endpointMass endpoint (absorb s row.processing row.grams) -
    endpointMass endpoint (absorb s row.control row.grams)

def areaSlope (s : Settings) : Rat :=
  FiberInteraction.training.glucose.contrast .area2h / massContrast { s with viscosityOverride := none } .area2h Matrix.trainPomace

def predict (s : Settings) (endpoint : Endpoint) (row : Matrix.PeakContrast) : Rat :=
  massContrast s endpoint row * (match endpoint with
    | .peak => Matrix.peakSlope
    | .area2h => areaSlope s)

structure JuiceRow where
  study : JuiceStudy
  arms : Matrix.PeakContrast
  deriving Repr

def juiceExcluded : List JuiceRow :=
  [⟨FiberInteraction.guzmanHoldout, Matrix.guzmanHoldout[1]⟩,
   ⟨FiberInteraction.huangHoldout, Matrix.huangHoldout⟩]

def shares : List Rat := [0, 1/2, 1]

def juiceScore (endpoint : Endpoint) : String :=
  let results := juiceExcluded.map fun row =>
    let observed := row.study.glucose.contrast endpoint
    let forecasts := shares.map fun share => predict { gastricShare := share } endpoint row.arms
    s!"  {row.study.name}: {FiberInteraction.formatNumbers (observed :: forecasts)}"
  let baselines : List (JuiceRow → Rat) :=
    [fun _ => 0, fun row => row.study.forecast endpoint 0]
  let forecasts := baselines ++ shares.map fun share row =>
    predict { gastricShare := share } endpoint row.arms
  let errors := forecasts.map fun forecast =>
    (juiceExcluded.map fun row =>
      FiberInteraction.absoluteError (forecast row) (row.study.glucose.contrast endpoint)).sum /
    juiceExcluded.length
  String.intercalate "\n" results ++
    s!"\n  MAE (no effect / additive / intestine / split / stomach): {FiberInteraction.formatNumbers errors}"

def OatArm.predictedHalfMinutes (x : OatArm) : Rat :=
  (Nat.sqrt (10000 * x.predictedHalfSquared).floor.toNat : Rat) / 100

def oatScore : String :=
  let lines := oatExcluded.map fun x =>
    s!"  {x.name}: {FiberInteraction.formatNumbers [x.predictedHalfMinutes, x.halfMinutes, oatLowHalfTime]}"
  let forecasts : List (OatArm → Rat) := [OatArm.predictedHalfMinutes, fun _ => oatLowHalfTime]
  let errors := forecasts.map fun forecast =>
    (oatExcluded.map fun x => FiberInteraction.absoluteError (forecast x) x.halfMinutes).sum /
    oatExcluded.length
  String.intercalate "\n" lines ++
    s!"\n  MAE (viscosity / fixed): {FiberInteraction.formatNumbers errors} min"

def summary : String :=
  "Fiber kinetics: gastric delivery and 30-minute apparent intestinal uptake\n" ++
    "Oat viscosity calibrated on matched 4 g low-MW and intact β-glucan arms (107 and 285 min).\n" ++
    "Excluded arms from the same trial, half-time min (predicted / observed / fixed).\n" ++ oatScore ++
    "\nOrange juice fit: Guzman Study 1; gastric share is unidentified.\n" ++
    "Excluded juice Cmax (mg/dL), observed / intestine / split / stomach\n" ++ juiceScore .peak ++
    "\nExcluded juice iAUC (mg·min/dL), observed / intestine / split / stomach\n" ++
    juiceScore .area2h ++
    s!"\nIndependent HPP juice Cmax stress test (observed / predicted): " ++
    FiberInteraction.formatNumbers [Matrix.hppHoldout.observed, predict {} .peak Matrix.hppHoldout] ++
    "\nPOCUS at 120 min: >97% pulp-free and 93.9% with pulp below 1.5 mL/kg. " ++
    "This volume threshold does not measure carbohydrate delivery."

end NutriForm.Validation.FiberKinetics
