module
public import NutriForm.Insulin.Products
public import NutriForm.Insulin.DynamicsProofs
public import NutriForm.Insulin.FructoseProofs
public import NutriForm.Insulin.MatrixProofs
public import NutriForm.Insulin.AdaptationProofs
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.Ring

public section
namespace NutriForm.Insulin.Integration

theorem fast_valid (p : Product) (s : Matrix.Sensitivity) :
    0 ≤ (p.food s).fastFraction ∧ (p.food s).fastFraction ≤ 1 := by
  have hn := Matrix.absorbWith_nonnegative s p.processing 1
  have h := Matrix.absorbWith_conserves s p.processing 1
  rw [max_eq_right (by decide : (0 : Rat) ≤ 1)] at h
  have hr : 0 ≤ (Matrix.absorbWith s p.processing 1).residual :=
    add_nonneg hn.2.1 hn.2.2
  have hs (xs : List Rat) (hx : ∀ a ∈ xs, 0 ≤ a) : 0 ≤ xs.sum := by
    induction xs with
    | nil => simp
    | cons x rest ih =>
      rw [List.sum_cons]
      exact add_nonneg (hx x (by simp)) (ih fun a ha => hx a (by simp [ha]))
  exact ⟨hs _ hn.1, le_trans (le_add_of_nonneg_right hr) h.le⟩

theorem delivery_balance (m : Model) (b : Body) (a : Meal) :
    let d := deliver m b a
    d.nowG + d.nowF + d.laterG + d.laterF = b.gutOther + b.gutFructose + 4*a.grams := by
  simp only [deliver]
  ring

theorem finish_balance {p : Dynamics.Settings} {m : Model} {u : Dynamics.Input}
    {b : Body} {a : Meal} {f : Fructose.Fate} {t : Dynamics.Frame}
    (hf : Fructose.route ((deliver m b a).nowF / 4) = some f)
    (ht : Dynamics.step p b.tissue (adjusted u b (deliver m b a) f) = some t) :
    (finish p m u b (deliver m b a) f t.state).total = b.total + u.net + 4*a.grams := by
  have he := (Dynamics.step_balance ht).2.1
  have hg := Fructose.route_conserves hf
  have hd := delivery_balance m b a
  simp only [Fructose.Fate.total, Fructose.Fate.modeled] at hg
  simp only [adjusted, Dynamics.Input.net, Dynamics.Input.fat,
    Dynamics.State.total, Feeding.Pools.total] at he
  simp only [finish, Body.total, Dynamics.State.total, Feeding.Pools.total,
    Dynamics.Input.net, Dynamics.Input.fat]
  linarith only [he, hg, hd]

theorem step_balance {p : Dynamics.Settings} {m : Model} {u : Dynamics.Input}
    {b out : Body} {a : Meal} (h : step p m u b a = some out) :
    out.valid p ∧ out.total = b.total + u.net + 4*a.grams := by
  unfold step at h
  simp only [Option.bind_eq_bind, Option.bind_eq_some_iff] at h
  obtain ⟨_, _, f, hf, t, ht, _, hv, hr⟩ := h
  simp [guard] at hv
  injection hr with heq
  subst out
  exact ⟨hv, finish_balance hf ht⟩

theorem day_balance {m : Model} {s t : State} {x : Day} (h : day m s x = some t) :
    t.body.total = s.body.total + x.net := by
  unfold day at h
  simp only [Option.bind_eq_bind, Option.bind_eq_some_iff] at h
  obtain ⟨_, hv, _, _, a, ha, b, hb, c, hc, d, hd, he⟩ := h
  injection he with heq
  subst t
  have n : x.servings = 3 ∨ x.servings = 4 := by
    unfold guard at hv
    split at hv
    · rename_i h; exact h.1
    · contradiction
  have last := (step_balance hd).2
  rw [(step_balance hc).2, (step_balance hb).2, (step_balance ha).2] at last
  change d.total = _
  rw [last]
  rcases n with n | n <;>
    simp [Day.net, Day.background, n, Context.activeInput, Dynamics.Input.net,
      Dynamics.Input.fat, Dynamics.maintenance] <;> ring

theorem run_balance {m : Model} {xs : List Day} {t : State} (h : run m xs = some t) :
    t.body.total = initial.body.total + (xs.map Day.net).sum := by
  suffices ∀ s : State, xs.foldlM (day m) s = some t →
      t.body.total = s.body.total + (xs.map Day.net).sum from this initial h
  clear h
  induction xs with
  | nil =>
    intro s hs
    change some s = some t at hs
    rw [Option.some.inj hs]
    simp
  | cons x rest ih =>
    intro s hs
    cases hx : day m s x with
    | none => simp [List.foldlM_cons, hx] at hs
    | some a =>
      have hrest := ih a (by simpa [List.foldlM_cons, hx] using hs)
      rw [hrest, day_balance hx]
      simp [add_assoc]

end NutriForm.Insulin.Integration
