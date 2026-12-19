module
public import NutriForm.Validation.Oxidation
meta import NutriForm.Validation.Oxidation
meta import NutriForm.Validation.Benchmark

public section
namespace NutriForm.Validation.Oxidation

open NutriForm.Food.Oxidation

set_option maxRecDepth 8192
set_option maxHeartbeats 600000
open NutriForm.Validation.Benchmark

#guard suites.all Suite.valid

theorem all_readings_are_scored :
    suite.train.length = 12 ∧ suite.test.length = 16 ∧ (studies suite.test).length = 2 := by decide +kernel

theorem calibration_temperature_normalized : heatFactor 185 = 1 := by decide +kernel

theorem rate_increases_at_calibration_anchors :
    0 < compositionRate 5.72 ∧ compositionRate 5.72 < compositionRate 62.29 ∧
    0 < heatFactor 170 ∧ heatFactor 170 < heatFactor 180 ∧
    heatFactor 180 < heatFactor 190 := by decide +kernel

theorem full_replacement_resets_batch :
    forecast 4 15.4 [⟨7, 180, 0⟩, ⟨7, 180, 1⟩] = some 4 := by decide +kernel

theorem repeated_heating_without_replacement_matches_combined_heating :
    forecast 4 15.4 [⟨7, 180, 0⟩, ⟨7, 180, 0⟩] =
    forecast 4 15.4 [⟨14, 180, 0⟩] := by decide +kernel

theorem out_of_range_schedule_rejected :
    forecast 4 15.4 [⟨7, 195, 0⟩] = none ∧
    forecast 4 15.4 [⟨-1, 180, 0⟩] = none ∧
    forecast 4 15.4 [⟨7, 180, 2⟩] = none := by decide +kernel

#guard anisidineSuite.train.length == 12 && anisidineSuite.test.length == 10
#guard (assess suite).any (fun (train,test) =>
  train.model < train.baseline && test.model > test.baseline && test.wins == 0)

end NutriForm.Validation.Oxidation
