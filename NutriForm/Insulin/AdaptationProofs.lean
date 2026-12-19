module
public import NutriForm.Insulin.Adaptation
public import NutriForm.Insulin.DynamicsProofs
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.NormNum
import Mathlib.Tactic.Ring

@[expose] public section
namespace NutriForm.Insulin.Adaptation

open Dynamics Context

theorem update_valid (m : Memory) (exercise hours net : Rat) :
    (update m exercise hours net).valid :=
  ⟨bounded_limits (by decide) _, bounded_limits (by decide) _,
   bounded_limits (by decide) _, bounded_limits (by decide) _⟩

theorem overnight_valid {m : Memory} (hm : m.valid) (hours : Rat) :
    (overnight m hours).valid :=
  ⟨hm.1, hm.2.1, bounded_limits (by decide) _, hm.2.2.2⟩

theorem roll_valid {s t : Memory} {d : Day} (h : roll s d = some t) : t.valid := by
  unfold roll at h
  split at h
  · have eq := Option.some.inj h
    rw [← eq]
    exact update_valid _ _ _ _
  · contradiction

theorem roll_some {s : Memory} {d : Day} (hs : s.valid) (hd : d.valid) :
    roll s d = some (update s (exerciseKcal d.session) d.session.sleepHours d.netSurplus) := by
  simp [roll, hs, hd]

theorem schedule_valid {s t : Memory} {days : List Day}
    (h : rollSchedule s days = some t) : t.valid := by
  have invariant : ∀ (days : List Day) (s : Memory), s.valid →
      days.foldlM roll s = some t → t.valid := by
    intro days
    induction days with
    | nil =>
      intro s hs he
      simp only [List.foldlM_nil, pure, Option.some.injEq] at he
      rwa [← he]
    | cons d days ih =>
      intro s hs he
      cases hr : roll s d with
      | none => simp [List.foldlM_cons, hr] at he
      | some a =>
        apply ih a (roll_valid hr)
        simpa [List.foldlM_cons, hr] using he
  unfold rollSchedule at h
  split at h
  · exact invariant days s ‹s.valid› h
  · contradiction

theorem factors_positive {m : Memory} (hm : m.valid) :
    0 < hepaticFactor m ∧ 0 < peripheralFactor m := by
  rcases hm with ⟨⟨hr, _⟩, ⟨hf, _⟩, ⟨_, hd⟩, ⟨hs, hs'⟩⟩
  constructor
  · unfold hepaticFactor
    apply div_pos <;> linarith
  · unfold peripheralFactor
    exact mul_pos (mul_pos (by linarith) (by linarith)) (by linarith)

theorem settings_valid {p : Settings} {m : Memory} (hp : p.valid) (hm : m.valid) :
    (settings p m).valid := by
  have h := factors_positive hm
  rcases hp with ⟨a,b,c,d,e,f,g,i,j,k,l,n,o,hp,pp,q⟩
  exact ⟨a,b,c,d,e,f,g,i,j,k,l,n,o,mul_pos hp h.1,mul_pos pp h.2,q⟩

theorem cost_nonnegative {d : Day} (hd : d.valid) : 0 ≤ d.session.cost := by
  have hm : 1 ≤ d.session.activity.met := by cases d.session.activity <;> decide +kernel
  exact div_nonneg (mul_nonneg (mul_nonneg (sub_nonneg.mpr hm) hd.2.2.1.le) hd.1)
    (by decide)

theorem active_settings_valid {p : Settings} {m : Memory} {d : Day}
    (hp : p.valid) (hm : m.valid) (hd : d.valid) :
    (activeSettings p m d.session).valid := by
  rcases settings_valid hp hm with ⟨a,b,c,d,e,f,g,i,j,k,l,n,o,hp,pp,_⟩
  exact ⟨a,b,c,d,e,f,g,i,j,k,l,n,o,hp,pp,
    mul_nonneg hd.2.2.2.2.2.1 (cost_nonnegative hd)⟩

theorem rested_settings (p : Settings) : settings p Memory.rested = p := by
  cases p
  simp [settings, Memory.rested, hepaticFactor, peripheralFactor]

theorem rested_update : update Memory.rested 0 (17/2) 0 = Memory.rested := by decide +kernel

