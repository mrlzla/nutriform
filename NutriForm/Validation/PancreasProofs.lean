module
public import NutriForm.Validation.PancreasTransfer
public import Mathlib.Basic.Real.Basic
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.LinearCombination

public section
namespace NutriForm.Validation.PancreasTransfer

/-- The part of the weighted sum of squares that depends on the slope. -/
@[expose] noncomputable def objective (gg gy slope : ℝ) := gg*slope^2-2*gy*slope

private theorem unconstrained (gg gy : ℝ) (positive : 0 < gg) (t : ℝ) :
    objective gg gy (gy/gg) ≤ objective gg gy t := by
  have stationary := div_mul_cancel₀ gy positive.ne'
  have gap : objective gg gy t - objective gg gy (gy/gg) = gg * (t - gy/gg)^2 := by
    unfold objective
    linear_combination 2 * (t - gy/gg) * stationary
  exact sub_nonneg.mp (gap.symm ▸ mul_nonneg positive.le (sq_nonneg _))

theorem nonnegative (gg gy : ℝ) (positive : 0 < gg) (t : ℝ) (ht : 0 ≤ t) :
    objective gg gy (max 0 (gy/gg)) ≤ objective gg gy t := by
  by_cases h : gy ≤ 0
  · rw [max_eq_left (div_nonpos_of_nonpos_of_nonneg h positive.le)]
    unfold objective
    nlinarith [mul_nonneg positive.le (sq_nonneg t),mul_nonpos_of_nonpos_of_nonneg h ht]
  · rw [max_eq_right (div_nonneg (le_of_not_ge h) positive.le)]
    exact unconstrained gg gy positive t

private theorem passed {p : Prop} [Decidable p] {x : Unit}
    (h : (guard p : Option Unit) = some x) : p := by
  by_cases ok : p
  · exact ok
  · simp [guard,ok] at h

private theorem lift_le {a b : Rat} (h : a ≤ b) : (a : ℝ) ≤ (b : ℝ) := by
  exact_mod_cast h

/-- This covers the decoded log changes. It does not certify the underlying
    assays, log evaluation or biological interpretation of the slopes. -/
theorem calibrate_sound {source f} (h : calibrate source = some f) :
    ∃ (m : Moments) (a b : Rat) (u v : ℝ),
      moments source = some m ∧ 0 < m.gg ∧
      Sensitivity.binary64 f.peptide = some a ∧ Sensitivity.binary64 f.ratio = some b ∧
      0 ≤ a ∧ 0 ≤ u ∧
      (∀ t, 0 ≤ t → objective m.gg m.gc u ≤ objective m.gg m.gc t) ∧
      (∀ t, objective m.gg m.gr v ≤ objective m.gg m.gr t) ∧
      |(a : ℝ)-u| ≤ 1/100000000 ∧ |(b : ℝ)-v| ≤ 1/100000000 := by
  simp only [calibrate,bind,Option.bind_eq_some_iff,pure,Option.some.injEq] at h
  obtain ⟨m,hm,_,hg,a,ha,b,hb,_,hc,rfl⟩ := h
  have pos := passed hg
  have realPos : 0 < (m.gg : ℝ) := by exact_mod_cast pos
  obtain ⟨sign,l₁,h₁,l₂,h₂⟩ := passed hc
  refine ⟨m,a,b,_,_,hm,pos,ha,hb,sign,le_max_left _ _,nonnegative _ _ realPos,
    unconstrained _ _ realPos,?_,?_⟩
  · have limits := And.intro (lift_le l₁) (lift_le h₁)
    push_cast at limits
    rw [neg_div] at limits
    exact abs_le.mpr limits
  · have limits := And.intro (lift_le l₂) (lift_le h₂)
    push_cast at limits
    rw [neg_div] at limits
    exact abs_le.mpr limits

end NutriForm.Validation.PancreasTransfer
