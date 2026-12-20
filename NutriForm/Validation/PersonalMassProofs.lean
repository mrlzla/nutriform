module
public import NutriForm.Validation.PersonalMass
import Mathlib.Algebra.Order.Ring.Rat

public section
namespace NutriForm.Validation.PersonalMass

private theorem passed {p : Prop} [Decidable p] {x : Unit}
    (h : (guard p : Option Unit) = some x) : p := by
  by_cases hp : p
  · exact hp
  · simp [guard, hp] at h

/-- The selected parameters belong to the grid and minimize the decoded numerical
    source loss over every grid point. The selected loss is within the checked tolerance
    of exact MAE aggregation over the issued forecasts and observations. -/
theorem fit_sound {source p} (h : fit source = some p) :
    p ∈ candidates ∧
      ∃ numerical exact : Rat,
        Sensitivity.binary64 (sourceLoss source p) = some numerical ∧
        exactSourceLoss source p = some exact ∧
        (numerical - exact).abs ≤ sourceAggregationTolerance ∧
        ∀ q ∈ candidates, ∃ loss : Rat,
          Sensitivity.binary64 (sourceLoss source q) = some loss ∧ numerical ≤ loss := by
  simp only [fit, bind, Option.bind_eq_some_iff, pure, Option.some.injEq] at h
  obtain ⟨_, _, _, _, _, hfinite, best, hbest, numerical, hnumerical,
    exact, hexact, _, htolerance, rfl⟩ := h
  have hmem := List.minOn?_mem hbest
  obtain ⟨selected, hselected, heq⟩ := List.mem_map.mp hmem
  subst best
  change Sensitivity.binary64 (sourceLoss source selected) = some numerical at hnumerical
  refine ⟨hselected, numerical, exact, hnumerical, hexact, passed htolerance, ?_⟩
  intro q hq
  let row := (q, Sensitivity.binary64 (sourceLoss source q))
  have hrow : row ∈ candidates.map (fun p => (p, Sensitivity.binary64 (sourceLoss source p))) :=
    List.mem_map.mpr ⟨q, hq, rfl⟩
  obtain ⟨loss, hloss⟩ := Option.isSome_iff_exists.mp (List.all_eq_true.mp (passed hfinite) row hrow)
  have hlo := List.apply_get_minOn?_le_of_mem (f := fun row => row.2.getD 0) hrow
  rw [List.get_minOn? (List.ne_nil_of_mem hrow), List.minOn_eq_of_minOn?_eq_some hbest] at hlo
  exact ⟨loss, hloss, by simpa only [hnumerical, hloss, Option.getD_some] using hlo⟩

end NutriForm.Validation.PersonalMass
