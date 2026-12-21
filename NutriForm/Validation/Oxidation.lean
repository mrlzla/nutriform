module
public import NutriForm.Food.Oxidation
public import NutriForm.Numbers
public import NutriForm.Validation.Benchmark

@[expose] public section
namespace NutriForm.Validation.Oxidation

open NutriForm.Food.Oxidation
open NutriForm.Validation.Benchmark

structure Trial where
  study : String
  arm : String
  temperatureC : Rat
  linoleicPct : Rat
  initial : Rat
  hours : Rat
  observed : Rat
  hoursRadius : Rat := 0
  deriving Repr

def Trial.prediction (t : Trial) : Option Rat :=
  forecast t.initial t.linoleicPct [⟨t.hours, t.temperatureC, 0⟩]

def calibration : List Trial :=
  calibrationArms.flatMap fun a =>
    a.readings.map fun (h,tpc) => ⟨"Ali et al. 2013", a.name ++ " / " ++ toString h ++ " h",
      185, a.linoleicPct, a.initial, h, tpc, 0⟩

/-- This in-sample discrepancy envelope is descriptive and has no assigned
probability of covering new observations. -/
def calibrationRadius : Rat :=
  (calibration.filterMap fun t => t.prediction.map fun p => (p - t.observed).abs).foldl max 0

def Trial.row (t : Trial) : Option Row := do
  let predicted ← t.prediction
  let baseline ← baselineForecast t.initial t.linoleicPct [⟨t.hours, t.temperatureC, 0⟩]
  let low ← forecast t.initial t.linoleicPct [⟨t.hours - t.hoursRadius, t.temperatureC, 0⟩]
  let high ← forecast t.initial t.linoleicPct [⟨t.hours + t.hoursRadius, t.temperatureC, 0⟩]
  return ⟨t.study, t.arm, t.observed, baseline, predicted, max 0 (low - calibrationRadius),
    min 100 (high + calibrationRadius)⟩

def askinKayaArm (name : String) (linoleicPct initial : Rat) (observations : List Rat) :
    List Trial :=
  observations.zipIdx.map fun (observed, i) =>
    let hours := 7 * (i + 1)
    ⟨"Aşkın and Kaya 2020", name ++ " / " ++ toString hours ++ " h",
      180, linoleicPct, initial, hours, observed, 0⟩

/-- Aşkın and Kaya, Tables 1 and 5. All positive-time sunflower readings. -/
def askinKaya : List Trial :=
  askinKayaArm "regular sunflower" 54.30 7.50 [11.25, 15.25, 21, 24.75, 30.25] ++
    askinKayaArm "oleic sunflower" 15.40 4.00 [8, 13.25, 20.50, 27.75, 31.50]

/-- Holgado et al., Tables 1, 3 and 5. Use nominal elapsed hot time at
reported stopping cycles (half-hour cycles, 17–18 midpoint for HOSO).
The measured stopping cycle is supplied as a horizon, so scores are for
TPC at that horizon and do not test forecasting the stopping cycle. -/
def holgado : List Trial :=
  [⟨"Holgado et al. 2021", "SO1 / last cycle", 175, 56.56, 4.0, 4.5, 25.8, 0⟩,
   ⟨"Holgado et al. 2021", "SO2 / last cycle", 175, 58.70, 4.1, 4.5, 25.0, 0⟩,
   ⟨"Holgado et al. 2021", "SO3 / last cycle", 175, 60.00, 4.0, 4.5, 25.7, 0⟩,
   ⟨"Holgado et al. 2021", "HOSO1 / last cycle", 175, 10.15, 3.7, 8.75, 25.5, 0.25⟩,
   ⟨"Holgado et al. 2021", "HOSO2 / last cycle", 175, 12.31, 3.6, 8.75, 25.0, 0.25⟩,
   ⟨"Holgado et al. 2021", "HOSO3 / last cycle", 175, 9.56, 3.2, 8.75, 26.0, 0.25⟩]

