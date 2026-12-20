module
public import NutriForm.Causality
import Mathlib.Tactic.Ring
import Mathlib.Tactic.FieldSimp

/-! Exact identification conditions for the continuous trial contrasts.
    These idealized results do not assert that a release is complete. -/
public section
namespace NutriForm.Causality.Trial

/-- At each baseline stratum the randomized arms identify both potential
    means. If their contrast transports and all target strata have support,
    target weighting identifies the target average contrast. -/
theorem standardization {ι : Type} [Fintype ι]
    (weight : ι → Rat) (source target arm : ι → Bool → Rat)
    (randomized : ∀ i a, weight i ≠ 0 → arm i a = source i a)
    (transport : ∀ i, weight i ≠ 0 →
      source i true - source i false = target i true - target i false) :
    ∑ i, weight i * (arm i true - arm i false) =
    ∑ i, weight i * (target i true - target i false) := by
  apply Finset.sum_congr rfl
  intro i _
  by_cases hw : weight i = 0
  · simp [hw]
  · rw [randomized i true hw, randomized i false hw, transport i hw]

/-- In a randomized comparison, expected inverse-probability weighted
    contribution recovers the potential response difference for one unit.
    Only the marginal assignment probability is needed for this identity. -/
theorem assigned_contrast (low control p : Rat) (hp : 0 < p) (hq : p < 1) :
    p * (low / p) + (1 - p) * (-control / (1 - p)) = low - control := by
  have hn : 0 < 1-p := sub_pos.mpr hq
  field_simp
  ring

/-- If missing active-arm responses exceed the observed mean by d and
    missing controls fall short by d, the contrast shifts by the sum of
    missing proportions times d. -/
theorem selection_shift (a c ma mc d : Rat) :
    ((1-ma)*a + ma*(a+d)) - ((1-mc)*c + mc*(c-d)) =
    a - c + (ma+mc)*d := by ring

/-- Two mechanisms agree on every observed (assignment, mediator, response)
    tuple when mediator follows assignment. Setting the mediator separately
    would distinguish them. Thus even a randomized assignment alone does
    not generally identify a controlled direct effect. -/
theorem mediation_not_identified :
    ¬ ∃ estimator : (Bool → Bool × Bool) → Bool, ∀ outcome : Bool → Bool → Bool,
      estimator (fun t => (t,outcome t t)) = outcome true false := by
  rintro ⟨f,h⟩
  have direct := h (fun t _ => t)
  have mediated := h (fun _ m => m)
  exact Bool.noConfusion (direct.symm.trans mediated)

/-- A second-period comparison alone only fixes a difference between
    treatment and carryover. -/
theorem same_second_period (direct residual extra : Rat) :
    (direct+extra)-(residual+extra) = direct-residual := by ring

end NutriForm.Causality.Trial
