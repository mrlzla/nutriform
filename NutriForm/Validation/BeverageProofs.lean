module
public import NutriForm.Validation.Beverage
public import NutriForm.Insulin.ContextProofs
import Mathlib.Tactic.Ring
import Mathlib.Tactic.Linarith

public section
namespace NutriForm.Validation.Beverage
open Insulin.Drinks

def solution : Line := ⟨69/365,-131/5475⟩

theorem computed : fitLine train = some solution := by decide +kernel

theorem decomposition (l : Line) :
    sse l - sse solution =
      4 * (l.intercept - solution.intercept + 105/8 * (l.slope - solution.slope))^2 +
      5475/16 * (l.slope - solution.slope)^2 := by
  simp only [sse, train, solution, List.map_cons, List.map_nil, List.sum_cons, List.sum_nil]
  ring

theorem least_squares (l : Line) : sse solution ≤ sse l := by
  have sq := decomposition l
  exact sub_nonneg.mp (sq.symm ▸ add_nonneg
    (mul_nonneg (by decide +kernel) (sq_nonneg _))
    (mul_nonneg (by decide +kernel) (sq_nonneg _)))

theorem identical_hfcs (l : Line) (h : Hypothesis) (x : Rat) :
    predict l h .hfcs55 x = l.intercept + l.slope*x := by
  have h1 : relative h .hfcs55 = 1 := by cases h <;> decide +kernel
  rw [predict, h1, mul_one]

/-- Ingredient attribution is not identified even when the dose line is fixed. -/
theorem incompatible_rankings :
    sugar solution .glucose < orange solution .glucose ∧
    orange solution .glucoseWithOligos < sugar solution .glucoseWithOligos ∧
    orange solution .total = sugar solution .total := by decide +kernel

theorem all_underestimate_gap (h : Hypothesis) :
    orange solution h - sugar solution h < Pilot.contrast := by
  cases h <;> decide +kernel

end NutriForm.Validation.Beverage
