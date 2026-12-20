module
public import NutriForm.Validation.AdiposeLong
import Mathlib.Algebra.Order.Ring.Rat
import Mathlib.Tactic.Linarith

public section
namespace NutriForm.Validation.AdiposeLong

private theorem mapM_correspondence {α β : Type} (f : α → Option β) (xs : List α)
    (ys : List β) (h : xs.mapM f = some ys) :
    (∀ x ∈ xs, ∃ y ∈ ys, f x = some y) ∧ (∀ y ∈ ys, ∃ x ∈ xs, f x = some y) := by
  induction xs generalizing ys with
  | nil =>
    simp only [List.mapM_nil, pure, Option.some.injEq] at h
    subst ys
    simp
  | cons x xs ih =>
    simp only [List.mapM_cons, bind, Option.bind_eq_some_iff, pure, Option.some.injEq] at h
    obtain ⟨y, hy, ys, hys, rfl⟩ := h
    obtain ⟨forward, backward⟩ := ih ys hys
    constructor
    · intro a ha
      rcases List.mem_cons.mp ha with rfl | ha
      · exact ⟨y, List.mem_cons_self, hy⟩
      · obtain ⟨b, hb, hab⟩ := forward a ha
        exact ⟨b, List.mem_cons.mpr (Or.inr hb), hab⟩
    · intro b hb
      rcases List.mem_cons.mp hb with rfl | hb
      · exact ⟨x, List.mem_cons_self, hy⟩
      · obtain ⟨a, ha, hab⟩ := backward b hb
        exact ⟨a, List.mem_cons.mpr (Or.inr ha), hab⟩

private theorem foldl_better_sound (rest : List Score) (first : Score) :
    let best := rest.foldl better first
    (best = first ∨ best ∈ rest) ∧ best.exact ≤ first.exact ∧
      ∀ score ∈ rest, best.exact ≤ score.exact := by
  induction rest generalizing first with
  | nil => simp
  | cons next rest ih =>
    simp only [List.foldl_cons, better]
    split <;> rename_i h
    · obtain ⟨hmem, hnext, hrest⟩ := ih next
      refine ⟨Or.inr (List.mem_cons.mpr hmem), hnext.trans h.le, ?_⟩
      intro score hm
      rcases List.mem_cons.mp hm with rfl | hm
      · exact hnext
      · exact hrest score hm
    · obtain ⟨hmem, hfirst, hrest⟩ := ih first
      refine ⟨hmem.imp_right (fun hm => List.mem_cons.mpr (Or.inr hm)), hfirst, ?_⟩
      intro score hm
      rcases List.mem_cons.mp hm with rfl | hm
      · exact hfirst.trans (le_of_not_gt h)
      · exact hrest score hm

private theorem select_sound {scores : List Score} {best : Score}
    (h : select scores = some best) :
    best ∈ scores ∧ ∀ score ∈ scores, best.exact ≤ score.exact := by
  cases scores with
  | nil => simp [select] at h
  | cons first rest =>
    simp only [select, Option.some.injEq] at h
    subst best
    obtain ⟨hm, hfirst, hr⟩ := foldl_better_sound rest first
    refine ⟨List.mem_cons.mpr hm, fun score hm => ?_⟩
    rcases List.mem_cons.mp hm with rfl | hm
    · exact hfirst
    · exact hr score hm

theorem evaluate_sound {src : Array Visits} {p : Parameters} {s : Score}
    (h : evaluate src p = some s) :
    s.parameters = p ∧ exactSSE (samples src p) = some s.exact ∧
      Sensitivity.binary64 (floatSSE (samples src p)) = some s.rounded ∧
      (s.rounded - s.exact).abs ≤ scoreTolerance := by
  simp only [evaluate, bind, Option.bind_eq_some_iff, pure, Option.some.injEq] at h
  obtain ⟨exact, hexact, rounded, hrounded, _, hguard, rfl⟩ := h
  refine ⟨rfl, hexact, hrounded, ?_⟩
  by_contra hb
  simp [guard, hb] at hguard

private theorem abs_bounds (x : Rat) : x ≤ x.abs ∧ -x ≤ x.abs := by
  unfold Rat.abs
  split <;> rename_i h
  · exact ⟨le_rfl, (neg_nonpos.mpr h).trans h⟩
  · have hn := le_of_not_ge h
    exact ⟨hn.trans (neg_nonneg.mpr hn), le_rfl⟩

/-- Success on the original adipose grid proves an exact optimum for the
    decoded numerical pairs, a score error of at most 1e-8, and a rounded
    score gap of at most 2e-8 versus every candidate. -/
theorem fit_sound {src : Array Visits} {excluded : String} {lags : List Float}
    {p : Parameters} (h : fit src excluded lags = some p) :
    (∀ row ∈ src, row.study ≠ excluded) ∧ p ∈ candidates lags ∧
    ∃ best, evaluate src p = some best ∧
      exactSSE (samples src p) = some best.exact ∧
      Sensitivity.binary64 (floatSSE (samples src p)) = some best.rounded ∧
      (best.rounded - best.exact).abs ≤ 1 / 100000000 ∧
      ∀ q ∈ candidates lags, ∃ score, evaluate src q = some score ∧
        best.exact ≤ score.exact ∧ best.rounded ≤ score.rounded + 2 / 100000000 := by
  obtain ⟨best, hbest, rfl⟩ := Option.map_eq_some_iff.mp h
  simp only [fitScore, bind, Option.bind_eq_some_iff] at hbest
  obtain ⟨_, hguard, scores, hscores, hselect⟩ := hbest
  have hex : (!src.isEmpty && src.all (·.study != excluded) && !lags.isEmpty) = true := by
    by_cases h : (!src.isEmpty && src.all (·.study != excluded) && !lags.isEmpty) = true
    · exact h
    · simp [guard, h] at hguard
  simp only [Bool.and_eq_true, Array.all_eq_true, bne_iff_ne] at hex
  obtain ⟨hbestmem, hopt⟩ := select_sound hselect
  obtain ⟨forward, backward⟩ := mapM_correspondence _ _ _ hscores
  obtain ⟨p, hp, heval⟩ := backward best hbestmem
  obtain ⟨hpar, hexact, hrounded, hclose⟩ := evaluate_sound heval
  rw [hpar]
  refine ⟨?_, hp, best, heval, hexact, hrounded, hclose, ?_⟩
  · intro row hrow
    obtain ⟨i, hi, rfl⟩ := Array.getElem_of_mem hrow
    exact hex.1.2 i hi
  · intro q hq
    obtain ⟨score, hscore, heval⟩ := forward q hq
    have hbest_le := hopt score hscore
    have hb : best.rounded - best.exact ≤ scoreTolerance :=
      (abs_bounds _).1.trans hclose
    have hs : -(score.rounded - score.exact) ≤ scoreTolerance :=
      (abs_bounds _).2.trans (evaluate_sound heval).2.2.2
    refine ⟨score, heval, hbest_le, ?_⟩
    unfold scoreTolerance at hb hs
    linarith only [hb, hs, hbest_le]

end NutriForm.Validation.AdiposeLong
