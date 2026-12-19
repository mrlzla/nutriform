module
public import NutriForm.Validation.MealTransfer
public import NutriForm.Insulin.IntegrationProofs
import Mathlib.Tactic.Ring
import Mathlib.Tactic.Linarith

public section
namespace NutriForm.Insulin.MealSchedule

theorem window_balance (p : Matrix.Processing) (n : Nat) :
    (window p n).bins.sum + (window p n).residual = 1 := by
  unfold window
  rw [Matrix.run_conserves]
  simp [Matrix.Compartments.total]

theorem window_bounds (p : Matrix.Processing) (n : Nat) :
    0 ≤ (window p n).bins.sum ∧ (window p n).bins.sum ≤ 1 := by
  have h := Matrix.run_nonnegative (deliveries (FiberKinetics.settingsFor p {}) n)
    (FiberKinetics.settingsFor p {}).intestinalPerBin
    (s := ⟨1,0⟩) (by decide) (by decide)
  have nonneg (xs : List Rat) (hx : ∀ a ∈ xs, 0 ≤ a) : 0 ≤ xs.sum := by
    induction xs with
    | nil => simp
    | cons x rest ih =>
      rw [List.sum_cons]
      exact add_nonneg (hx x (by simp)) (ih fun a ha => hx a (by simp [ha]))
  have hr : 0 ≤ (window p n).residual := add_nonneg h.2.1 h.2.2
  exact ⟨nonneg _ h.1, le_trans (le_add_of_nonneg_right hr) (window_balance p n).le⟩

theorem compensation_balance {m : Integration.Model} {s t : Integration.State}
    {d : Integration.Day} (hd : Integration.day m s d = some t) :
    t.body.total + 4*d.displaced + 4*d.unabsorbed + d.session.cost =
      s.body.total + 4*d.grams := by
  rw [Integration.day_balance hd]
  unfold Integration.Day.net
  ring

end NutriForm.Insulin.MealSchedule

namespace NutriForm.Validation.Meals

theorem fitted_displacement : Compensation.fitted = some (14900/91169) := by decide +kernel

theorem optimal_displacement (x : Rat) :
    let loss := fun c : Rat => (430*c-40)^2 + (424*c-100)^2
    loss x - loss (14900/91169) = 364676*(x-14900/91169)^2 := by
  dsimp
  ring

theorem pairing_zero (b : Pairing.Additions) : Pairing.predict b ⟨0,0,0⟩ = 0 := by
  simp [Pairing.predict]

theorem first_unchanged (x : Order.Response) : Order.predict .first x = x := by
  simp [Order.predict]

theorem order_anchor : Order.predict .last Order.breadFirst = Order.breadLast := by
  decide +kernel

theorem juice_pair_scores :
    let better := fun (rows : Option (List Result)) =>
      ((rows.bind mae).map fun e => decide (e.2 < e.1)) = some true
    better (Pairing.comparisons false) ∧ better (Pairing.comparisons true) := by
  decide +kernel

end NutriForm.Validation.Meals