def suite : Suite :=
  { name := "sunflower-oil-tpc"
    endpoint := "total polar compounds in oil after heating"
    unit := "percentage points (wt% of oil)"
    baselineName := "fresh TPC plus shared hours-only rate"
    mechanismName := "fresh TPC plus linoleic- and temperature-dependent rate"
    train := (calibration.mapM Trial.row).getD []
    test := ((askinKaya ++ holgado).mapM Trial.row).getD []
    assumptions := "Ali 2013 heats oil without food. Chen 2025 soybean TPC slopes supply relative temperature multipliers. Held-out repeated potato frying transfers across laboratories and TPC methods. Holgado stopping horizons are nominal, with the midpoint for high-oleic oils. The bounds use the largest absolute training residual and the reported 17–18-cycle range for Holgado high-oleic oil." }

/-- Table 3 of Ali et al. (2013), p-anisidine value rather than TPC. -/
def anisidineArms : List CalibrationArm :=
  [⟨"regular sunflower", 62.29, 5.12,
      [(4, 50.01), (8, 61.12), (12, 75.87), (16, 89.72), (20, 93.58), (24, 94.90)]⟩,
   ⟨"high-oleic sunflower", 5.72, 3.35,
      [(4, 36.96), (8, 53.77), (12, 65.56), (16, 72.83), (20, 76.46), (24, 77.81)]⟩]

def anisidineCalibration : List Trial :=
  anisidineArms.flatMap fun a =>
    a.readings.map fun (h,y) => ⟨"Ali et al. 2013", a.name ++ " / " ++ toString h ++ " h",
      185, a.linoleicPct, a.initial, h, y, 0⟩

/-- Aşkın and Kaya Table 4, with the same arms, durations and composition inputs as TPC. -/
def anisidineTest : List Trial :=
  askinKayaArm "regular sunflower" 54.30 5.11 [42.11, 94.99, 138.70, 173.29, 190.48] ++
    askinKayaArm "oleic sunflower" 15.40 6.01 [50.40, 77.39, 91.26, 109.67, 118.74]

def anisidinePrediction (t : Trial) : Rat :=
  t.initial + t.hours * fittedCompositionRate anisidineArms t.linoleicPct

def anisidineRadius : Rat :=
  (anisidineCalibration.map fun t => (anisidinePrediction t - t.observed).abs).foldl max 0

def anisidineRow (t : Trial) : Row :=
  let predicted := anisidinePrediction t
  ⟨t.study, t.arm, t.observed, t.initial + t.hours * fitSlope anisidineArms, predicted,
    max 0 (predicted - anisidineRadius), predicted + anisidineRadius⟩

def anisidineSuite : Suite :=
  { name := "sunflower-oil-anisidine"
    endpoint := "p-anisidine value in oil after heating"
    unit := "p-anisidine value units"
    baselineName := "fresh p-anisidine value plus shared hours-only rate"
    mechanismName := "fresh p-anisidine value plus linoleic-dependent rate"
    train := anisidineCalibration.map anisidineRow
    test := anisidineTest.map anisidineRow
    assumptions := "p-Anisidine value measures secondary oxidation by its aldehyde response. Neither model includes a temperature correction because the TPC temperature calibration does not identify one for this assay. The bounds use the largest absolute training residual." }

def suites : List Suite := [suite, anisidineSuite]

def summarize (name : String) (benchmark : Suite) : String :=
  let rounded := fun (x : Rat) => (CLI.ratToFloat x).toString
  match assess benchmark with
  | none => s!"{name} benchmark unavailable."
  | some (train, test) =>
    let studyUnit := if test.nStudies == 1 then "study" else "studies"
    s!"{name} calibration MAE: baseline {rounded train.baseline}, model {rounded train.model}. Held-out MAE: baseline {rounded test.baseline}, model {rounded test.model} ({test.nStudies} {studyUnit}, {test.nRows} readings). {test.conclusion}."

def summary : String :=
  summarize "Oil TPC (percentage points)" suite ++ "\n" ++
    summarize "Oil p-anisidine value" anisidineSuite

end NutriForm.Validation.Oxidation
