module
public import NutriForm.Validation.MediationScreen
public import Mathlib.Algebra.Order.Field.Rat

/-! The exact multiplicity adjustment is the step-up rule. The p-values are
    the decoded binary64 inputs. Their numerical accuracy is checked separately. -/
public section
namespace NutriForm.Validation.MediationScreen

theorem foldl_min_le_iff {f : Rat → Rat} {α : Rat} :
    ∀ (xs : List Rat) (acc : Rat),
      xs.foldl (fun a q => min a (f q)) acc ≤ α ↔ acc ≤ α ∨ ∃ q ∈ xs, f q ≤ α
  | [], acc => by simp
  | q :: xs, acc => by
    rw [List.foldl_cons, foldl_min_le_iff xs, min_le_iff]
    constructor
    · rintro ((h | h) | ⟨r, hr, h⟩)
      · exact Or.inl h
      · exact Or.inr ⟨q, List.mem_cons_self, h⟩
      · exact Or.inr ⟨r, List.mem_cons_of_mem _ hr, h⟩
    · rintro (h | ⟨r, hr, h⟩)
      · exact Or.inl (Or.inl h)
      · rcases List.mem_cons.mp hr with rfl | hr
        · exact Or.inl (Or.inr h)
        · exact Or.inr ⟨r, hr, h⟩

theorem rank_pos {ps : List Rat} {q : Rat} (h : q ∈ ps) : 0 < rank ps q :=
  List.countP_pos_iff.mpr ⟨q, h, by simp⟩

theorem adjusted_le_one (ps : List Rat) (c p : Rat) : adjusted ps c p ≤ 1 :=
  (foldl_min_le_iff _ 1).mpr (Or.inl le_rfl)

/-- For a level below one, a path is rejected exactly when some family member
    at or above its p-value satisfies `m c q ≤ α rank(q)`. This is the
    Benjamini–Hochberg (`c = 1`) or Benjamini–Yekutieli step-up rule. -/
theorem adjusted_le_iff {ps : List Rat} {c p α : Rat} (hα : α < 1) :
    adjusted ps c p ≤ α ↔ ∃ q ∈ ps, p ≤ q ∧ ps.length * c * q ≤ α * rank ps q := by
  unfold adjusted
  rw [foldl_min_le_iff]
  simp only [List.mem_filter, decide_eq_true_eq]
  constructor
  · rintro (h | ⟨q, ⟨hq, hp⟩, hb⟩)
    · exact absurd h (not_le.mpr hα)
    · have hr : (0 : Rat) < rank ps q := by exact_mod_cast rank_pos hq
      unfold bound at hb
      exact ⟨q, hq, hp, (div_le_iff₀ hr).mp hb⟩
  · rintro ⟨q, hq, hp, hb⟩
    have hr : (0 : Rat) < rank ps q := by exact_mod_cast rank_pos hq
    exact Or.inr ⟨q, ⟨hq, hp⟩, by unfold bound; exact (div_le_iff₀ hr).mpr hb⟩

/-- Every published adjusted value is the binary64 rounding of the exact
    adjustment of the decoded family. -/
theorem adjust_spec {ps : Array Float} {c : Rat} {out : Array Float}
    (h : adjust ps c = some out) :
    ∃ qs, ps.toList.mapM Sensitivity.binary64 = some qs ∧ (∀ q ∈ qs, 0 ≤ q ∧ q ≤ 1) ∧
      out = (qs.map fun q => CLI.ratToFloat (adjusted qs c q)).toArray := by
  simp only [adjust, bind, Option.bind_eq_some_iff, pure, Option.some.injEq] at h
  obtain ⟨qs, hqs, _, hg, rfl⟩ := h
  refine ⟨qs, hqs, ?_, rfl⟩
  have ok : (qs.all fun q => decide (0 ≤ q) && decide (q ≤ 1)) = true := by
    by_contra bad
    simp [bad, guard] at hg
  intro q hq
  simpa using List.all_eq_true.mp ok q hq

end NutriForm.Validation.MediationScreen
