module
public import NutriForm.Validation.LongRisk
public import NutriForm.Validation.LogisticProofs
import Mathlib.Tactic.Linarith

open scoped BigOperators

public section
namespace NutriForm.Validation.LongRisk
open Regression (Problem passed)
open VascularRisk (Vec)
open Logistic (sig sum_cast lift_le lift_lt)

noncomputable def predictedEventMean {m n : Nat} (p : Problem m n) (w : Regression.Vec m) : ℝ :=
  (∑ i, (w i : ℝ) * sig (Regression.dot (p.design i) p.candidate : ℝ)) / (Logistic.sum w : ℝ)

noncomputable def observedEventMean {m n : Nat} (p : Problem m n) (w : Regression.Vec m) : ℝ :=
  (∑ i, (w i : ℝ) * (p.response i : ℝ)) / (Logistic.sum w : ℝ)

private theorem aggregate_enclosure {m n : Nat} {p : Problem m n} {w : Regression.Vec m}
    {s : Fin m → Bracket} (hw : ∀ i, 0 < w i) (ht : 0 < Logistic.sum w)
    (hs : ∀ i, Logistic.bracket (Regression.dot (p.design i) p.candidate) = some (s i)) :
    |predictedEventMean p w - observedEventMean p w| ≤
      ((max (-weightedResidual p w (fun i => (s i).1))
        (weightedResidual p w (fun i => (s i).2)) / Logistic.sum w : Rat) : ℝ) := by
  let residual := ∑ i, (w i : ℝ) * (sig (Regression.dot (p.design i) p.candidate : ℝ) -
    (p.response i : ℝ))
  have hd : predictedEventMean p w - observedEventMean p w = residual / (Logistic.sum w : ℝ) := by
    unfold predictedEventMean observedEventMean residual
    rw [← sub_div]
    simp only [mul_sub, Finset.sum_sub_distrib]
  have weights (i : Fin m) : 0 ≤ (w i : ℝ) := by
    exact_mod_cast (hw i).le
  have total : 0 < (Logistic.sum w : ℝ) := by exact_mod_cast ht
  have low : (weightedResidual p w (fun i => (s i).1) : ℝ) ≤ residual := by
    simp only [weightedResidual, sum_cast, Rat.cast_mul, Rat.cast_sub, residual]
    refine Finset.sum_le_sum fun i _ => mul_le_mul_of_nonneg_left (sub_le_sub_right ?_ _) (weights i)
    exact (Logistic.bracket_sound (hs i)).1
  have high : residual ≤ (weightedResidual p w (fun i => (s i).2) : ℝ) := by
    simp only [weightedResidual, sum_cast, Rat.cast_mul, Rat.cast_sub, residual]
    refine Finset.sum_le_sum fun i _ => mul_le_mul_of_nonneg_left (sub_le_sub_right ?_ _) (weights i)
    exact (Logistic.bracket_sound (hs i)).2
  rw [hd, abs_div, abs_of_pos total, Rat.cast_div, Rat.cast_max, Rat.cast_neg]
  refine (div_le_div_iff_of_pos_right total).mpr (abs_le.mpr ⟨?_, ?_⟩)
  · apply le_trans _ low
    simpa only [neg_neg] using neg_le_neg (le_max_left
      (-(weightedResidual p w (fun i => (s i).1) : ℝ))
      (weightedResidual p w (fun i => (s i).2) : ℝ))
  · exact high.trans (le_max_right _ _)

/-- The weighted predicted and observed event means use the decoded inputs
and the actual updated coefficients, with one validated sigmoid enclosure per row. -/
def calibrationAccurate (middle : Data) (months : Nat) (candidate : Vec) (error : Rat) : Prop :=
  let xs := adaptationFeatures middle
  ∃ (p : Problem xs.size candidate.size) (w : Regression.Vec xs.size),
    Regression.faithful xs (adaptationLabels middle months) candidate p ∧
    Regression.represents (adaptationWeights middle) w ∧
    (∀ i, 0 < w i) ∧ (0 < Logistic.sum w) ∧
    |predictedEventMean p w - observedEventMean p w| ≤ (error : ℝ) ∧
    (error : ℝ) ≤ 1/100000000

theorem certifyCalibration_sound {middle : Data} {months : Nat} {candidate : Vec} {error : Rat}
    (h : certifyCalibration middle months candidate = some error) :
    calibrationAccurate middle months candidate error := by
  simp only [certifyCalibration, bind, Option.bind_eq_some_iff,
    pure, Option.some.injEq] at h
  obtain ⟨p, read, _,weights, _,positive, _,total, _,complete, _,bound,rfl⟩ := h
  have faithful : Regression.faithful (adaptationFeatures middle) (adaptationLabels middle months) candidate p := by
    simp only [Regression.readProblem, bind, Option.bind_eq_some_iff, pure, Option.some.injEq] at read
    obtain ⟨_,ok,rfl⟩ := read
    exact passed ok
  have checked := passed complete
  unfold completeBrackets at checked
  have rows := of_decide_eq_true checked
  simp only [Regression.view_eq] at rows
  have row i := Option.isSome_iff_exists.mp (rows i)
  have covers (i : Fin (adaptationFeatures middle).size) :
      Logistic.bracket (Regression.dot (p.design i) p.candidate) =
        some ((Logistic.bracket (Regression.dot (p.design i) p.candidate)).getD (0,0)) := by
    obtain ⟨s,hs⟩ := row i
    rw [hs, Option.getD_some]
  have e := aggregate_enclosure (passed positive) (passed total) covers
  refine ⟨p,_,faithful,passed weights,passed positive,passed total,?_,?_⟩
  · simpa only [Regression.view_eq] using e
  · have within := lift_le (passed bound)
    unfold Regression.tolerance at within
    push_cast at within ⊢
    exact within

/-- Audit binds the exact calibration residual and unchanged slopes to the
converged intercept returned by the numerical update. -/
theorem certifiedUpdate_sound {b : Vec} {middle : Data} {months : Nat} {result : CertifiedUpdate}
    (h : certifiedUpdate b middle months = some result) :
    update b middle months = some result.beta ∧ calibrationPanel middle months = true ∧
    slopesUnchanged b result.beta ∧ calibrationAccurate middle months result.beta result.error := by
  simp only [certifiedUpdate, bind, Option.bind_eq_some_iff, pure, Option.some.injEq] at h
  obtain ⟨_,step,_,slopes,_,checked,rfl⟩ := h
  refine ⟨step,?_,passed slopes,certifyCalibration_sound checked⟩
  simp only [update, bind, Option.bind_eq_some_iff] at step
  obtain ⟨_,panel,_⟩ := step
  exact passed panel

end NutriForm.Validation.LongRisk
