module
public import NutriForm.ClaimEvaluation
import Mathlib.Algebra.Order.Field.Rat
import Mathlib.Tactic.Linarith

public section
namespace NutriForm.ClaimEvaluation

/-- A scoped directional pass needs the original design gates and the
    lower edge of the oriented, widened interval beyond the requested margin. -/
theorem support_iff (a : Entry) (q : Request) :
    (evaluate a q).status = .supports ↔
      a.valid = true ∧ 0 ≤ q.extra ∧ 0 ≤ q.margin ∧ a.record.scope = q.scope ∧
      (q.policy ≠ .report → a.record.source.design ≠ .cohort) ∧
      (q.policy = .clinical → a.outcome = .event) ∧
      ∃ ci, a.record.ci95 = some ci ∧ q.margin < (q.widen ci).lower := by
  unfold evaluate
  split
  · rename_i h
    simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq] at h
    simp only [reduceCtorEq, false_iff]
    rintro ⟨hv,he,hm,_⟩
    rcases h with (h|h)|h
    · simp [hv] at h
    · exact (not_lt.mpr he) h
    · exact (not_lt.mpr hm) h
  rename_i h
  simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq, not_or, not_lt] at h
  obtain ⟨⟨hv,he⟩,hm⟩ := h
  have v : a.valid = true := by simpa using hv
  by_cases hs : a.record.scope = q.scope
  · by_cases hd : q.policy ≠ .report ∧ a.record.source.design = .cohort
    · simp [hs,hd.1,hd.2]
    by_cases hc : q.policy = .clinical ∧ a.outcome ≠ .event
    · simp [hs,hc.1,hc.2]
      split <;> simp
    have d : q.policy ≠ .report → a.record.source.design ≠ .cohort := fun u w => hd ⟨u,w⟩
    have c : q.policy = .clinical → a.outcome = .event := fun u => by
      by_contra w
      exact hc ⟨u,w⟩
    cases hi : a.record.ci95 <;> simp [v,he,hm,hs,hd,hc,decideBand]
    split_ifs <;> simp_all
  · simp [hs]

theorem clinical_support_requires_event (a : Entry) (q : Request) (h : q.policy = .clinical)
    (ok : (evaluate a q).status = .supports) :
    a.outcome = .event ∧ a.record.source.design ≠ .cohort := by
  obtain ⟨_,_,_,_,d,c,_⟩ := (support_iff a q).mp ok
  exact ⟨c h,d (by simp [h])⟩

/-- Increasing the assumed discrepancy cannot make a direction newly pass. -/
theorem widening_preserves_failure (a : Entry) (q : Request) (b : Rat)
    (h : 0 ≤ q.extra) (hb : q.extra ≤ b)
    (fail : (evaluate a q).status ≠ .supports) :
    (evaluate a {q with extra := b}).status ≠ .supports := by
  intro ok
  obtain ⟨v,_,m,s,d,c,i,hi,pass⟩ := (support_iff _ _).mp ok
  apply fail
  apply (support_iff a q).mpr
  refine ⟨v,h,m,s,d,c,i,hi,?_⟩
  simp only [Request.widen,Request.orient] at pass ⊢
  linarith

end NutriForm.ClaimEvaluation
