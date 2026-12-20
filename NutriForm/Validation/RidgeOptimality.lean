module
public import NutriForm.Validation.Ridge
public import Mathlib.Basic.Real.Basic
public import Mathlib.Algebra.BigOperators.Fin
import Mathlib.Algebra.Order.BigOperators.Ring.Finset
import Mathlib.Data.Rat.BigOperators
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.Ring

open scoped BigOperators

public section
namespace NutriForm.Validation.Regression

private theorem cast_ridge_dot {n : Nat} (a b : Vec n) :
    (dot a b : ℝ) = ∑ i, (a i : ℝ) * (b i : ℝ) := by
  rw [dot, ← List.ofFn_eq_map, List.sum_ofFn, Rat.cast_sum]
  simp only [Rat.cast_mul]

private def ridgePredict {m n : Nat} (x : Mat m n) (c : Fin n → ℝ) (k : Fin m) : ℝ :=
  ∑ i, (x k i : ℝ) * c i

/-- Weighted squared residuals and the ridge penalty, which is zero for the intercept. -/
@[expose] def ridgeLoss {m n : Nat} (x : Mat m n) (y w : Vec m) (ridge : Rat)
    (c : Fin n → ℝ) : ℝ :=
  (∑ k, (w k : ℝ) * ((∑ i, (x k i : ℝ) * c i) - (y k : ℝ)) ^ 2) +
    ∑ i, (penalty ridge i : ℝ) * c i ^ 2

