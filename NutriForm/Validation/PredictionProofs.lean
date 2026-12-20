module
public import NutriForm.Validation.Prediction
import Init.Data.Array.Sort
import Mathlib.Data.List.Nodup

public section
namespace NutriForm.Validation.Prediction

private theorem passed {p : Prop} [Decidable p] {x : Unit}
    (h : (guard p : Option Unit) = some x) : p := by
  by_cases ok : p
  · exact ok
  · simp [guard,ok] at h

theorem cutoff90_rank {scores : Array Float} {q : Float} (h : cutoff90 scores = some q) :
    (scores.mergeSort (· ≤ ·))[rank90 scores.size - 1]? = some q := by
  simp only [cutoff90, bind, Option.bind_eq_some_iff] at h
  exact h.choose_spec.2

theorem rank90_ceiling (n : Nat) :
    10 * (rank90 n - 1) < 9 * (n + 1) ∧ 9 * (n + 1) ≤ 10 * rank90 n := by
  unfold rank90
  omega

theorem cutoff90_sound {scores : Array Float} {q : Float} (h : cutoff90 scores = some q) :
    9 ≤ scores.size ∧ q ∈ scores ∧ q.isFinite = true ∧ 0 ≤ q := by
  obtain ⟨i,hi⟩ := Array.getElem?_eq_some_iff.mp (cutoff90_rank h)
  have mem : q ∈ scores := Array.mem_mergeSort.mp (hi ▸ Array.getElem_mem i)
  simp only [Array.size_mergeSort,rank90] at i
  simp only [cutoff90,bind,Option.bind_eq_some_iff] at h
  obtain ⟨_,hg,_⟩ := h
  refine ⟨by omega,mem,?_⟩
  obtain ⟨j,hj,rfl⟩ := Array.mem_iff_getElem.mp mem
  simpa only [Bool.and_eq_true, decide_eq_true_eq] using Array.all_eq_true.mp (passed hg) j hj

theorem partition_sound {n seed train cal}
    (h : partition n seed = some (train,cal)) :
    completeSplit n train cal ∧ ∀ i ∈ train, i ∉ cal := by
  simp only [partition,bind,Option.bind_eq_some_iff,pure,Option.some.injEq,Prod.mk.injEq] at h
  obtain ⟨⟨a,b⟩,_,_,ok,rfl,rfl⟩ := h
  have v := passed ok
  refine ⟨v,?_⟩
  intro i hi hj
  have hd := (List.nodup_append.mp v.2.2.1).2.2
  exact hd i (by simpa using hi) i (by simpa using hj) rfl

theorem evaluate90_sound {bands ys result} (h : evaluate90 bands ys = some result) :
    numericalScore bands ys = some result ∧
    ∃ rows c w l, exactRows bands ys = some rows ∧
      Sensitivity.binary64 result.coverage = some c ∧
      Sensitivity.binary64 result.width = some w ∧
      Sensitivity.binary64 result.intervalScore = some l ∧
      agrees rows result c w l := by
  simp only [evaluate90, bind, Option.bind_eq_some_iff, pure, Option.some.injEq] at h
  obtain ⟨s,hs,r,hr,c,hc,w,hw,l,hl,_,ok,rfl⟩ := h
  exact ⟨hs,r,c,w,l,hr,hc,hw,hl,passed ok⟩

end NutriForm.Validation.Prediction
