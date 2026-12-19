module
public import NutriForm.Insulin.DairyMatrix
public import NutriForm.Validation.Benchmark

@[expose] public section
namespace NutriForm.Validation.DairyMatrix
open NutriForm.Insulin.DairyMatrix
open NutriForm.Validation.Benchmark

def fittedConstant : Rat := (biong.ldlDifference + nestel.ldlDifference) / 2

def row (study arm : String) (data : CalibrationContrast) (baseline : Rat) : Option Row := do
  let f ← forecast data.fatGPerDay
  return ⟨study, arm, data.ldlDifference, baseline, f.center, f.low, f.high⟩

/-- Test data are defined here, downstream of the model's calibration inputs. -/
def benchmark (baselineName : String) (baseline : Rat) : Option Suite := do
  let train ← [
    ("Biong 2004", "cheese minus butter plus calcium caseinate", biong),
    ("Nestel 2005", "cheddar minus butter, full-cohort medians", nestel)
  ].mapM fun (study, arm, c) => row study arm c baseline
  let test ← [
    ("Brassard 2017", "cheese minus butter, reference menu", ⟨48.9 * 0.8, 3.19 - 3.30⟩),
    ("Feeney 2018", "full-fat cheese minus butter plus caseinate and calcium", ⟨40, 2.97 - 3.43⟩)
  ].mapM fun (study, arm, c) => row study arm c baseline
  return {
    name := "Hard-cheese matrix vs " ++ baselineName
    endpoint := "short-term LDL-C, cheese minus butter"
    unit := "mmol/L"
    baselineName
    mechanismName := "dose-scaled empirical matrix contrast"
    train
    test
    assumptions := "Near-matched dairy fat; Brassard dose is the butter-fat proxy per 2500 kcal; Feeney uses nominal dose. Bounds span zero to twice fitted response and are sensitivity scenarios."
  }

def suites : List Suite :=
  ([benchmark "equal-fat null" 0, benchmark "dose-independent fitted contrast" fittedConstant].mapM id).getD []

def summary : String :=
  "Hard cheese vs butter: short-term LDL-C only. Fit on Biong and Nestel; " ++
  "held out Brassard and Feeney. Evidence for dose scaling and fecal-fat mediation is limited."

end NutriForm.Validation.DairyMatrix
