module
public import NutriForm.Validation.StudySelection
public import NutriForm.Validation.EstimateProofs

public section
namespace NutriForm.Validation.StudySelection

theorem checkedMean_sound {count xs q} (h : checkedMean count xs = some q) :
    0 < count ∧ xs.size = count ∧
    ∃ values reported, xs.toList.mapM Sensitivity.binary64 = some values ∧
      (∀ v ∈ values, 0 ≤ v) ∧ q = values.sum / (count : Rat) ∧
      Sensitivity.binary64 (NutriForm.Statistics.mean xs) = some reported ∧
      |reported-q| ≤ (1/10000000000 : Rat) := by
  simp only [checkedMean,bind,Option.bind_eq_some_iff,pure,Option.some.injEq] at h
  obtain ⟨_,hs,v,hv,_,hn,⟨⟩,he,rfl⟩ := h
  have shape := EstimateCheck.passed hs
  simp only [Bool.and_eq_true,beq_iff_eq,decide_eq_true_eq] at shape
  obtain ⟨reported,hr,bound⟩ := EstimateCheck.value_sound he
  refine ⟨shape.1,shape.2,v,reported,hv,?_,rfl,hr,bound⟩
  intro x hx
  exact of_decide_eq_true (List.all_eq_true.mp (EstimateCheck.passed hn) x hx)

theorem choose_sound {α : Type} {count : Nat} {losses : α → Array Float}
    {xs : List α} {winner : α} (h : choose count losses xs = some winner) :
    winner ∈ xs ∧ ∃ minimum, checkedMean count (losses winner) = some minimum ∧
      ∀ x ∈ xs, ∃ q, checkedMean count (losses x) = some q ∧ minimum ≤ q := by
  simp only [choose,bind,Option.bind_eq_some_iff,pure,Option.some.injEq] at h
  obtain ⟨_,hg,best,hb,rfl⟩ := h
  obtain ⟨x,hx,he⟩ := List.mem_map.mp (List.minOn?_mem hb)
  subst best
  have all := List.all_eq_true.mp (EstimateCheck.passed hg)
  obtain ⟨v,hv⟩ := Option.isSome_iff_exists.mp (all _ (List.minOn?_mem hb))
  refine ⟨hx,v,hv,?_⟩
  intro y hy
  let table := xs.map fun a => (a,checkedMean count (losses a))
  have mem : (y,checkedMean count (losses y)) ∈ table := List.mem_map.mpr ⟨y,hy,rfl⟩
  obtain ⟨q,hq⟩ := Option.isSome_iff_exists.mp (all _ mem)
  have lower := List.apply_get_minOn?_le_of_mem (f := fun row => row.2.getD 0) mem
  rw [List.get_minOn? (List.ne_nil_of_mem mem), List.minOn_eq_of_minOn?_eq_some hb] at lower
  change checkedMean count (losses x) = some v at hv
  change checkedMean count (losses y) = some q at hq
  exact ⟨q,hq,by simpa only [hv,hq,Option.getD_some] using lower⟩

end NutriForm.Validation.StudySelection
