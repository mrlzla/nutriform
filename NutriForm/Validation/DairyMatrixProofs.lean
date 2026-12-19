module
public import NutriForm.Validation.DairyMatrix

public section

namespace NutriForm.Validation.DairyMatrix
open NutriForm.Insulin.DairyMatrix
open NutriForm.Validation.Benchmark

theorem forecast_at_zero : forecast 0 = some ⟨0, 0, 0⟩ := by decide +kernel

theorem forecast_rejects_negative : forecast (-1) = none := by decide +kernel

theorem forecast_rejects_above_domain : forecast 51 = none := by decide +kernel

theorem both_suites_present : suites.length = 2 := by decide +kernel

theorem suites_valid : suites.all Suite.valid = true := by decide +kernel

theorem independent_test_support :
    (suites.map fun suite => studies suite.test) =
      [["Brassard 2017", "Feeney 2018"], ["Brassard 2017", "Feeney 2018"]] := by decide +kernel

theorem less_test_error_at_center :
    (suites.map fun suite => (score suite.test).map fun s => decide (s.model < s.baseline)) =
      [some true, some true] := by decide +kernel

end NutriForm.Validation.DairyMatrix
