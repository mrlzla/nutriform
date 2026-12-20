module
public import NutriForm.Validation.Regression
public import Mathlib.Basic.Real.Basic
public import Mathlib.Algebra.BigOperators.Fin
import Mathlib.Algebra.Order.BigOperators.Ring.Finset
import Mathlib.Data.Rat.BigOperators
import Mathlib.Tactic.Ring

open scoped BigOperators

public section
namespace NutriForm.Validation.Regression

private theorem cast_dot {n : Nat} (a b : Vec n) :
    (dot a b : ℝ) = ∑ i, (a i : ℝ) * (b i : ℝ) := by
  rw [dot, ← List.ofFn_eq_map, List.sum_ofFn, Rat.cast_sum]
  simp only [Rat.cast_mul]

private def predict {m n : Nat} (x : Mat m n) (c : Fin n → ℝ) (k : Fin m) : ℝ :=
  ∑ i, (x k i : ℝ) * c i

/-- Sum of squared residuals for real coefficients and rational observations. -/
@[expose] def loss {m n : Nat} (x : Mat m n) (y : Vec m) (c : Fin n → ℝ) : ℝ :=
  ∑ k, ((∑ i, (x k i : ℝ) * c i) - (y k : ℝ)) ^ 2

private theorem predict_sub {m n : Nat} (x : Mat m n) (c d : Fin n → ℝ) (k : Fin m) :
    predict x (fun i => c i - d i) k = predict x c k - predict x d k := by
  simp only [predict, mul_sub, Finset.sum_sub_distrib]

private theorem gram_apply {m n : Nat} (x : Mat m n) (d : Fin n → ℝ) (i : Fin n) :
    ∑ j, (gram x i j : ℝ) * d j = ∑ k, (x k i : ℝ) * predict x d k := by
  simp only [gram, cast_dot, predict, Finset.sum_mul, Finset.mul_sum, mul_assoc]
  exact Finset.sum_comm

private theorem normal_orthogonal {m n : Nat} {x : Mat m n} {y : Vec m} {b : Vec n}
    (hn : normal x y b) (i : Fin n) :
    ∑ k, (x k i : ℝ) * (predict x (fun j => (b j : ℝ)) k - (y k : ℝ)) = 0 := by
  have h := congrArg (fun q : Rat => (q : ℝ)) (hn i)
  rw [cast_dot, gram_apply, rhs, cast_dot] at h
  simp only [mul_sub, Finset.sum_sub_distrib, h, sub_self]

private theorem orthogonal_prediction {m n : Nat} {x : Mat m n} {r : Fin m → ℝ}
    (h : ∀ i : Fin n, ∑ k, (x k i : ℝ) * r k = 0) (d : Fin n → ℝ) :
    ∑ k, r k * predict x d k = 0 := by
  calc
    ∑ k, r k * predict x d k = ∑ k, ∑ i, ((x k i : ℝ) * r k) * d i := by
      simp only [predict, Finset.mul_sum, mul_left_comm, mul_comm]
    _ = ∑ i, (∑ k, (x k i : ℝ) * r k) * d i := by
      simp only [Finset.sum_mul]
      exact Finset.sum_comm
    _ = 0 := by simp [h]

private theorem predict_injective {m n : Nat} {x : Mat m n} {w : Mat n n}
    (hi : inverse (gram x) w) (d : Fin n → ℝ) (hd : ∀ k, predict x d k = 0) :
    ∀ i, d i = 0 := by
  have hw (i j : Fin n) :
      ∑ k, (w i k : ℝ) * (gram x k j : ℝ) = if i = j then 1 else 0 := by
    have h := congrArg (fun q : Rat => (q : ℝ)) (hi i j)
    by_cases hij : i = j <;> simpa only [cast_dot, hij, ite_true, ite_false, Rat.cast_one,
      Rat.cast_zero] using h
  intro i
  calc
    d i = ∑ j, (if i = j then 1 else 0 : ℝ) * d j := by
      simpa only [eq_comm, ite_mul, one_mul, zero_mul] using
        (Finset.sum_ite_eq' Finset.univ i d).trans (ite_eq_left (Finset.mem_univ _))
    _ = ∑ j, (∑ k, (w i k : ℝ) * (gram x k j : ℝ)) * d j := by simp only [hw]
    _ = ∑ k, (w i k : ℝ) * (∑ j, (gram x k j : ℝ) * d j) := by
      simp only [Finset.sum_mul, Finset.mul_sum, mul_assoc]
      exact Finset.sum_comm
    _ = 0 := by simp [gram_apply, hd]

/-- A rational solution to the normal equations is the unique real least-squares
    minimizer when its Gram matrix has the certified left inverse. -/
theorem optimal {m n : Nat} {x : Mat m n} {y : Vec m} {b : Vec n} {w : Mat n n}
    (hn : normal x y b) (hi : inverse (gram x) w) (c : Fin n → ℝ) :
    loss x y (fun i => (b i : ℝ)) ≤ loss x y c ∧
      (loss x y (fun i => (b i : ℝ)) = loss x y c → c = fun i => (b i : ℝ)) := by
  let d : Fin n → ℝ := fun i => c i - (b i : ℝ)
  let r : Fin m → ℝ := fun k => predict x (fun i => (b i : ℝ)) k - (y k : ℝ)
  have hc : ∑ k, r k * predict x d k = 0 :=
    orthogonal_prediction (normal_orthogonal hn) d
  have hl : loss x y c = loss x y (fun i => (b i : ℝ)) + ∑ k, (predict x d k) ^ 2 := by
    calc
      loss x y c = ∑ k, (r k ^ 2 + 2 * (r k * predict x d k) + (predict x d k) ^ 2) := by
        change ∑ k, (predict x c k - (y k : ℝ)) ^ 2 = _
        refine Finset.sum_congr rfl fun k _ => ?_
        simp only [r, d, predict_sub]
        ring
      _ = loss x y (fun i => (b i : ℝ)) + ∑ k, (predict x d k) ^ 2 := by
        change _ = (∑ k, r k ^ 2) + ∑ k, (predict x d k) ^ 2
        simp only [Finset.sum_add_distrib, ← Finset.mul_sum, hc, mul_zero, add_zero]
  constructor
  · rw [hl]
    exact le_add_of_nonneg_right (Finset.sum_nonneg fun k _ => sq_nonneg (predict x d k))
  · intro he
    have hsq : ∑ k, (predict x d k) ^ 2 = 0 := by
      exact add_left_cancel (hl.symm.trans (he.symm.trans (add_zero _).symm))
    have hz (k : Fin m) : predict x d k = 0 := by
      have hh := (Finset.sum_eq_zero_iff_of_nonneg fun j _ => sq_nonneg (predict x d j)).mp
        hsq k (Finset.mem_univ _)
      exact mul_self_eq_zero.mp (by simpa only [pow_two] using hh)
    funext i
    exact sub_eq_zero.mp (predict_injective hi d hz i)

end NutriForm.Validation.Regression
