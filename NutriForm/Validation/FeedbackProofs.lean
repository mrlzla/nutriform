module
public import NutriForm.Validation.Feedback
public import NutriForm.Insulin.IntegrationProofs
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.Ring
import Mathlib.Tactic.FieldSimp

public section
namespace NutriForm.Insulin.Exposure

theorem crossing_area : positiveArea 30 (-10) 20 = 200 ∧ above 30 (-10) 20 = 20 := by
  decide +kernel

/-- Neither the peak nor AUC determines the other even for nonnegative
piecewise-linear curves with a common start, end and duration. -/
theorem examples :
    (analyze brief 120).map (fun r => (r.peak,r.total,r.positive)) = some (150,12600,1800) ∧
    (analyze broad 120).map (fun r => (r.peak,r.total,r.positive)) = some (120,12600,1800) ∧
    (analyze sustained 120).map (fun r => (r.peak,r.total,r.positive)) = some (150,14400,3600) := by
  decide +kernel

theorem sign_split (t a b : Rat) :
    positiveArea t a b - positiveArea t (-a) (-b) = t*(a+b)/2 := by
  rcases lt_trichotomy 0 a with ha|ha|ha <;>
    rcases lt_trichotomy 0 b with hb|hb|hb <;>
    simp only [positiveArea,above,max_def,neg_pos,neg_nonneg,neg_sub_neg] <;>
    (repeat' first | rw [ite_eq_left (by first | assumption | linarith)] |
      rw [ite_eq_right (by linarith)])
  all_goals try subst a
  all_goals try subst b
  all_goals first | ring1 | (field_simp (disch := linarith); ring)

end NutriForm.Insulin.Exposure

namespace NutriForm.Insulin.Regulation

theorem anchors : signals 36 0 = glucose36 ∧ signals 0 36 = fructose36 ∧ signals 0 0 = water := by
  decide +kernel

theorem kernel_solution : calibrate .energy = some ⟨54,70⟩ := by decide +kernel

theorem calibration_replay (p : Path) :
    (calibrate p).map (fun k => (displacement p k ⟨1/2,1/2⟩ 20 100,
      displacement p k ⟨64/100,36/100⟩ 50 100)) = some (60,45) := by
  cases p <;> decide +kernel

theorem meal_bounds (p : Path) (k : Kernel) (mix : Mix) (c d t : Rat) (s : Appetite) :
    let e := eat p k mix c d t s
    0 ≤ e.remaining ∧ e.remaining ≤ 250 ∧ e.remaining + e.displaced = 250 ∧
      e.next.previous = c-e.displaced := by
  have limits (x : Rat) : 0 ≤ Dynamics.bounded 250 x ∧ Dynamics.bounded 250 x ≤ 250 :=
    ⟨le_min (by decide) (le_max_left ..),min_le_left ..⟩
  simp only [eat]
  exact ⟨sub_nonneg.mpr (limits _).2,sub_le_self _ (limits _).1,sub_add_cancel _ _,trivial⟩

theorem day_balance {m : Integration.Model} {x : Plan} {s : State} {out : Frame}
    (h : day m x s = some out) :
    out.state.body.total = s.body.total + out.net := by
  unfold day at h
  simp only [Option.bind_eq_bind, Option.bind_eq_some_iff] at h
  obtain ⟨_,_,k,_,d,hd,_,_,_,hb,_,hl,_,he,_,hn,hr⟩ := h
  injection hr with eq
  subst out
  have h0 : d.mode = .add ∧ d.compensation = 0 ∧ d.servings = 3 ∧ d.session = Integration.quiet := by
    unfold MealSchedule.prepare at hd
    simp only [Option.bind_eq_bind, Option.bind_eq_some_iff] at hd
    obtain ⟨_,_,_,_,h'⟩ := hd
    injection h' with eq
    subst d
    exact ⟨rfl,rfl,rfl,rfl⟩
  have bal := (Integration.step_balance hn).2
  rw [(Integration.step_balance he).2,(Integration.step_balance hl).2,
    (Integration.step_balance hb).2] at bal
  simp only [Dynamics.Input.net,Dynamics.Input.fat,Dynamics.maintenance,eat] at bal
  simp only [Integration.Day.net,Integration.Day.displaced,h0.1,h0.2.1,h0.2.2.2,
    Integration.quiet,Context.Session.cost,eat]
  rw [bal]
  simp
  ring

end NutriForm.Insulin.Regulation
