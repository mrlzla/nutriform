module
public import NutriForm.Reasoning
public import NutriForm.Contrast
public import Mathlib.Tactic.NormNum
public import Mathlib.Tactic.Linarith

@[expose] public section

namespace NutriForm

/-- Hypothetical link between a true effect and the reported difference. -/
def WithinError (r : FatLossReport) (error effect : Rat) : Prop :=
  |effect - r.contrast| ≤ error

theorem contrast_exact (r : FatLossReport) (error : Rat) :
    ExactBounds (WithinError r error) (r.bounds error) := by
  intro x
  change |x - r.contrast| ≤ error ↔ r.contrast - error ≤ x ∧ x ≤ r.contrast + error
  rw [abs_le]
  constructor <;> rintro ⟨h₁, h₂⟩ <;> constructor <;> linarith

namespace Hall2015

theorem direction_correct (error : Rat) :
    (checkDirection error).Means (WithinError report error) 0 :=
  classify_correct (contrast_exact report error) 0

/-- Minimum total discrepancy needed to permit a nonnegative underlying contrast.
No assumption is made about the actual magnitude of that discrepancy. -/
theorem sensitivity (error : Rat) :
    (∃ x, WithinError report error x ∧ 0 ≤ x) ↔ 36 ≤ error := by
  have hc : report.contrast = -36 := by norm_num [FatLossReport.contrast, report]
  constructor
  · rintro ⟨x, hx, hp⟩
    rw [WithinError, hc, abs_le] at hx
    linarith
  · intro h
    exact ⟨0, by simpa [WithinError, hc] using h, le_rfl⟩

end Hall2015
end NutriForm