private theorem ridge_gram_apply {m n : Nat} (x : Mat m n) (w : Vec m) (ridge : Rat)
    (d : Fin n → ℝ) (i : Fin n) :
    ∑ j, (ridgeGram x w ridge i j : ℝ) * d j =
      (∑ k, ((w k : ℝ) * (x k i : ℝ)) * ridgePredict x d k) +
        (penalty ridge i : ℝ) * d i := by
  have hdiag (j : Fin n) :
      ((if i = j then penalty ridge i else 0 : Rat) : ℝ) =
        if i = j then (penalty ridge i : ℝ) else 0 := by
    by_cases h : i = j <;> simp [h]
  simp only [ridgeGram, Rat.cast_add, cast_ridge_dot, Rat.cast_mul, hdiag,
    add_mul, Finset.sum_add_distrib]
  congr 1
  · simp only [ridgePredict, Finset.sum_mul, Finset.mul_sum, mul_assoc]
    exact Finset.sum_comm
  · simpa only [eq_comm, ite_mul, zero_mul] using
      (Finset.sum_ite_eq' Finset.univ i (fun j => (penalty ridge i : ℝ) * d j)).trans
        (ite_eq_left (Finset.mem_univ _))

private theorem ridge_normal_orthogonal {m n : Nat} {x : Mat m n} {y w : Vec m}
    {ridge : Rat} {b : Vec n} (hn : ridgeNormal x y w ridge b) (i : Fin n) :
    (∑ k, ((w k : ℝ) * (x k i : ℝ)) *
      (ridgePredict x (fun j => (b j : ℝ)) k - (y k : ℝ))) +
        (penalty ridge i : ℝ) * (b i : ℝ) = 0 := by
  have h := congrArg (fun q : Rat => (q : ℝ)) (hn i)
  rw [cast_ridge_dot, ridge_gram_apply, ridgeRhs, cast_ridge_dot] at h
  simp only [Rat.cast_mul] at h
  simp only [mul_sub, Finset.sum_sub_distrib]
  linarith only [h]

private theorem ridge_gram_kernel {n : Nat} {g inv : Mat n n} (hi : inverse g inv)
    (d : Fin n → ℝ) (hd : ∀ i, ∑ j, (g i j : ℝ) * d j = 0) : ∀ i, d i = 0 := by
  have hinv (i j : Fin n) :
      ∑ k, (inv i k : ℝ) * (g k j : ℝ) = if i = j then 1 else 0 := by
    have h := congrArg (fun q : Rat => (q : ℝ)) (hi i j)
    by_cases hij : i = j <;> simpa only [cast_ridge_dot, hij, ite_true, ite_false,
      Rat.cast_one, Rat.cast_zero] using h
  intro i
  calc
    d i = ∑ j, (if i = j then 1 else 0 : ℝ) * d j := by
      simpa only [eq_comm, ite_mul, one_mul, zero_mul] using
        (Finset.sum_ite_eq' Finset.univ i d).trans (ite_eq_left (Finset.mem_univ _))
    _ = ∑ j, (∑ k, (inv i k : ℝ) * (g k j : ℝ)) * d j := by simp only [hinv]
    _ = ∑ k, (inv i k : ℝ) * (∑ j, (g k j : ℝ) * d j) := by
      simp only [Finset.sum_mul, Finset.mul_sum, mul_assoc]
      exact Finset.sum_comm
    _ = 0 := by simp [hd]

private theorem weighted_square_add {ι : Type} [Fintype ι] (v a d : ι → ℝ) :
    ∑ i, v i * (a i + d i) ^ 2 =
      (∑ i, v i * a i ^ 2) + 2 * (∑ i, v i * (a i * d i)) + ∑ i, v i * d i ^ 2 := by
  calc
    ∑ i, v i * (a i + d i) ^ 2 =
        ∑ i, (v i * a i ^ 2 + 2 * (v i * (a i * d i)) + v i * d i ^ 2) := by
      exact Finset.sum_congr rfl fun i _ => by ring
    _ = _ := by simp only [Finset.sum_add_distrib, Finset.mul_sum]

/-- A rational solution with an invertible ridge Gram matrix uniquely minimizes
    weighted ridge loss over real coefficient vectors. -/
theorem ridgeOptimal {m n : Nat} {x : Mat m n} {y w : Vec m} {ridge : Rat}
    {b : Vec n} {inv : Mat n n} (hn : ridgeNormal x y w ridge b)
    (hi : inverse (ridgeGram x w ridge) inv) (hw : ∀ i, 0 < w i) (hp : 0 < ridge)
    (c : Fin n → ℝ) :
    ridgeLoss x y w ridge (fun i => (b i : ℝ)) ≤ ridgeLoss x y w ridge c ∧
      (ridgeLoss x y w ridge (fun i => (b i : ℝ)) = ridgeLoss x y w ridge c →
        c = fun i => (b i : ℝ)) := by
  let d : Fin n → ℝ := fun i => c i - (b i : ℝ)
  let r : Fin m → ℝ := fun k => ridgePredict x (fun i => (b i : ℝ)) k - (y k : ℝ)
  have hc (i : Fin n) : c i = (b i : ℝ) + d i := by
    dsimp only [d]
    ring
  have hr (k : Fin m) : ridgePredict x c k - (y k : ℝ) = r k + ridgePredict x d k := by
    simp only [r, d, ridgePredict, mul_sub, Finset.sum_sub_distrib]
    ring
  -- The residual and penalty cross terms cancel by the normal equations.
  have hcross :
      (∑ k, (w k : ℝ) * (r k * ridgePredict x d k)) +
        (∑ i, (penalty ridge i : ℝ) * ((b i : ℝ) * d i)) = 0 := by
    have hswap : ∑ k, (w k : ℝ) * (r k * ridgePredict x d k) =
        ∑ i, (∑ k, ((w k : ℝ) * (x k i : ℝ)) * r k) * d i := by
      simp only [ridgePredict, Finset.mul_sum, Finset.sum_mul]
      rw [Finset.sum_comm]
      exact Finset.sum_congr rfl fun i _ => Finset.sum_congr rfl fun k _ => by ring
    rw [hswap, ← Finset.sum_add_distrib]
    refine Finset.sum_eq_zero fun i _ => ?_
    have h := ridge_normal_orthogonal hn i
    change (∑ k, ((w k : ℝ) * (x k i : ℝ)) * r k) + (penalty ridge i : ℝ) * (b i : ℝ) = 0 at h
    rw [← mul_assoc, ← add_mul, h, zero_mul]
  let e : ℝ := ∑ k, (w k : ℝ) * ridgePredict x d k ^ 2
  let p : ℝ := ∑ i, (penalty ridge i : ℝ) * d i ^ 2
  have hl : ridgeLoss x y w ridge c =
      ridgeLoss x y w ridge (fun i => (b i : ℝ)) + (e + p) := by
    change (∑ k, (w k : ℝ) * (ridgePredict x c k - (y k : ℝ)) ^ 2) +
      (∑ i, (penalty ridge i : ℝ) * c i ^ 2) = _
    calc
      _ = (∑ k, (w k : ℝ) * (r k + ridgePredict x d k) ^ 2) +
          ∑ i, (penalty ridge i : ℝ) * ((b i : ℝ) + d i) ^ 2 := by
        congr 1
        · exact Finset.sum_congr rfl fun k _ => by rw [hr]
        · exact Finset.sum_congr rfl fun i _ => by rw [← hc]
      _ = ridgeLoss x y w ridge (fun i => (b i : ℝ)) + (e + p) +
          2 * ((∑ k, (w k : ℝ) * (r k * ridgePredict x d k)) +
            (∑ i, (penalty ridge i : ℝ) * ((b i : ℝ) * d i))) := by
        rw [weighted_square_add, weighted_square_add]
        unfold ridgeLoss e p r ridgePredict
        ring
      _ = _ := by rw [hcross, mul_zero, add_zero]
  have hw' (k : Fin m) : (0 : ℝ) < (w k : ℝ) := by exact_mod_cast hw k
  have hp' (i : Fin n) : (0 : ℝ) ≤ (penalty ridge i : ℝ) := by
    have hridge : (0 : ℝ) ≤ (ridge : ℝ) := by exact_mod_cast hp.le
    by_cases h : i.val = 0 <;> simp [penalty, h, hridge]
  have he_nonneg (k : Fin m) : 0 ≤ (w k : ℝ) * ridgePredict x d k ^ 2 :=
    mul_nonneg (hw' k).le (sq_nonneg _)
  have hp_nonneg (i : Fin n) : 0 ≤ (penalty ridge i : ℝ) * d i ^ 2 :=
    mul_nonneg (hp' i) (sq_nonneg _)
  have he0 : 0 ≤ e := Finset.sum_nonneg fun k _ => he_nonneg k
  have hp0 : 0 ≤ p := Finset.sum_nonneg fun i _ => hp_nonneg i
  constructor
  · rw [hl]
    exact le_add_of_nonneg_right (add_nonneg he0 hp0)
  · intro hEq
    have hzero : e + p = 0 :=
      add_left_cancel (hl.symm.trans (hEq.symm.trans (add_zero _).symm))
    have he : e = 0 := by linarith only [hzero, he0, hp0]
    have hpz : p = 0 := by linarith only [hzero, he]
    have hz (k : Fin m) : ridgePredict x d k = 0 := by
      have h := (Finset.sum_eq_zero_iff_of_nonneg fun k _ => he_nonneg k).mp
        he k (Finset.mem_univ _)
      have hs := (mul_eq_zero.mp h).resolve_left (hw' k).ne'
      exact mul_self_eq_zero.mp (by simpa only [pow_two] using hs)
    have hpen (i : Fin n) : (penalty ridge i : ℝ) * d i = 0 := by
      have h := (Finset.sum_eq_zero_iff_of_nonneg fun i _ => hp_nonneg i).mp
        hpz i (Finset.mem_univ _)
      rcases mul_eq_zero.mp h with h | h
      · rw [h, zero_mul]
      · have hd0 : d i = 0 := mul_self_eq_zero.mp (by simpa only [pow_two] using h)
        rw [hd0, mul_zero]
    have hd (i : Fin n) : ∑ j, (ridgeGram x w ridge i j : ℝ) * d j = 0 := by
      simp [ridge_gram_apply, hz, hpen]
    funext i
    exact sub_eq_zero.mp (ridge_gram_kernel hi d hd i)

end NutriForm.Validation.Regression
