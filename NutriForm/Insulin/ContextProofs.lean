module
public import NutriForm.Insulin.Context
public import NutriForm.Insulin.Drinks
public import NutriForm.Insulin.DynamicsProofs
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.Ring

public section
namespace NutriForm.Insulin
open Dynamics

namespace Context

theorem cost_nonnegative {x : Session} (h : x.valid) : 0 ≤ x.cost := by
  have hm : 1 ≤ x.activity.met := by cases x.activity <;> decide +kernel
  exact div_nonneg (mul_nonneg (mul_nonneg (sub_nonneg.mpr hm) h.2.2.1.le) h.1) (by decide)

theorem day_balance {p : Settings} {s t : State} {u : Input} {x : Session}
    (h : day p s u x = some t) : t.total = s.total + 4*u.net - x.cost := by
  cases ha : Dynamics.run (sleepSettings p x.sleepHours) s [u,u] with
  | none => simp [day, ha] at h
  | some a =>
    cases hb : Dynamics.run (activeSettings p x) a.state [activeInput u x] with
    | none => simp [day, ha, hb] at h
    | some b =>
      cases hc : Dynamics.run (sleepSettings p x.sleepHours) b.state [u] with
      | none => simp [day, ha, hb, hc] at h
      | some c =>
        simp [day, ha, hb, hc] at h
        unfold guard at h
        split at h <;> simp at h
        subst t
        rw [(run_balance hc).2.1, (run_balance hb).2.1, (run_balance ha).2.1]
        simp only [List.map_cons, List.map_nil, List.sum_cons, List.sum_nil, activeInput, Input.net, Input.fat]
        ring

theorem transfer_direction :
    (Breaks.predict Breaks.testSit).insulin < Breaks.testSit.insulin ∧
    Breaks.testLight.insulin < (Breaks.predict Breaks.testSit).insulin ∧
    Breaks.testLight.glucose < (Breaks.predict Breaks.testSit).glucose := by
  decide +kernel

theorem rested (p : Settings) : sleepSettings p (17/2) = p := by
  simp [sleepSettings]

end Context

namespace Drinks

theorem composition (d : Drink) :
    d.glucoseShare + d.fructoseShare + d.otherShare = 1 ∧ 0 ≤ d.fructoseShare ∧
      d.fructoseShare ≤ 1 := by cases d <;> decide +kernel

theorem step_balance {p : Settings} {s t : State} {m : Mode} {d : Drink} {g r : Rat}
    (h : step p s m d g r = some t) :
    t.total = s.total + (dailyStep m g).net := by
  cases hs : Dynamics.step p s (remaining (dailyStep m g) d g r) with
  | none => simp [step, hs] at h
  | some a =>
    simp [step, hs] at h
    unfold guard at h
    split at h <;> simp at h
    subst t
    have he := (Dynamics.step_balance hs).2.1
    simp only [State.total, Feeding.Pools.total, remaining, Input.net, Input.fat] at he
    simp only [divert, State.total, Feeding.Pools.total, Input.net, Input.fat]
    linarith

theorem dose_balance (m : Mode) (g : Rat) :
    (dailyStep m g).net = if m = .add then g else 0 := by
  cases m <;> simp [dailyStep, maintenance, Input.net, Input.fat] <;> ring

/-- Without an extra fructose pathway all equal-carbohydrate drinks have
identical trajectories by construction. This is a restriction on the model. -/
theorem equal_carb_null (p : Settings) (s : State) (m : Mode) (g : Rat) (a b : Drink) :
    step p s m a g 0 = step p s m b g 0 := by
  simp [step, remaining, divert]

theorem pilot_contrast : Pilot.contrast = 3/5 ∧ 1/20 < Pilot.betweenP := by decide +kernel

end Drinks
end NutriForm.Insulin

namespace NutriForm.Insulin

theorem Context.Sleep.direction_reversed :
    1 < Context.Sleep.predicted ∧ Context.Sleep.observed < 1 := by decide +kernel

/-- A statement about a deterministic map of direct beverage glucose to
reported medians. It makes no claim that group medians are known true effects. -/
theorem Drinks.Tracer.minimum_error (e : Rat) :
    (∃ f : Rat → Rat, |f 0 - control| ≤ e ∧
        |f (dose * Drink.fructose.glucoseShare) - fructose| ≤ e) ↔ tolerance ≤ e := by
  have zero : dose * Drink.fructose.glucoseShare = 0 := by decide +kernel
  rw [zero]
  simp only [abs_le, tolerance, control, fructose]
  constructor
  · rintro ⟨f,⟨a,b⟩,⟨c,d⟩⟩
    linarith
  · intro h
    exact ⟨fun _ => 144/10, ⟨by linarith, by linarith⟩, ⟨by linarith, by linarith⟩⟩

theorem Drinks.Tracer.sucrose_miss :
    glucoseOnly 40 < additive 40 40 ∧ additive 40 40 < sucrose := by decide +kernel

end NutriForm.Insulin
