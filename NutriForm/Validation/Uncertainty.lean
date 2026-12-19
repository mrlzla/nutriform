module
public import NutriForm.Validation.Calibration
public import NutriForm.Validation.DoseResponse

/-! Holdouts are scored after all settings have been fixed by Calibration.
One row is one prediction, not an independent trial. -/
@[expose] public section
namespace NutriForm.Validation.Uncertainty
open Interactions Calibration Insulin.Drinks

structure Case where
  study : String
  arm : String
  dose : Exposure
  observed : Rat
  deriving Repr

/-- NCT02974478. Both papers describe the same crossover, including
the same between-meal OJ period. Use its more precisely reported change once. -/
def germanJuice : Exposure := ⟨4/5 * (33 + 33/2)/100,4/5 * (34 + 33/2)/100⟩
def germanCola : Exposure := ⟨4/5 * (41 + 20/2)/100,4/5 * (39 + 20/2)/100⟩
def german : List Case :=
  [⟨"Hohenheim","OJ with meals",germanJuice,7/100⟩,
   ⟨"Hohenheim","OJ between meals",germanJuice,-89/100⟩,
   ⟨"Hohenheim","cola between meals",germanCola,-8/10⟩]

def price : List Case :=
  [⟨"Price","OJ",orange false,Pilot.orangeMatsuda⟩,
   ⟨"Price","sucrose",exposure .sucrose,Pilot.sucroseMatsuda⟩]

/-- Alternative recipe/dose reading from the meal-timing report. -/
def alternateGerman : Exposure :=
  let dose := 4/5 * (4 * 89/10) / 43
  ⟨dose * 43/89, dose * 46/89⟩

structure Score where
  study : String
  arm : String
  observed : Rat
  fitted : Estimate
  deriving Repr

def Score.error (r : Score) := (r.fitted.center - r.observed).abs

def mae (rows : List Score) : Option Rat := do
  guard (!rows.isEmpty)
  return (rows.map Score.error).sum / rows.length

def evaluate (s : Spec) (cases : List Case) : Option (List Score) := do
  let b ← fitDavis s
  let vs := davis.map (·.variance s.rho)
  cases.mapM fun r => do
    let pred ← b.estimate (s.shape.design r.dose) vs
    return ⟨r.study,r.arm,r.observed,pred⟩

/-- Difference the features before propagating errors. The model
predictions share coefficients and may be perfectly correlated. -/
def contrast (s : Spec) (x y : Exposure) : Option Estimate := do
  let b ← fitDavis s
  let z := List.zipWith (· - ·) (s.shape.design x) (s.shape.design y)
  b.estimate z (davis.map (·.variance s.rho))

def matsudaRows (s : Spec) := evaluate s (price ++ german)

namespace FirstHour
open HFCSInteraction Calibration.Acute

def units : List TrainingMeans :=
  [⟨1,0,0,0⟩,⟨0,1,0,0⟩,⟨0,0,1,0⟩,⟨0,0,0,1⟩]

def propagated (f : TrainingMeans → Rat) (rho : Rat) : Estimate :=
  let scaled := List.zipWith (fun a y => a * f y) sd units
  ⟨f yau,variance scaled rho⟩

/-- With a fixed external absorption and dose curve the fitted readout
is linear in the four Yau means. -/
def nonlinear (g f rho : Rat) : Estimate :=
  propagated (fun y => DoseResponse.predictFrom y 1 true g f) rho

def trial (h : Holdout) (rho : Rat) : Option (List (String × Estimate)) := do
  guard (0 ≤ rho ∧ rho ≤ 1)
  let x : Exposure := ⟨h.glucoseGrams,h.fructoseGrams⟩
  let k ← halfDose yau
  return [("additive",← estimate .additive false x rho),
    ("weighted",← estimate .additive true x rho),
    ("bilinear",← estimate .product false x rho),
    ("saturating",← estimate (.separate k) false x rho),
    ("dose curves", nonlinear x.x x.y rho)]

def rows (rho : Rat) : Option (List (String × Score)) := do
  let studies := [("Patterson",patterson (55/100)),("Le",le)]
  let xs ← studies.mapM fun (name,h) => do
    let ys ← trial h rho
    return ys.map fun (label,a) => (label, Score.mk name "HFCS" h.observed a)
  return xs.flatten

end FirstHour
end NutriForm.Validation.Uncertainty
