module
public import NutriForm.Validation.AdaptiveProcessing
import Mathlib.Algebra.Order.Field.Rat
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.Ring

public section
namespace NutriForm.Validation

/-- Different specific effects produce the same result in a single diet
contrast. CML and CEL rise by the same amount in the calibration diets. -/
theorem cml_cel_unidentified (a b k : Rat) :
    let dc := DietaryGlycation.contrast DietaryGlycation.melbourne .cml
    let de := DietaryGlycation.contrast DietaryGlycation.melbourne .cel
    (a+k)*dc + (b-k)*de = a*dc + b*de := by
  have eq : DietaryGlycation.contrast DietaryGlycation.melbourne .cml =
    DietaryGlycation.contrast DietaryGlycation.melbourne .cel := by decide +kernel
  dsimp only
  rw [eq]
  ring

/-- A wet-mass mixture stays within the assayed regional concentrations. -/
theorem browned_bounds {s x y : Rat} (h : 0 ≤ s) (hu : s ≤ 1) :
    min x y ≤ s*x+(1-s)*y ∧ s*x+(1-s)*y ≤ max x y := by
  have q : 0 ≤ 1 - s := sub_nonneg.mpr hu
  constructor
  · linarith [mul_le_mul_of_nonneg_left (min_le_left x y) h,
              mul_le_mul_of_nonneg_left (min_le_right x y) q]
  · linarith [mul_le_mul_of_nonneg_left (le_max_left x y) h,
              mul_le_mul_of_nonneg_left (le_max_right x y) q]

open InflammatoryFeedback in
/-- Each propagated coordinate is the sum of its two opening contributions.
    No instantaneous within-step feedback. -/
theorem simultaneous_paths (p : Panel) (x y : Rat) :
    let a := advance p ⟨x,0⟩
    let b := advance p ⟨0,y⟩
    advance p ⟨x,y⟩ = ⟨a.crpZ+b.crpZ,a.homaZ+b.homaZ⟩ := by
  simp [advance,add_comm]

end NutriForm.Validation
