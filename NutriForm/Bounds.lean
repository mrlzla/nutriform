module

public import NutriForm.Model
public import Mathlib.Tactic.Linarith

public section

namespace NutriForm

/-- Feasible absorption is exactly the closed interval for a valid observation. -/
theorem feasible_iff (o : Observation) (a : Rat) :
    Feasible o a ↔ o.valid ∧ o.lower ≤ a ∧ a ≤ o.upper := by
  unfold Feasible Observation.valid Observation.lower Observation.upper
  rw [max_le_iff]
  constructor
  · rintro ⟨u, hStomach, hAbsorption, hOutside, hCap, hDose⟩
    exact ⟨⟨by linarith, hStomach, by linarith, by linarith⟩,
      ⟨hAbsorption, by linarith⟩, by linarith⟩
  · rintro ⟨⟨_, hStomach, _, _⟩, ⟨hAbsorption, hLower⟩, hUpper⟩
    exact ⟨o.dose - o.stomach - a, hStomach, hAbsorption,
      by linarith, by linarith, by linarith⟩

/-- Both bounds are attained for every valid observation. -/
theorem endpoints (o : Observation) (h : o.valid) :
    Feasible o o.lower ∧ Feasible o o.upper := by
  have hOrder : o.lower ≤ o.upper :=
    max_le (sub_nonneg.mpr h.2.2.1) (sub_le_self _ h.2.2.2)
  exact ⟨(feasible_iff o o.lower).mpr ⟨h, le_rfl, hOrder⟩,
    (feasible_iff o o.upper).mpr ⟨h, hOrder, le_rfl⟩⟩

/-- Positive absorption is forced when the cap is below the dose minus the stomach amount. -/
theorem required_positive_iff (o : Observation) (h : o.valid) :
    (∀ a, Feasible o a → 0 < a) ↔ o.cap < o.dose - o.stomach := by
  calc
    (∀ a, Feasible o a → 0 < a) ↔ 0 < o.lower := by
      constructor
      · intro hPositive
        exact hPositive o.lower (endpoints o h).1
      · intro hPositive a hFeasible
        exact lt_of_lt_of_le hPositive ((feasible_iff o a).mp hFeasible).2.1
    _ ↔ o.cap < o.dose - o.stomach := by
      simp [Observation.lower, sub_pos]

/-- The width of the absorption interval is the smaller of the remaining dose and the cap. -/
theorem interval_width (o : Observation) : o.upper - o.lower = min o.upper o.cap := by
  unfold Observation.lower Observation.upper
  rcases le_total (o.dose - o.stomach) o.cap with h | h
  · rw [min_eq_left h, max_eq_left (sub_nonpos.mpr h), sub_zero]
  · rw [min_eq_right h, max_eq_right (sub_nonneg.mpr h)]
    linarith

/-- A valid observation determines absorption exactly when the cap or remaining dose is zero. -/
theorem feasible_unique_iff (o : Observation) (h : o.valid) :
    (∃! a : Rat, Feasible o a) ↔ o.cap = 0 ∨ o.stomach = o.dose := by
  have hEnds := endpoints o h
  constructor
  · rintro ⟨a, _, hUnique⟩
    have hEq : o.lower = o.upper :=
      (hUnique o.lower hEnds.1).trans (hUnique o.upper hEnds.2).symm
    have hZero := interval_width o
    rw [hEq, sub_self] at hZero
    rcases min_choice o.upper o.cap with hUpper | hCap
    · exact Or.inr (sub_eq_zero.mp (hZero.trans hUpper).symm).symm
    · exact Or.inl (hZero.trans hCap).symm
  · intro hCase
    have hZero : o.upper - o.lower = 0 := by
      rw [interval_width]
      rcases hCase with hCap | hStomach
      · rw [hCap]
        exact min_eq_right (sub_nonneg.mpr h.2.2.1)
      · have hUpper : o.upper = 0 := sub_eq_zero.mpr hStomach.symm
        rw [hUpper, min_eq_left h.2.2.2]
    refine ⟨o.upper, hEnds.2, ?_⟩
    intro a hFeasible
    obtain ⟨_, hLower, hUpper⟩ := (feasible_iff o a).mp hFeasible
    exact le_antisymm hUpper ((sub_eq_zero.mp hZero) ▸ hLower)

end NutriForm
