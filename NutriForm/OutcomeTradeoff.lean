module

public import NutriForm.Scenarios
import Mathlib.Tactic.Linarith

/-!
Arithmetic on the two displayed Keto-Med contrasts. Lower values are preferred
for both endpoints in the stipulated score. The weights encode preferences in this
model, and the endpoints are percentage-point differences in reported percent changes.
-/

@[expose] public section

namespace NutriForm.OutcomeTradeoff

theorem displayed_ldl : displayedLDL = 15 := by decide +kernel
theorem displayed_tg : displayedTG = -11 := by decide +kernel

theorem displayed_scales :
    Evidence.ketoLDL.scope.scale = .percentagePoints ∧
      Evidence.ketoTG.scope.scale = .percentagePoints := by decide +kernel

/-- Both inputs are the first option's change minus the second option's change. -/
def Dominates (ldlDifference tgDifference : Rat) : Prop :=
  ldlDifference ≤ 0 ∧ tgDifference ≤ 0 ∧ (ldlDifference < 0 ∨ tgDifference < 0)

theorem displayed_neither_dominates :
    ¬ Dominates displayedLDL displayedTG ∧ ¬ Dominates (-displayedLDL) (-displayedTG) := by
  unfold Dominates
  decide +kernel

theorem displayed_score_formula (weights : Weights) :
    weights.displayedScoreContrast = 15 * weights.ldl - 11 * weights.tg := by
  rw [Weights.displayedScoreContrast, Weights.scoreContrast, displayed_ldl, displayed_tg,
    mul_neg, ← sub_eq_add_neg, mul_comm weights.ldl, mul_comm weights.tg]

theorem keto_lower_iff (weights : Weights) :
    weights.displayedScoreContrast < 0 ↔ 15 * weights.ldl < 11 * weights.tg := by
  rw [displayed_score_formula, sub_neg]

theorem comparator_lower_iff (weights : Weights) :
    0 < weights.displayedScoreContrast ↔ 11 * weights.tg < 15 * weights.ldl := by
  rw [displayed_score_formula, sub_pos]

theorem tie_iff (weights : Weights) :
    weights.displayedScoreContrast = 0 ↔ 15 * weights.ldl = 11 * weights.tg := by
  rw [displayed_score_formula, sub_eq_zero]

theorem opposite_rankings :
    (∃ weights : Weights, weights.displayedScoreContrast < 0) ∧
      (∃ weights : Weights, 0 < weights.displayedScoreContrast) := by
  refine ⟨⟨⟨1, 2, by decide +kernel, by decide +kernel⟩, ?_⟩,
    ⟨⟨1, 1, by decide +kernel, by decide +kernel⟩, ?_⟩⟩ <;> decide +kernel

/-- A rectangular uncertainty set with stipulated absolute errors, in percentage points. -/
def WithinAbsoluteErrors (ldlError tgError ldlDifference tgDifference : Rat) : Prop :=
  (-ldlError ≤ ldlDifference - displayedLDL ∧ ldlDifference - displayedLDL ≤ ldlError) ∧
    (-tgError ≤ tgDifference - displayedTG ∧ tgDifference - displayedTG ≤ tgError)

theorem sensitivity_bounds (weights : Weights) {ldlError tgError ldlDifference tgDifference : Rat}
    (bounded : WithinAbsoluteErrors ldlError tgError ldlDifference tgDifference) :
    weights.displayedScoreContrast - weights.weightedError ldlError tgError ≤
        weights.scoreContrast ldlDifference tgDifference ∧
      weights.scoreContrast ldlDifference tgDifference ≤
        weights.displayedScoreContrast + weights.weightedError ldlError tgError := by
  obtain ⟨ldl, tg⟩ := bounded
  have ldlLower := mul_le_mul_of_nonneg_left ldl.1 weights.ldlPositive.le
  have tgLower := mul_le_mul_of_nonneg_left tg.1 weights.tgPositive.le
  have ldlUpper := mul_le_mul_of_nonneg_left ldl.2 weights.ldlPositive.le
  have tgUpper := mul_le_mul_of_nonneg_left tg.2 weights.tgPositive.le
  rw [mul_neg, mul_sub] at ldlLower tgLower
  rw [mul_sub] at ldlUpper tgUpper
  unfold Weights.displayedScoreContrast Weights.weightedError Weights.scoreContrast
  exact ⟨by linarith only [ldlLower, tgLower], by linarith only [ldlUpper, tgUpper]⟩

/-- The two corners where the errors have the same sign attain the score bounds. -/
theorem sensitivity_extrema (weights : Weights) {ldlError tgError : Rat}
    (validLDL : 0 ≤ ldlError) (validTG : 0 ≤ tgError) :
    (∃ ldl tg, WithinAbsoluteErrors ldlError tgError ldl tg ∧
      weights.scoreContrast ldl tg =
        weights.displayedScoreContrast - weights.weightedError ldlError tgError) ∧
    (∃ ldl tg, WithinAbsoluteErrors ldlError tgError ldl tg ∧
      weights.scoreContrast ldl tg =
        weights.displayedScoreContrast + weights.weightedError ldlError tgError) := by
  refine ⟨⟨displayedLDL - ldlError, displayedTG - tgError, ?_, ?_⟩,
    ⟨displayedLDL + ldlError, displayedTG + tgError, ?_, ?_⟩⟩
  · unfold WithinAbsoluteErrors
    exact ⟨⟨by linarith, by linarith⟩, ⟨by linarith, by linarith⟩⟩
  · simp only [Weights.displayedScoreContrast, Weights.weightedError, Weights.scoreContrast, mul_sub]
    linarith
  · unfold WithinAbsoluteErrors
    exact ⟨⟨by linarith, by linarith⟩, ⟨by linarith, by linarith⟩⟩
  · simp only [Weights.displayedScoreContrast, Weights.weightedError, Weights.scoreContrast, mul_add]
    linarith

theorem keto_lower_under_errors_iff (weights : Weights) {ldlError tgError : Rat}
    (validLDL : 0 ≤ ldlError) (validTG : 0 ≤ tgError) :
    (∀ ldl tg, WithinAbsoluteErrors ldlError tgError ldl tg → weights.scoreContrast ldl tg < 0) ↔
      weights.weightedError ldlError tgError < 11 * weights.tg - 15 * weights.ldl := by
  constructor
  · intro ranksLower
    obtain ⟨ldl, tg, bounded, upper⟩ := (sensitivity_extrema weights validLDL validTG).2
    have negative := ranksLower ldl tg bounded
    rw [upper, displayed_score_formula] at negative
    linarith
  · intro margin ldl tg bounded
    have upper := (sensitivity_bounds weights bounded).2
    rw [displayed_score_formula] at upper
    linarith

theorem comparator_lower_under_errors_iff (weights : Weights) {ldlError tgError : Rat}
    (validLDL : 0 ≤ ldlError) (validTG : 0 ≤ tgError) :
    (∀ ldl tg, WithinAbsoluteErrors ldlError tgError ldl tg → 0 < weights.scoreContrast ldl tg) ↔
      weights.weightedError ldlError tgError < 15 * weights.ldl - 11 * weights.tg := by
  constructor
  · intro ranksLower
    obtain ⟨ldl, tg, bounded, lower⟩ := (sensitivity_extrema weights validLDL validTG).1
    have positive := ranksLower ldl tg bounded
    rw [lower, displayed_score_formula] at positive
    linarith
  · intro margin ldl tg bounded
    have lower := (sensitivity_bounds weights bounded).1
    rw [displayed_score_formula] at lower
    linarith

end NutriForm.OutcomeTradeoff
