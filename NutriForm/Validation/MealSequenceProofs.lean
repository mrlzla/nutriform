module
public import NutriForm.Validation.MealSequence
public import Mathlib.Basic.Real.Basic
import Mathlib.Algebra.Order.BigOperators.Group.List
import Mathlib.Data.Rat.Cast.Order
import Mathlib.Tactic.Ring

public section
namespace NutriForm.Validation.MealSequence

private def Equation.realResidual (e : Equation) (v p : ℝ) : ℝ :=
  (e.vegetable : ℝ) * v + (e.protein : ℝ) * p - (e.response : ℝ)

/-- The fitting objective uses cross-multiplied arm ratios and per-study
weights. Held-out MAE is evaluated separately in percentage points. -/
noncomputable def weightedLoss (rows : List Equation) (v p : ℝ) : ℝ :=
  (rows.map fun e => (e.weight : ℝ) * e.realResidual v p ^ 2).sum

private def realMoment (rows : List Equation) (v p : ℝ) (feature : Equation → Rat) : ℝ :=
  (rows.map fun e => (e.weight : ℝ) * (feature e : ℝ) * e.realResidual v p).sum

private theorem cast_moment (rows : List Equation) (m : Model) (feature : Equation → Rat) :
    (moment rows m feature : ℝ) = realMoment rows (m.vegetable : ℝ) (m.protein : ℝ) feature := by
  induction rows with
  | nil => simp [moment, realMoment]
  | cons e rows ih =>
    simp only [moment, realMoment, List.map_cons, List.sum_cons, Rat.cast_add, Rat.cast_sub,
      Rat.cast_mul, Equation.residual, Equation.realResidual] at ih ⊢
    rw [ih]

private def displacementLoss (rows : List Equation) (dv dp : ℝ) : ℝ :=
  (rows.map fun e => (e.weight : ℝ) * ((e.vegetable : ℝ) * dv + (e.protein : ℝ) * dp) ^ 2).sum

private theorem loss_add (rows : List Equation) (v p dv dp : ℝ) :
    weightedLoss rows (v + dv) (p + dp) = weightedLoss rows v p +
      2 * (realMoment rows v p Equation.vegetable * dv + realMoment rows v p Equation.protein * dp) +
      displacementLoss rows dv dp := by
  induction rows with
  | nil => simp [weightedLoss, realMoment, displacementLoss]
  | cons e rows ih =>
    simp only [weightedLoss, realMoment, displacementLoss, List.map_cons, List.sum_cons] at ih ⊢
    rw [ih]
    simp only [Equation.realResidual]
    ring

private theorem normal_optimal {split : Bool} {rows : List Equation} {m : Model}
    (hn : normal split rows m = true) (hw : ∀ e ∈ rows, 0 ≤ e.weight)
    (v p : ℝ) (shared : split = false → v = p) :
    weightedLoss rows (m.vegetable : ℝ) (m.protein : ℝ) ≤ weightedLoss rows v p := by
  let dv := v - (m.vegetable : ℝ)
  let dp := p - (m.protein : ℝ)
  have he : 0 ≤ displacementLoss rows dv dp := by
    apply List.sum_nonneg
    intro x hx
    obtain ⟨e, he, rfl⟩ := List.mem_map.mp hx
    exact mul_nonneg (Rat.cast_nonneg.mpr (hw e he)) (sq_nonneg _)
  have hdv : v = (m.vegetable : ℝ) + dv := by dsimp [dv]; ring
  have hdp : p = (m.protein : ℝ) + dp := by dsimp [dp]; ring
  have hcross : realMoment rows (m.vegetable : ℝ) (m.protein : ℝ) Equation.vegetable * dv +
      realMoment rows (m.vegetable : ℝ) (m.protein : ℝ) Equation.protein * dp = 0 := by
    rw [← cast_moment, ← cast_moment]
    cases split with
    | true =>
      simp [normal] at hn
      rw [hn.1, hn.2, Rat.cast_zero, zero_mul, zero_mul, add_zero]
    | false =>
      simp [normal] at hn
      have hd : dv = dp := by
        dsimp only [dv, dp]
        rw [shared rfl, hn.2]
      rw [hd, ← add_mul, ← Rat.cast_add, hn.1, Rat.cast_zero, zero_mul]
  rw [hdv, hdp, loss_add, hcross, mul_zero, add_zero]
  exact le_add_of_nonneg_right he

/-- The reported pooled model belongs to the coefficient space being optimized. -/
theorem fit_pooled_equal {source : List Study} {m : Model} (h : fit false source = some m) :
    m.vegetable = m.protein := by
  have hn := (fit_checks h).2
  simp [normal] at hn
  exact hn.2

/-- Each successful fit minimizes the exact weighted objective over real
coefficients. In pooled mode both competitor coefficients must agree. -/
theorem fit_optimal {split : Bool} {source : List Study} {m : Model}
    (h : fit split source = some m) (v p : ℝ) (shared : split = false → v = p) :
    weightedLoss (equations source) (m.vegetable : ℝ) (m.protein : ℝ) ≤
      weightedLoss (equations source) v p := by
  obtain ⟨hw, hn⟩ := fit_checks h
  exact normal_optimal hn hw v p shared

end NutriForm.Validation.MealSequence
