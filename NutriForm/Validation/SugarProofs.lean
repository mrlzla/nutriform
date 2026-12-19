module
public import NutriForm.Validation.SugarHoldout
public import NutriForm.Insulin.IntegrationProofs

public section
namespace NutriForm.Validation.Sugar

theorem grid_best {a : Fit} {xs : List Fit} :
    (xs.foldl choose a).error ≤ a.error ∧
    ∀ x ∈ xs, (xs.foldl choose a).error ≤ x.error := by
  induction xs generalizing a with
  | nil => simp
  | cons b rest ih =>
    rw [List.foldl_cons]
    have h := ih (a := choose a b)
    have hmin : (choose a b).error ≤ a.error ∧ (choose a b).error ≤ b.error := by
      unfold choose
      split
      · rename_i h; exact ⟨h.le, le_rfl⟩
      · rename_i h; exact ⟨le_rfl, le_of_not_gt h⟩
    refine ⟨h.1.trans hmin.1, ?_⟩
    intro x hx
    rcases List.mem_cons.mp hx with rfl | hx
    · exact h.1.trans hmin.2
    exact h.2 x hx


end NutriForm.Validation.Sugar
