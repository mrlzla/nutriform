module
public import NutriForm.Validation.UPF
import Mathlib.Algebra.Order.Field.Rat
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.Ring

public section
namespace NutriForm.Food.Processing

theorem edible_fraction {a b share y : Rat}
    (h : mixedPolarPct a b share = some y) :
    min a b ≤ y ∧ y ≤ max a b := by
  simp [mixedPolarPct,guard] at h
  split_ifs at h with hcnd <;> simp at h
  obtain ⟨⟨hs,hu⟩,_⟩ := hcnd
  subst y
  have hc : 0 ≤ 1-share := sub_nonneg.mpr hu
  constructor
  · linarith [mul_le_mul_of_nonneg_left (min_le_left a b) hc,
              mul_le_mul_of_nonneg_left (min_le_right a b) hs]
  · linarith [mul_le_mul_of_nonneg_left (le_max_left a b) hc,
              mul_le_mul_of_nonneg_left (le_max_right a b) hs]

theorem displacement_bounds {x : Course} {b : Displacement} {v : Rat}
    (h : courseIntake x b = some v) : 0 ≤ v ∧ v ≤ x.referenceKcal := by
  simp [courseIntake,guard] at h
  split_ifs at h with hcnd <;> simp at h
  obtain ⟨⟨⟨⟨⟨hg,hk⟩,hr⟩,_⟩,hm⟩,he⟩ := hcnd
  subst v
  exact ⟨le_max_left _ _,max_le hr (sub_le_self _
    (add_nonneg (mul_nonneg hm hg) (mul_nonneg he hk)))⟩

end NutriForm.Food.Processing

namespace NutriForm.Validation.ProcessingGut

/-- All half-saturation choices fit the same positive-dose anchor. -/
theorem single_dose_ambiguous (d y k : Rat) (hd : 0 < d) (hk : 0 ≤ k) :
    extrapolate d y d (some k) = some y ∧ extrapolate d y d none = some y := by
  have nz : 0 < d*(k+d) := mul_pos hd (add_pos_of_nonneg_of_pos hk hd)
  simp [extrapolate,guard,hd,hd.le,hk,hd.ne',div_eq_iff nz.ne']
  ring

end NutriForm.Validation.ProcessingGut
