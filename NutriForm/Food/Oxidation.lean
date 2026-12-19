module
public import Std

/-! A rational, zero-order model for total polar compounds in sunflower frying
oil. TPC is a bulk degradation assay and includes more than oxidation products. -/
@[expose] public section
namespace NutriForm.Food.Oxidation

structure HeatStep where
  hours : Rat
  temperatureC : Rat
  /-- Mass fraction of fresh, same-batch oil in the blend after this step. -/
  freshFractionAfter : Rat
  deriving Repr, DecidableEq

def validStep (s : HeatStep) : Bool :=
  0 ≤ s.hours && 170 ≤ s.temperatureC && s.temperatureC ≤ 190 &&
    0 ≤ s.freshFractionAfter && s.freshFractionAfter ≤ 1

/-- Tables 1 and 4 of Ali et al. (2013). Only the six post-start readings
are outcomes. The fresh reading is given to both predictors. -/
structure CalibrationArm where
  name : String
  linoleicPct : Rat
  initial : Rat
  readings : List (Rat × Rat)
  deriving Repr

def calibrationArms : List CalibrationArm :=
  [⟨"regular sunflower", 62.29, 4.65,
      [(4, 6.94), (8, 10.88), (12, 13.25), (16, 16.10), (20, 19.69), (24, 24.40)]⟩,
   ⟨"high-oleic sunflower", 5.72, 4.96,
      [(4, 5.94), (8, 7.29), (12, 10.00), (16, 13.46), (20, 15.24), (24, 19.67)]⟩]

def fitSlope (arms : List CalibrationArm) : Rat :=
  let samples := arms.flatMap fun a => a.readings.map fun (h,tpc) => (h, tpc - a.initial)
  (samples.map fun (h, increase) => h * increase).sum /
    (samples.map fun (h, _) => h * h).sum

/-- Fixed fresh reading and a common least-squares rate across both oils. -/
def baselineRate : Rat := fitSlope calibrationArms

/-- Fit a rate for each measured composition and linearly interpolate between
them. The supplied composition is the fresh batch measurement. -/
def fittedCompositionRate (arms : List CalibrationArm) (linoleicPct : Rat) : Rat :=
  match arms with
  | [regular, highOleic] =>
    let highOleicRate := fitSlope [highOleic]
    let regularRate := fitSlope [regular]
    highOleicRate + (regularRate - highOleicRate) *
      (linoleicPct - highOleic.linoleicPct) / (regular.linoleicPct - highOleic.linoleicPct)
  | _ => fitSlope arms

def compositionRate (linoleicPct : Rat) : Rat := fittedCompositionRate calibrationArms linoleicPct

/-- Relative temperature response from the soybean oil zero-order TPC rates
in Chen et al. (2025), Table 1, normalized to the sunflower calibration
temperature. The cross-oil transfer is an empirical model assumption. -/
def heatFactor (temperatureC : Rat) : Rat :=
  let rate170 : Rat := 0.2656
  let rate180 : Rat := 0.7814
  let rate190 : Rat := 0.9350
  let rateAt185 := (rate180 + rate190) / 2
  let rate := if temperatureC ≤ 180 then
    rate170 + (rate180 - rate170) * (temperatureC - 170) / 10
  else
    rate180 + (rate190 - rate180) * (temperatureC - 180) / 10
  rate / rateAt185

def run (rateAt : Rat → Rat) (initialTPC linoleicPct : Rat) (steps : List HeatStep) :
    Option Rat := do
  guard (0 ≤ initialTPC && initialTPC ≤ 100 && 5.72 ≤ linoleicPct && linoleicPct ≤ 62.29 &&
    steps.all validStep)
  return steps.foldl (fun tpc s =>
    let heated := min 100 (tpc + s.hours * rateAt s.temperatureC)
    (1 - s.freshFractionAfter) * heated + s.freshFractionAfter * initialTPC) initialTPC

/-- Forecast final oil TPC in wt%, conditional on the supplied fresh-oil TPC,
fresh linoleic acid as % of fatty acids, and heating/replacement schedule.
Supported temperatures are 170–190 °C and supported linoleic values 5.72–62.29%.
Each step ends with well-mixed replacement by the same fresh oil. -/
def forecast (initialTPC linoleicPct : Rat) (steps : List HeatStep) : Option Rat :=
  run (fun t => compositionRate linoleicPct * heatFactor t) initialTPC linoleicPct steps

/-- Common rate, with the same fresh reading, replacement schedule and cap. -/
def baselineForecast (initialTPC linoleicPct : Rat) (steps : List HeatStep) : Option Rat :=
  run (fun _ => baselineRate) initialTPC linoleicPct steps

end NutriForm.Food.Oxidation
