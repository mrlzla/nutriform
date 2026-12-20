module
public import NutriForm.Validation.PancreasProofs
public import NutriForm.Validation.TissueKinetics
import Mathlib.Algebra.Order.Ring.Rat
import Mathlib.Data.Rat.Cast.Order
import Mathlib.Tactic.NormNum

public section
namespace NutriForm.Validation.TissueKinetics

private theorem passed {p : Prop} [Decidable p] {x : Unit}
    (h : (guard p : Option Unit) = some x) : p := by
  by_cases ok : p
  · exact ok
  · simp [guard,ok] at h

/-- At each speed the nonnegative scale minimizes the study-weighted
    quadratic conditional on the computed signal. Bound both the numerical
    scale and the loss against this optimum, before rendering the report. -/
theorem fitAt_sound {t rows speed steps f} (h : fitAt t rows speed steps = some f) :
    f.speed = speed ∧
    ∃ xs m b e, rows.mapM (fun r => signal t speed r.x steps) = some xs ∧
      moments ((rows.zip xs).zip (weights rows)) = some m ∧
      Sensitivity.binary64 f.scale = some b ∧ Sensitivity.binary64 f.mse = some e ∧
      0 < m.xx ∧ 0 ≤ b ∧ 0 ≤ m.optimum ∧
      f.minimum = m.loss m.optimum ∧
      |b - m.optimum| ≤ (1/100000000 : Rat) ∧ |e - f.minimum| ≤ (1/100000000 : Rat) ∧
      ∀ a : ℝ, 0 ≤ a → (f.minimum : ℝ) ≤
        (m.xx : ℝ)*a^2 - 2*m.xy*a + m.yy := by
  simp only [fitAt, checkFit, bind, Option.bind_eq_some_iff, pure, Option.some.injEq] at h
  obtain ⟨_,_,xs,hxs,_,_,_,_,m,hm,b,hb,e,he,_,hc,rfl⟩ := h
  obtain ⟨pos,_,nonneg,_,lb,ub,le,ue⟩ := passed hc
  refine ⟨rfl,xs,m,b,e,hxs,hm,hb,he,pos,nonneg,le_max_left _ _,rfl,
    abs_le.mpr ⟨lb,ub⟩,abs_le.mpr ⟨le,ue⟩,?_⟩
  intro a ha
  have realPos : 0 < (m.xx : ℝ) := by exact_mod_cast pos
  have cert := PancreasTransfer.nonnegative _ (m.xy : ℝ) realPos a ha
  simp only [PancreasTransfer.objective] at cert
  change ((m.loss m.optimum : Rat) : ℝ) ≤ _
  unfold Moments.loss Moments.optimum
  simp only [pow_two] at cert ⊢
  push_cast
  exact add_le_add_left cert _

/-- The selected speed minimizes the exact profile objective over the
    supplied fits, even when two floating-point scores are indistinguishable. -/
theorem bestFit_sound {fits f} (h : bestFit fits = some f) :
    f ∈ fits ∧ ∀ g ∈ fits, f.minimum ≤ g.minimum := by
  unfold bestFit at h
  refine ⟨List.minOn?_mem h,?_⟩
  intro g hg
  have le := List.apply_get_minOn?_le_of_mem (f := Fit.minimum) hg
  rw [List.get_minOn? (List.ne_nil_of_mem hg), List.minOn_eq_of_minOn?_eq_some h] at le
  exact le

end NutriForm.Validation.TissueKinetics
