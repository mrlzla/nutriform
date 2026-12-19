module

public import NutriForm.Validation.Cholesterol
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.NormNum
import Mathlib.Tactic.Ring
import Mathlib.Tactic.FieldSimp

public section
namespace NutriForm.Insulin.Cholesterol

/-- A forward and reverse exchange use the same two positive levels. -/
theorem ratio_roundtrip (a b : FatEnergy)
    (ha : (calibrated a).positive) (hb : (calibrated b).positive) :
    ((dietRatios a b).production / (dietRatios a b).clearance) *
    ((dietRatios b a).production / (dietRatios b a).clearance) = 1 := by
  simp only [DietRatios.positive,Bool.and_eq_true,decide_eq_true_eq] at ha hb
  obtain ⟨ap,ac⟩ := ha
  obtain ⟨bp,bc⟩ := hb
  simp only [dietRatios]
  field_simp

theorem divas_roundtrip :
    (do
      let a ← forecast 3 Calibration.reference Calibration.mufa
      let b ← forecast a.ldlC Calibration.mufa Calibration.reference
      return b.ldlC) = some 3 := by decide +kernel

theorem reject_unpaired_increase :
    forecast 3 Calibration.reference ⟨18,11,4⟩ = none := by decide +kernel

theorem step_conserves {r : Rates} {p : Pools} {days : Rat} {result : Step}
    (h : step r p days = some result) :
    result.pools.total + result.cleared = p.total + result.secreted := by
  unfold step guard at h
  split at h
  swap
  · contradiction
  cases h
  simp only [Pools.total]
  ring

theorem step_nonnegative {r : Rates} {p : Pools} {days : Rat} {result : Step}
    (h : step r p days = some result) :
    0 ≤ result.pools.vldl ∧ 0 ≤ result.pools.idl ∧ 0 ≤ result.pools.ldl := by
  unfold step guard at h
  split at h
  swap
  · contradiction
  rename_i valid
  obtain ⟨hd, hv, hi, hl, hs, hve, hie, _, _, hvi, hvl, _, hil, _, hbV, hbI, hbL⟩ := valid
  cases h
  dsimp
  have vRemain := mul_nonneg (sub_nonneg.mpr hbV) hv
  have iRemain := mul_nonneg (sub_nonneg.mpr hbI) hi
  have lRemain := mul_nonneg (sub_nonneg.mpr hbL) hl
  have vExit := mul_nonneg (mul_nonneg hd hve) hv
  have iExit := mul_nonneg (mul_nonneg hd hie) hi
  have secretion := mul_nonneg hd hs
  have vi := mul_nonneg vExit hvi
  have vl := mul_nonneg vExit hvl
  have il := mul_nonneg iExit hil
  unfold Rates.ldlClearance at lRemain
  exact ⟨by linarith only [vRemain, secretion], by linarith only [iRemain, vi],
    by linarith only [lRemain, vl, il]⟩

theorem reference_ldl_normalized : (steadyPools referenceRates).ldl = 1 := by decide +kernel

theorem calibrated_ratios :
    (dietRatios Calibration.reference Calibration.mufa).production /
        (dietRatios Calibration.reference Calibration.mufa).clearance = Calibration.mufaLdlRatio ∧
    (dietRatios Calibration.reference Calibration.pufa).production /
        (dietRatios Calibration.reference Calibration.pufa).clearance = Calibration.pufaLdlRatio := by
  decide +kernel

theorem reference_step_stationary :
    (step referenceRates (steadyPools referenceRates) (1/24)).map Step.pools =
      some (steadyPools referenceRates) := by
  decide +kernel

theorem forecast_rejects_unmatched_fat :
    forecast 3 Calibration.reference ⟨9, 11, 4⟩ = none := by
  decide +kernel

end NutriForm.Insulin.Cholesterol

namespace NutriForm.Validation.Cholesterol

theorem calibration_rows : suite.train.length = 2 ∧
    suite.train.all (fun r => r.observed == r.predicted) = true := by
  decide +kernel

theorem transfer_rows : suite.test.length = 5 ∧ (Benchmark.studies suite.test).length = 3 := by decide +kernel

theorem event_direction_transfers :
    eventSuite.test.all (fun r => (r.observed == r.predicted) && (r.observed != r.baseline)) = true := by
  decide +kernel

end NutriForm.Validation.Cholesterol
