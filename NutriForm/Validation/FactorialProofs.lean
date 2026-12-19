module
public import NutriForm.Validation.Factorial
public import Mathlib

@[expose] public section
namespace NutriForm.Validation.Factorial

/-- In a complete factorial, the contrast uniquely recovers the interaction
in the low-reference coding, independent of the reference and main effects. -/
theorem fit_predict (b : Effects) :
    (Cells.mk (b.predict false false) (b.predict true false)
      (b.predict false true) (b.predict true true)).fit = b := by
  obtain ⟨r, g, f, i⟩ := b
  simp [Cells.fit, Effects.predict]
  ring

/-- The inferred interaction's sign fails to transfer for either endpoint. -/
theorem interactions_reverse :
    0 < training.glucoseAUC.percentChange.fit.interaction ∧
    holdout.glucoseAUC.percentChange.fit.interaction < 0 ∧
    0 < training.insulinAUC.percentChange.fit.interaction ∧
    holdout.insulinAUC.percentChange.fit.interaction < 0 := by
  norm_num [training, holdout, Cells.percentChange, Cells.fit]

/-- The full model's exact sample fit does not confer an external advantage. -/
theorem external_error_order :
    let glucose := scores training.glucoseAUC holdout.glucoseAUC
    let insulin := scores training.insulinAUC holdout.insulinAUC
    glucose[1]! < glucose[2]! ∧ glucose[2]! < glucose[0]! ∧
    insulin[0]! < insulin[1]! ∧ insulin[1]! < insulin[2]! := by
  norm_num [scores, training, holdout, nullModel, Cells.mae, Cells.fitAdditive,
    Cells.fit, Cells.percentChange, Effects.predict, max_def]

end NutriForm.Validation.Factorial