/-- With a positive sleep debt, sleeping for at least the reference duration
strictly decreases the debt in one step. -/
theorem debt_decreases {debt hours : Rat} (hd : 0 < debt) (hh : 17/2 ≤ hours) :
    sleepDebtNext debt hours < debt := by
  unfold sleepDebtNext bounded
  exact lt_of_le_of_lt (min_le_right _ _) (max_lt hd (by linarith))

theorem sleep_duration_effect {debt short long : Rat} (h : short ≤ long) :
    sleepDebtNext debt long ≤ sleepDebtNext debt short := by
  unfold sleepDebtNext bounded
  exact min_le_min_left _ (max_le_max_left _ (by linarith))

private theorem bounded_self {cap x : Rat} (hx : 0 ≤ x) (hcap : x ≤ cap) :
    bounded cap x = x := by simp [bounded, max_eq_right hx, min_eq_right hcap]

/-- At reference sleep, no exercise and nonpositive net energy, each memory
decays by its own retention factor. -/
theorem quiet_recovery {m : Memory} {net : Rat} (hm : m.valid) (hn : net ≤ 0) :
    update m 0 (17/2) net =
      ⟨3/8 * m.residual, 27/28 * m.fitness, 9/10 * m.sleepDebt, 6/7 * m.surplus⟩ := by
  rcases hm with ⟨⟨hr, hr'⟩, ⟨hf, hf'⟩, ⟨hd, hd'⟩, ⟨hs, hs'⟩⟩
  have hnet : bounded 2 (net / 1250) = 0 := by
    simp [bounded, max_eq_left (show net / 1250 ≤ 0 by linarith)]
  simp only [update, hnet, zero_div, add_zero, sleepDebtNext, add_sub_cancel_right]
  have zeroDose : bounded 1 0 = 0 := by decide +kernel
  rw [zeroDose]
  simp only [zero_div, add_zero]
  rw [bounded_self (by linarith : 0 ≤ 3/8 * m.residual) (by linarith : 3/8 * m.residual ≤ 1),
      bounded_self (by linarith : 0 ≤ 27/28 * m.fitness) (by linarith : 27/28 * m.fitness ≤ 1),
      bounded_self (by linarith : 0 ≤ 9/10 * m.sleepDebt) (by linarith : 9/10 * m.sleepDebt ≤ 9),
      bounded_self (by linarith : 0 ≤ 6/7 * m.surplus) (by linarith : 6/7 * m.surplus ≤ 2)]

/-- A second equal bout changes both retained exercise states. A rest day
after a bout still carries positive residual and accumulated exercise. -/
theorem repeated_bouts :
    let first := update Memory.rested 175 (17/2) 0
    let repeated := update first 175 (17/2) 0
    let rested := update first 0 (17/2) 0
    first.residual < repeated.residual ∧ first.fitness < repeated.fitness ∧
      0 < rested.residual ∧ 0 < rested.fitness := by decide +kernel

theorem run_day_balance {p : Settings} {s t : State} {u : Input} {x : Session}
    (h : runDay p s u x = some t) : t.tissue.total = s.tissue.total + 4*u.net - x.cost := by
  let d : Day := ⟨x, 4 * u.net - x.cost⟩
  let morning := overnight s.memory x.sleepHours
  let ordinary := settings p morning
  change (do
    let next ← roll s.memory d
    let a ← Dynamics.run ordinary s.tissue [u,u]
    let b ← Dynamics.run (activeSettings p morning x) a.state [Context.activeInput u x]
    let c ← Dynamics.run ordinary b.state [u]
    pure ⟨c.state, next⟩) = some t at h
  cases hm : roll s.memory d with
  | none => simp [hm] at h
  | some m =>
    cases ha : Dynamics.run ordinary s.tissue [u,u] with
    | none => simp [hm, ha] at h
    | some a =>
      cases hb : Dynamics.run (activeSettings p morning x) a.state [Context.activeInput u x] with
      | none => simp [hm, ha, hb] at h
      | some b =>
        cases hc : Dynamics.run ordinary b.state [u] with
        | none => simp [hm, ha, hb, hc] at h
        | some c =>
          simp [hm, ha, hb, hc] at h
          subst t
          rw [(run_balance hc).2.1, (run_balance hb).2.1, (run_balance ha).2.1]
          simp only [List.map_cons, List.map_nil, List.sum_cons, List.sum_nil,
            Context.activeInput, Input.net, Input.fat]
          ring

end NutriForm.Insulin.Adaptation
