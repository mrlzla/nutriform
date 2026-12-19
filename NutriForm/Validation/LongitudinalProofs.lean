module
public import NutriForm.Validation.Longitudinal
import Mathlib.Tactic.Ring

public section
namespace NutriForm.Validation.Longitudinal
open FollowupData

/-- On the common 0/30/120 grid the mean glucose uniquely fixes the
30-minute sample once fasting and two-hour concentrations are fixed. -/
theorem three_point_identity (fast early late : Rat) :
    let area := 15*(fast+early)+45*(early+late)
    2*(area/120) - fast/4 - 3*late/4 = early := by
  dsimp
  ring

/-- At fixed fasting glucose, shifting to signed iAUC or absolute peak
can be absorbed by the same model's fasting coefficient. -/
theorem same_linear_span (a b c d fasting avg peak : Rat) :
    a + b*fasting + c*avg + d*(peak-fasting) =
    a + (b+c-d)*fasting + c*(avg-fasting) + d*peak := by ring

/-- Study-relative fasting indices are invariant to a common nonzero
multiplicative conversion of fasting insulin within that cohort. -/
theorem scale_invariant (unit x reference : Rat) (h : unit ≠ 0) :
    unit*x/(unit*reference) = x/reference := by
  exact mul_div_mul_left _ _ h

theorem screening_counts :
    transplant.length = 214 ∧ (transplant.filter eligible).length = 192 ∧
    walking.length = 16 ∧ (walking.filter eligible).length = 15 := by decide +kernel

theorem event_counts :
    ((transplant.filter eligible).filter (·.afterLate ≥ 2000)).length = 4 ∧
    ((walking.filter eligible).filter (·.afterLate ≥ 2000)).length = 0 := by decide +kernel

theorem duplicate_markers_unavailable :
    ((transplant.filter eligible).filter (fun p =>
      p.insulin.isSome && p.afterInsulin.isSome)).length = 190 := by decide +kernel

end NutriForm.Validation.Longitudinal
