module

public import NutriForm.Insulin.Fructose
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.NormNum
import Mathlib.Tactic.Ring

public section
namespace NutriForm.Insulin.Fructose

theorem route_none_of_neg {grams : Rat} (h : grams < 0) : route grams = none := by
  simp [route, not_le.mpr h]

theorem route_some_of_nonneg {grams : Rat} (h : 0 ≤ grams) :
    ∃ fate, route grams = some fate := by
  simp [route, h]

/-- Every accepted serving accounts for all arriving fructose carbon. -/
theorem route_conserves {grams : Rat} {fate : Fate} (h : route grams = some fate) :
    fate.total = grams := by
  unfold route at h
  split at h
  · cases h
    simp only [Fate.total, Fate.modeled]
    ring
  · contradiction

/-- The first-pass annotations decompose the same budget at an earlier branch. -/
theorem route_first_pass {grams : Rat} {fate : Fate} (h : route grams = some fate) :
    fate.firstPass + fate.systemicFructose = grams ∧
      fate.modeled + fate.unmodeledCaptured = fate.firstPass := by
  unfold route at h
  split at h
  · cases h
    simp only [Fate.modeled, Fate.unmodeledCaptured]
    constructor <;> ring
  · contradiction

theorem route_nonnegative {grams : Rat} {fate : Fate} (h : route grams = some fate) :
    0 ≤ fate.glucose ∧ 0 ≤ fate.glycogen ∧ 0 ≤ fate.lactate ∧ 0 ≤ fate.lipid ∧
      0 ≤ fate.other := by
  unfold route at h
  split at h
  · rename_i hgrams
    cases h
    norm_num [Tracer.glucoseTraining, Tracer.escapeFraction, glycogenShare, lactateShare,
      lipidShare]
    constructor <;> linarith
  · contradiction

theorem route_first_pass_nonnegative {grams : Rat} {fate : Fate}
    (h : route grams = some fate) :
    0 ≤ fate.firstPass ∧ 0 ≤ fate.systemicFructose ∧ 0 ≤ fate.unmodeledCaptured := by
  unfold route at h
  split at h
  · rename_i hgrams
    cases h
    norm_num [Fate.unmodeledCaptured, Tracer.glucoseTraining, Tracer.escapeFraction,
      glycogenShare, lactateShare, lipidShare]
    constructor
    · linarith
    constructor <;> linarith
  · contradiction

end NutriForm.Insulin.Fructose
