module
public import NutriForm.Insulin.DoseResponse
public import NutriForm.Validation.HFCSInteraction

/-! Acute signed 0–60 minute glucose iAUC, mmol·min/L. -/
@[expose] public section
namespace NutriForm.Validation.DoseResponse

open NutriForm.Insulin.DoseResponse
open HFCSInteraction

/-- Meyer-Gerspach et al. 2016, lean arms. Trapezoidal signed iAUC from
published raw participant glucose at 0, 15, 30, 45, and 60 min. -/
def leanWater : Rat := -51/16
def lean10 : Rat := 81/2
def lean25 : Rat := 1317/16
def lean75 : Rat := 1493/16

/-- Water-subtracted interpolation of the lean glucose arms.
The last observed level is held beyond 75 g. -/
def interpolate (water low medium high g : Rat) : Rat :=
  (low - water) * ramp g 0 10 +
    (medium - low) * ramp g 10 15 +
    (high - medium) * ramp g 25 50

def glucoseShape := interpolate leanWater lean10 lean25 lean75

/-- Shape blend: zero is linear, one is the calibrated glucose curve.
The blend preserves the Yau 36 g pure-glucose anchor. -/
def glucoseRelative (curve : Rat → Rat) (blend g : Rat) : Rat :=
  let w := NutriForm.Insulin.Dynamics.bounded 1 blend
  (1-w) * max 0 g / pureDose + w * curve g / curve pureDose

/-- Three Yau arms set the water intercept and pure-sugar scales. The optional
mixed residual uses the fourth arm, scaled by a product of the available
glucose response and absorbed fructose. The coefficient is phenomenological. -/
def predictCurve (curve : Rat → Rat) (uptake : Rat → Rat → Rat) (y : TrainingMeans) (blend : Rat)
    (mixedResidual : Bool) (g f : Rat) : Rat :=
  let gRel := glucoseRelative curve blend g
  let fRel := uptake g f / uptake 0 pureDose
  let gMid := glucoseRelative curve blend mixedDose
  let fMid := uptake mixedDose mixedDose / uptake 0 pureDose
  let gGain := y.glucose - y.water
  let fGain := y.fructose - y.water
  let residual := y.freeMixture - (y.water + gGain * gMid + fGain * fMid)
  y.water + gGain * gRel + fGain * fRel +
    if mixedResidual then residual * gRel * fRel / (gMid * fMid) else 0

def predictUsing := predictCurve glucoseShape
def predictFrom := predictUsing absorbedFructose

def predictWith := predictFrom yau

def predict (g f : Rat) : Rat := predictWith 1 true g f

def holdouts : List Holdout := [patterson (55/100), le]

def meanError (hs : List Holdout) (model : Rat → Rat → Rat) : Rat :=
  ((hs.map fun h => h.absoluteError (model h.glucoseGrams h.fructoseGrams)).sum) / hs.length

def models : List (String × (Rat → Rat → Rat)) :=
  [("Pure-arm additive", (fitAdditive yau).predict),
   ("Four-arm additive LS", (fitAdditiveLeastSquares yau).predict),
   ("Bilinear interaction", (fitInteraction yau).predict),
   ("Dose-linear interaction", (fitInteraction yau).predictDoseLinear),
   ("Separate curved responses", (fitInteraction yau).predictSeparate),
   ("Calibrated dose curves, no mixed residual", predictWith 1 false),
   ("Calibrated glucose, complete fructose absorption + mixed residual",
     predictUsing (fun _ f => max 0 f) yau 1 true),
   ("Calibrated dose curves + mixed residual", predict)]

def report (entry : String × (Rat → Rat → Rat)) : String :=
  let fmt := CLI.IR.fmt
  let cell := fun (h : Holdout) =>
    let prediction := entry.2 h.glucoseGrams h.fructoseGrams
    s!"{fmt prediction} (error {fmt (h.absoluteError prediction)})"
  s!"{entry.1} | {String.intercalate " | " (holdouts.map cell)} | {fmt (meanError holdouts entry.2)}"

def sensitivity (h : Holdout) : String :=
  let values := ([0, 1/2, 1] : List Rat).map fun w =>
    CLI.IR.fmt (predictWith w true h.glucoseGrams h.fructoseGrams)
  String.intercalate ", " values

def obeseGlucoseTransfer : List (Rat × Rat) := [(10, 265/8), (25, 1491/16), (75, 1203/8)]

def obeseMeanError (model : Rat → Rat) : Rat :=
  (obeseGlucoseTransfer.map fun (dose, area) => ((model dose) - area).abs).sum /
    obeseGlucoseTransfer.length

def summary : String :=
  let fmt := CLI.IR.fmt
  "Dose-response transfer | signed 0–60 min glucose iAUC in mmol·min/L\n" ++
  s!"Model | Patterson lean, observed {fmt (patterson (55/100)).observed} | " ++
  s!"Le adults, observed {fmt le.observed} | Mean absolute error\n" ++
  String.intercalate "\n" (models.map report) ++ "\n" ++
  "Glucose shape blend (linear, midpoint, calibrated), with mixed residual refit at each weight:\n" ++
  s!"  Patterson {sensitivity (patterson (55/100))}; Le {sensitivity le}.\n" ++
  "Patterson fructose-share sensitivity (50%, 55%, 60%) with calibrated shape:\n  " ++
  String.intercalate ", " (([1/2, 55/100, 6/10] : List Rat).map fun share =>
    let h := patterson share
    fmt (predict h.glucoseGrams h.fructoseGrams)) ++ "\n" ++
  s!"Glucose-only transfer to the obese cohort of Meyer-Gerspach (10, 25, 75 g), " ++
  s!"using its paired lean cohort for calibration: MAE {fmt (obeseMeanError (fun g => leanWater + glucoseShape g))} " ++
  s!"versus {fmt (obeseMeanError (fun g => leanWater + (lean75-leanWater) * g / 75))} for a line through the lean water and 75 g arms."

end NutriForm.Validation.DoseResponse
