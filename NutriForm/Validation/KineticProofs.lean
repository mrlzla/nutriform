module
import Mathlib.Algebra.Order.Field.Rat
import Mathlib.Tactic.Ring
import Mathlib.Tactic.Linarith

/-! Exact algebra for the implicit turnover update used by Artery.advance.
    These results concern individual scalar transitions with a constant source
    and known time step. They do not prove numerical or clinical accuracy. -/
public section
namespace NutriForm.Validation.KineticProofs

def agrees (start finish dt source removal : Rat) : Prop :=
  finish * (1 + dt * removal) = start + dt * source

theorem update_agrees {x dt u k : Rat} (h : 1 + dt*k ≠ 0) :
    agrees x ((x + dt*u)/(1 + dt*k)) dt u k := by
  unfold agrees
  exact div_mul_cancel₀ _ h

/-- A continuum of equally compatible rates when only one step is observed. -/
theorem one_step_ambiguity {x y dt u k : Rat} (obs : agrees x y dt u k)
    (t : Rat) : agrees x y dt (u + t*y) (k+t) := by
  unfold agrees at *
  linarith

theorem feasible_shift {x y dt u k t : Rat} (obs : agrees x y dt u k)
    (hy : 0 ≤ y) (hu : 0 ≤ u) (hk : 0 ≤ k) (ht : 0 < t) :
    0 ≤ u+t*y ∧ k < k+t ∧ 0 ≤ k+t ∧ agrees x y dt (u+t*y) (k+t) :=
  ⟨add_nonneg hu (mul_nonneg ht.le hy), lt_add_of_pos_right _ ht,
    add_nonneg hk ht.le, one_step_ambiguity obs t⟩

/-- For two steps sharing rates, distinct terminal stocks and nonzero
    intervals suffice for uniqueness. Existence is a separate condition. -/
theorem two_steps_unique {x y z a b u k v h : Rat}
    (ha : a ≠ 0) (hb : b ≠ 0) (hyz : y ≠ z)
    (a₁ : agrees x y a u k) (b₁ : agrees y z b u k)
    (a₂ : agrees x y a v h) (b₂ : agrees y z b v h) :
    u = v ∧ k = h := by
  unfold agrees at *
  have h₁ : y*(k-h) = u-v := by
    apply mul_left_cancel₀ ha
    linarith
  have h₂ : z*(k-h) = u-v := by
    apply mul_left_cancel₀ hb
    linarith
  have hc : (y-z)*(k-h) = 0 := by linarith
  have eq := sub_eq_zero.mp ((mul_eq_zero.mp hc).resolve_left (sub_ne_zero.mpr hyz))
  rw [eq, sub_self, mul_zero] at h₁
  exact ⟨sub_eq_zero.mp h₁.symm,eq⟩

end NutriForm.Validation.KineticProofs
