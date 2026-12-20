module
public import NutriForm.Validation.PersonalIntake
public import NutriForm.Validation.RegressionProofs
import Mathlib.Data.Rat.BigOperators

open scoped BigOperators

public section
namespace NutriForm.Validation.PersonalIntake
open Regression (Certificate Mat Vec)

theorem representsGram_symmetric {n : Nat} {values : VascularRisk.Vec} {g : Mat n n}
    (h : representsGram values g) (i j : Fin n) : g i j = g j i := by
  apply Option.some.inj
  rw [← h.2 i j, ← h.2 j i]
  simp only [lowerIndex, Nat.max_comm, Nat.min_comm]

private theorem dot_sum {n : Nat} (a b : Vec n) :
    Regression.dot a b = ∑ i, a i * b i := by
  rw [Regression.dot, ← List.ofFn_eq_map, List.sum_ofFn]

private theorem solve_unique {n : Nat} {g w : Mat n n} {r b : Vec n}
    (hi : Regression.inverse g w) (hb : Regression.system g r b) :
    b = fun i => Regression.dot (w i) r := by
  have inv (i j : Fin n) : ∑ k, w i k * g k j = if i = j then 1 else 0 := by
    simpa only [dot_sum] using hi i j
  have sys (i : Fin n) : ∑ j, g i j * b j = r i := by
    simpa only [dot_sum] using hb i
  funext i
  calc
    b i = ∑ j, (if i = j then 1 else 0 : Rat) * b j := by
      simpa only [eq_comm, ite_mul, one_mul, zero_mul] using
        (Finset.sum_ite_eq' Finset.univ i b).trans (ite_eq_left (Finset.mem_univ _))
    _ = ∑ j, (∑ k, w i k * g k j) * b j := by simp only [inv]
    _ = ∑ k, w i k * (∑ j, g k j * b j) := by
      simp only [Finset.sum_mul, Finset.mul_sum, mul_assoc]
      exact Finset.sum_comm
    _ = Regression.dot (w i) r := by simp only [sys, dot_sum]

/-- Every checked coefficient has a real absolute error bound relative to the
exact solution for the decoded, accumulated Float system. -/
def adjustmentAccurate (updated : Adjustment) (c : Certificate updated.coef.size) : Prop :=
  ∃ (g : Mat updated.coef.size updated.coef.size) (r b : Vec updated.coef.size),
    representsGram updated.gram g ∧ Regression.represents updated.rhs r ∧
    Regression.represents updated.coef b ∧ (∃ w, Regression.inverse g w) ∧
    Regression.system g r c.optimum ∧
    (∀ a, Regression.system g r a → a = c.optimum) ∧
    ∀ i, |(b i : ℝ) - (c.optimum i : ℝ)| ≤ (c.units i : ℝ)/1000000000000000000 ∧
      (c.units i : ℝ)/1000000000000000000 ≤ 1/100000000

theorem certifyAdjustment_sound {updated : Adjustment} {c : Certificate updated.coef.size}
    (h : certifyAdjustment updated = some c) : adjustmentAccurate updated c := by
  simp only [certifyAdjustment, bind, Option.bind_eq_some_iff] at h
  obtain ⟨_,hg,_,hr,_,hb,ok⟩ := h
  obtain ⟨⟨w,hi⟩,hs,he⟩ := Regression.certifySystem_sound ok
  exact ⟨_,_,_,Regression.passed hg,Regression.passed hr,Regression.passed hb,⟨w,hi⟩,hs,
    fun _ ha => (solve_unique hi ha).trans (solve_unique hi hs).symm,he⟩

theorem certifiedLearn_sound {state : Adjustment} {x : VascularRisk.Vec} {residual : Float}
    {result : CertifiedAdjustment} (h : certifiedLearn state x residual = some result) :
    learn state x residual = some result.adjustment ∧
    adjustmentAccurate result.adjustment result.certificate := by
  simp only [certifiedLearn, bind, Option.bind_eq_some_iff, pure, Option.some.injEq] at h
  obtain ⟨_,step,_,checked,rfl⟩ := h
  exact ⟨step,certifyAdjustment_sound checked⟩

/-- The two certificates recorded by an audited replay apply to the actual
updated food and rating adjustment states. -/
theorem reveal_audited {m updated : Memory} {context : Context} {forecast : Forecast}
    {y : Float} {c : UpdateCertificates updated}
    (step : reveal m context forecast y = some updated)
    (checked : certifyUpdates updated = some c) :
    (learn m.food (foodAdjust context) (y - forecast.frozenFood) = some updated.food ∧
      adjustmentAccurate updated.food c.food) ∧
    (learn m.rating (ratingAdjust context) (y - forecast.frozenRating) = some updated.rating ∧
      adjustmentAccurate updated.rating c.rating) := by
  simp only [reveal, bind, Option.bind_eq_some_iff, pure, Option.some.injEq] at step
  obtain ⟨_,food,_,rating,rfl⟩ := step
  simp only [certifyUpdates, bind, Option.bind_eq_some_iff, pure, Option.some.injEq] at checked
  obtain ⟨_,fc,_,rc,rfl⟩ := checked
  exact ⟨⟨food,certifyAdjustment_sound fc⟩,⟨rating,certifyAdjustment_sound rc⟩⟩

end NutriForm.Validation.PersonalIntake
