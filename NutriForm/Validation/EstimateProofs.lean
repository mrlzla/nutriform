module
public import NutriForm.Validation.EstimateCheck
public import Mathlib.Analysis.Real.Sqrt
import Mathlib.Tactic.Linarith

public section
namespace NutriForm.Validation.EstimateCheck

theorem passed {p : Prop} [Decidable p] {x : Unit}
    (h : (guard p : Option Unit) = some x) : p := by
  by_cases ok : p
  · exact ok
  · simp [guard,ok] at h

theorem value_sound {r y} (h : value r y = some ()) :
    ∃ q, Sensitivity.binary64 y = some q ∧ |q-r| ≤ (1/10000000000 : Rat) := by
  simp only [value,bind,Option.bind_eq_some_iff] at h
  obtain ⟨q,hq,hg⟩ := h
  have limits := passed hg
  unfold tolerance at limits
  refine ⟨q,hq,abs_le.mpr ?_⟩
  constructor <;> linarith

theorem root_sound {v y} (h : root v y = some ()) :
    ∃ q, Sensitivity.binary64 y = some q ∧ 0 ≤ q ∧ 0 ≤ v ∧
      |(q : ℝ)-Real.sqrt v| ≤ 1/10000000000 := by
  simp only [root,bind,Option.bind_eq_some_iff] at h
  obtain ⟨q,hq,hg⟩ := h
  obtain ⟨pos,lo,hi⟩ := passed hg
  have hv := (mul_self_nonneg _).trans lo
  refine ⟨q,hq,pos,hv,?_⟩
  have promote {a b : Rat} (le : a ≤ b) : (a : ℝ) ≤ b := by exact_mod_cast le
  have bounds := And.intro (promote lo) (promote hi)
  unfold tolerance at bounds
  push_cast at bounds
  have qpos : (0 : ℝ) ≤ q := by exact_mod_cast pos
  have vpos : (0 : ℝ) ≤ v := by exact_mod_cast hv
  have upper : Real.sqrt v ≤ (q : ℝ) + 1/10000000000 := by
    apply le_of_sq_le_sq _ (by linarith)
    rw [Real.sq_sqrt vpos,sq]
    exact bounds.2
  have lower : max 0 ((q : ℝ) - 1/10000000000) ≤ Real.sqrt v := by
    apply le_of_sq_le_sq _ (Real.sqrt_nonneg _)
    rw [Real.sq_sqrt vpos,sq]
    exact bounds.1
  have lower' := (le_max_right _ _).trans lower
  rw [abs_le]
  constructor <;> linarith

theorem jackSE_sound {v estimate result} (h : jackSE v estimate = some result) :
    result = estimate ∧ 2 ≤ v.size ∧
    ∃ sample q, v.toList.mapM Sensitivity.binary64 = some sample ∧
      Sensitivity.binary64 result = some q ∧
      |(q : ℝ) - Real.sqrt (jackVariance sample)| ≤ 1/10000000000 := by
  simp only [jackSE,bind,Option.bind_eq_some_iff,pure,Option.some.injEq] at h
  obtain ⟨_,hn,s,hs,⟨⟩,hr,rfl⟩ := h
  obtain ⟨q,hq,_,_,bound⟩ := root_sound hr
  exact ⟨rfl,passed hn,s,q,hs,hq,bound⟩

end NutriForm.Validation.EstimateCheck
