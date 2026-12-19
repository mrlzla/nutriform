module
public import NutriForm.Validation.Interactions
import Mathlib.Tactic.Ring

public section
namespace NutriForm.Validation.Interactions
open Insulin.Drinks

/-- Each shift t adds 2t to the product coefficient. -/
theorem expanded (p : Exposure) (t : Rat) :
    t * aliasTerm p =
      11*t*p.x^2 + 2*t*p.x*p.y - 9*t*p.y^2 - 11*t*p.x + 9*t*p.y := by
  unfold aliasTerm
  ring

theorem design : train.map (fun r => aliasTerm r.dose) = [0,0,0,0,0,0,0] ∧
    aliasTerm (exposure .sucrose) = 0 ∧ aliasTerm (orange false) = -51/625 ∧
    aliasTerm (orange true) = 0 := by decide +kernel

/-- The entire vector of training predictions is invariant under the shift. -/
theorem equivalent (f : Exposure → Rat) (t : Rat) :
    train.map (fun r => f r.dose + t * aliasTerm r.dose) = train.map (fun r => f r.dose) := by
  apply List.map_congr_left
  intro r hr
  have h : aliasTerm r.dose ∈ train.map (fun a => aliasTerm a.dose) :=
    List.mem_map.mpr ⟨r,hr,rfl⟩
  rw [design.1] at h
  simp at h
  simp [h]

theorem arbitrary_pilot_gap (f : Exposure → Rat) (gap : Rat) :
    ∃ t : Rat, (f (orange false) + t * aliasTerm (orange false)) -
      (f (exposure .sucrose) + t * aliasTerm (exposure .sucrose)) = gap := by
  refine ⟨(f (orange false) - f (exposure .sucrose) - gap) * 625/51, ?_⟩
  rw [design.2.1, design.2.2.1]
  ring

/-- Two shared-control contrasts have only two equations. Even if both
main-effect columns were measured and independent, any product coefficient
c can be absorbed into the main effects. p,q are product differences. -/
theorem two_contrasts (x y u v p q z w c : Rat) (h : x*v-y*u ≠ 0) :
    ∃ a b : Rat, a*x + b*y + c*p = z ∧ a*u + b*v + c*q = w := by
  refine ⟨((z-c*p)*v - (w-c*q)*y)/(x*v-y*u),
    (x*(w-c*q) - u*(z-c*p))/(x*v-y*u), ?_, ?_⟩ <;>
    rw [← eq_sub_iff_add_eq, div_mul_eq_mul_div, div_mul_eq_mul_div, ← add_div, div_eq_iff h] <;> ring

/- The extra observation is a design check only. No synthetic outcome is
used for calibration. -/
set_option maxHeartbeats 2000000 in
theorem rank_recovery :
    fit .full train = none ∧ (fit .full (⟨⟨1/2,0⟩,0⟩ :: train)).isSome := by
  decide +kernel

/- Inspect every column of each fitted design against its residual vector. -/
set_option maxHeartbeats 2000000 in
theorem normal_equations :
    (models.mapM fun m => (fit m train).map (·.stationary train)) =
      some [true,true,true,true] := by decide +kernel

set_option maxHeartbeats 2000000 in
theorem pilot_comparison :
    (do
      let a ← fit .additive train
      let b ← fit .product train
      return decide (b.mae < a.mae ∧ a.contrast < b.contrast ∧
        b.contrast < Pilot.contrast ∧ b.contrast + 2 * aliasTerm (orange false) < 0))
      = some true := by decide +kernel

end NutriForm.Validation.Interactions
