module

public import NutriForm.Insulin.Storage
public import Mathlib.Algebra.Order.Field.Rat
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.Positivity

public section
namespace NutriForm.Insulin

theorem allocate_invariants {m : Storage} {s : Stores} {net limit : Rat}
    (hs : s.valid m) (hl : 0 ≤ limit) (budget : 0 ≤ s.total + net) :
    (allocate m s net limit).valid m ∧
    (allocate m s net limit).total = s.total + net := by
  obtain ⟨ha, hc, ho⟩ := hs
  unfold Stores.total at budget
  unfold allocate
  split
  · rename_i hn
    let x := min net (min limit (m.capacity - s.adipose))
    have hx : 0 ≤ x := le_min hn (le_min hl (sub_nonneg.mpr hc))
    have hn' : x ≤ net := min_le_left _ _
    have hc' : x ≤ m.capacity - s.adipose :=
      (min_le_right _ _).trans (min_le_right _ _)
    change (0 ≤ s.adipose + x ∧ s.adipose + x ≤ m.capacity ∧ 0 ≤ s.other + (net - x)) ∧
      s.adipose + x + (s.other + (net - x)) = s.adipose + s.other + net
    exact ⟨⟨by linarith, by linarith, by linarith⟩, by linarith⟩
  · simp only [Stores.valid, Stores.total]
    rcases le_total 0 (s.other + net) with h | h
    · rw [min_eq_left h, max_eq_right h]
      exact ⟨⟨by linarith, by linarith, h⟩, by linarith⟩
    · rw [min_eq_right h, max_eq_left h]
      exact ⟨⟨by linarith, by linarith, le_rfl⟩, by linarith⟩

/-- A surplus can be completely buffered iff both deposition limits permit it. -/
theorem overflow_iff (m : Storage) (s : Stores) {net limit : Rat} (h : 0 ≤ net) :
    s.other < (allocate m s net limit).other ↔
      limit < net ∨ m.capacity - s.adipose < net := by
  simp [allocate, h, sub_pos, min_lt_iff]

theorem period_invariants {m : Storage} {s t : Stores} {d : Day} {n : Nat}
    (h : period m s d n = some t) :
    t.valid m ∧ t.total = s.total + (n : Rat) * d.net := by
  unfold period at h
  dsimp only at h
  split at h
  · rename_i hv
    obtain ⟨hm, hs, _, _, hb⟩ := hv
    injection h with he
    subst t
    exact allocate_invariants hs (mul_nonneg (by positivity) hm.2) hb
  · contradiction

private theorem schedule_invariants (m : Storage) (s t : Stores)
    (plan : List (Day × Nat)) (hs : s.valid m)
    (h : plan.foldlM (fun u block => period m u block.1 block.2) s = some t) :
    t.valid m ∧ t.total = s.total + planNet plan := by
  induction plan generalizing s with
  | nil =>
    change some s = some t at h
    obtain rfl := Option.some.inj h
    simpa [planNet] using hs
  | cons p rest ih =>
    cases hstep : period m s p.1 p.2 with
    | none => simp [List.foldlM_cons, hstep] at h
    | some u =>
      have hu := period_invariants hstep
      have hrest := ih u hu.1 (by simpa [List.foldlM_cons, hstep] using h)
      refine ⟨hrest.1, ?_⟩
      rw [hrest.2, hu.2]
      simp [planNet, add_assoc]

/-- Every successful plan preserves capacity, nonnegativity and signed energy balance. -/
theorem run_invariants {m : Storage} {s t : Stores} {plan : List (Day × Nat)}
    (h : run m s plan = some t) :
    t.valid m ∧ t.total = s.total + planNet plan := by
  unfold run at h
  split at h
  · rename_i hv
    exact schedule_invariants m s t plan hv.2 h
  · contradiction

end NutriForm.Insulin
