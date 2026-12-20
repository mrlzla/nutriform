module
public import Mathlib.Analysis.SpecialFunctions.Exp
public import Mathlib.Algebra.BigOperators.Fin
public import Mathlib.Analysis.SpecialFunctions.Sigmoid
import Mathlib.Algebra.Order.BigOperators.Ring.Finset
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.Ring

open scoped BigOperators

public section
namespace NutriForm.Validation.Logistic

/-- Linear predictor for one row of the design matrix. -/
@[expose] noncomputable def logit {m n : ℕ} (X : Fin m → Fin n → ℝ)
    (b : Fin n → ℝ) (i : Fin m) : ℝ :=
  ∑ j, X i j * b j

/-- The logistic sigmoid. -/
@[expose] noncomputable def sig (z : ℝ) : ℝ :=
  1 / (1 + Real.exp (-z))

/-- The weighted logistic score with an unpenalized first coefficient. -/
@[expose] noncomputable def score {m n : ℕ} (X : Fin m → Fin n → ℝ) (y w : Fin m → ℝ)
    (ridge : ℝ) (b : Fin n → ℝ) (j : Fin n) : ℝ :=
  (∑ i, w i * X i j * (sig (logit X b i) - y i)) +
    (if j.val = 0 then 0 else ridge * b j)

/-- The intercept score after shifting all the linear predictors by the same amount. -/
@[expose] noncomputable def intercept {m n : ℕ} (X : Fin m → Fin n → ℝ) (y w : Fin m → ℝ)
    (b : Fin n → ℝ) (shift : ℝ) : ℝ :=
  ∑ i, w i * (sig (logit X b i + shift) - y i)

/-- `sig` is Mathlib's `Real.sigmoid`, so its library facts apply here. -/
theorem sig_eq_sigmoid : sig = Real.sigmoid := by
  funext z
  simp [sig, Real.sigmoid, one_div]

/-- The logistic sigmoid is monotone. -/
theorem sig_monotone : Monotone sig := sig_eq_sigmoid ▸ Real.sigmoid_monotone

private theorem score_difference_lower {m n : ℕ} (X : Fin m → Fin n → ℝ)
    (y w : Fin m → ℝ) (ridge : ℝ) (b c : Fin n → ℝ) (hw : ∀ i, 0 < w i) :
    (∑ j, if j.val = 0 then 0 else ridge * (b j - c j) ^ 2) ≤
      ∑ j, (score X y w ridge b j - score X y w ridge c j) * (b j - c j) := by
  let d : Fin n → ℝ := fun j => b j - c j
  let q : Fin m → ℝ := fun i => w i * (sig (logit X b i) - sig (logit X c i))
  have hs (j : Fin n) : (score X y w ridge b j - score X y w ridge c j) * d j =
      (∑ i, q i * X i j) * d j + (if j.val = 0 then 0 else ridge * d j ^ 2) := by
    have hdata : (∑ i, w i * X i j * (sig (logit X b i) - y i)) -
        (∑ i, w i * X i j * (sig (logit X c i) - y i)) = ∑ i, q i * X i j := by
      rw [← Finset.sum_sub_distrib]
      exact Finset.sum_congr rfl fun i _ => by dsimp [q]; ring
    unfold score
    by_cases hz : j.val = 0
    · simp [hz, hdata]
    · simp only [hz, ite_false]
      rw [add_sub_add_comm, hdata]
      dsimp [d]
      ring
  have hswap : (∑ j, (∑ i, q i * X i j) * d j) =
      ∑ i, q i * (logit X b i - logit X c i) := by
    simp only [logit, ← Finset.sum_sub_distrib, ← mul_sub, d,
      Finset.sum_mul, Finset.mul_sum]
    rw [Finset.sum_comm]
    exact Finset.sum_congr rfl fun i _ => Finset.sum_congr rfl fun j _ => by ring
  have hdata : 0 ≤ ∑ i, q i * (logit X b i - logit X c i) := by
    refine Finset.sum_nonneg fun i _ => ?_
    dsimp [q]
    rcases le_total (logit X b i) (logit X c i) with h | h
    · exact mul_nonneg_of_nonpos_of_nonpos
        (mul_nonpos_of_nonneg_of_nonpos (hw i).le (sub_nonpos.mpr (sig_monotone h)))
        (sub_nonpos.mpr h)
    · exact mul_nonneg (mul_nonneg (hw i).le (sub_nonneg.mpr (sig_monotone h)))
        (sub_nonneg.mpr h)
  change _ ≤ ∑ j, (score X y w ridge b j - score X y w ridge c j) * d j
  simp only [hs, Finset.sum_add_distrib, hswap]
  exact le_add_of_nonneg_left hdata

/-- Bounds the coefficient error using a score bound and a bracket on the
    intercept score. The slopes are controlled by the ridge penalty. -/
theorem coefficient_error_bound {m n : ℕ} (X : Fin m → Fin n → ℝ) (y w : Fin m → ℝ)
    (ridge : ℝ) (b c : Fin n → ℝ) (zero : Fin n) (B eps delta r : ℝ)
    (hz : zero.val = 0) (hX : ∀ i, X i zero = 1) (hw : ∀ i, 0 < w i)
    (hridge : 0 < ridge) (hB : 0 < B) (heps : 0 < eps) (hdelta : 0 < delta) (hr : 0 < r)
    (hrows : ∀ i, ∑ j, |X i j| ≤ B)
    (hstat : ∀ j, score X y w ridge c j = 0)
    (hscore : ∀ j, |score X y w ridge b j| ≤ eps)
    (hleft : intercept X y w b (-delta) < 0)
    (hright : 0 < intercept X y w b delta)
    (hstrict : eps * (delta + (B + n) * r) < ridge * r ^ 2) :
    ∀ j, |b j - c j| ≤ if j.val = 0 then delta + B * r else r := by
  let d : Fin n → ℝ := fun j => b j - c j
  let slopes : Finset (Fin n) := Finset.univ.erase zero
  let slopeError : Fin n → ℝ := fun j => if j = zero then 0 else |d j|
  have hnonempty : (Finset.univ : Finset (Fin n)).Nonempty :=
    ⟨zero, Finset.mem_univ _⟩
  obtain ⟨k, _, hk⟩ := Finset.exists_max_image Finset.univ slopeError hnonempty
  let t := slopeError k
  have ht : 0 ≤ t := by
    simpa [slopeError, t] using hk zero (Finset.mem_univ zero)
  have hslope (j : Fin n) (hj : j ≠ zero) : |d j| ≤ t := by
    have h : slopeError j ≤ t := hk j (Finset.mem_univ j)
    simpa only [slopeError, ite_eq_right hj] using h
  have hzero_iff (j : Fin n) : j.val = 0 ↔ j = zero :=
    ⟨fun h => Fin.ext (h.trans hz.symm), fun h => h ▸ hz⟩
  have htail (i : Fin m) : |∑ j ∈ slopes, X i j * d j| ≤ B * t := by
    calc
      _ ≤ ∑ j ∈ slopes, |X i j * d j| := Finset.abs_sum_le_sum_abs _ _
      _ ≤ ∑ j ∈ slopes, |X i j| * t := by
        refine Finset.sum_le_sum fun j hj => ?_
        rw [abs_mul]
        exact mul_le_mul_of_nonneg_left (hslope j (Finset.mem_erase.mp hj).1) (abs_nonneg _)
      _ = (∑ j ∈ slopes, |X i j|) * t := by rw [Finset.sum_mul]
      _ ≤ B * t := by
        apply mul_le_mul_of_nonneg_right _ ht
        exact (Finset.sum_le_sum_of_subset_of_nonneg (Finset.erase_subset _ _)
          (fun j _ _ => abs_nonneg (X i j))).trans (hrows i)
  have hlinear (i : Fin m) :
      logit X b i - logit X c i = (∑ j ∈ slopes, X i j * d j) + d zero := by
    simp only [logit, ← Finset.sum_sub_distrib, ← mul_sub, ← show
      (fun j => b j - c j) = d from rfl]
    rw [← Finset.sum_erase_add _ _ (Finset.mem_univ zero), hX i, one_mul]
  have hstat0 : intercept X y w c 0 = 0 := by
    simpa [score, intercept, hX, hz] using hstat zero
  have hcompare (u v : Fin n → ℝ) (a e : ℝ)
      (h : ∀ i, logit X u i + a ≤ logit X v i + e) :
      intercept X y w u a ≤ intercept X y w v e := by
    unfold intercept
    exact Finset.sum_le_sum fun i _ =>
      mul_le_mul_of_nonneg_left (sub_le_sub_right (sig_monotone (h i)) (y i)) (hw i).le
  have hcenter : |d zero| ≤ delta + B * t := by
    apply abs_le.mpr
    constructor
    · by_contra! h
      have hh := hcompare b c delta 0 fun i => by
        linarith only [h, hlinear i, (abs_le.mp (htail i)).2]
      rw [hstat0] at hh
      exact (not_le_of_gt hright) hh
    · by_contra! h
      have hh := hcompare c b 0 (-delta) fun i => by
        linarith only [h, hlinear i, (abs_le.mp (htail i)).1]
      rw [hstat0] at hh
      exact (not_le_of_gt hleft) hh
  have hdot (j : Fin n) : score X y w ridge b j * d j ≤ eps * |d j| := by
    calc
      _ ≤ |score X y w ridge b j * d j| := le_abs_self _
      _ ≤ eps * |d j| := by
        rw [abs_mul]
        exact mul_le_mul_of_nonneg_right (hscore j) (abs_nonneg _)
  have hupper : (∑ j, score X y w ridge b j * d j) ≤ eps * (delta + (B + n) * t) := by
    have hcard : (slopes.card : ℝ) ≤ n := by
      have h : slopes.card ≤ n := by
        simpa only [slopes, Finset.card_univ, Fintype.card_fin] using
          Finset.card_le_card (Finset.erase_subset zero
            (Finset.univ : Finset (Fin n)))
      exact_mod_cast h
    calc
      _ = (∑ j ∈ slopes, score X y w ridge b j * d j) +
          score X y w ridge b zero * d zero := (Finset.sum_erase_add _ _ (Finset.mem_univ zero)).symm
      _ ≤ (∑ _j ∈ slopes, eps * t) + eps * (delta + B * t) := by
        apply add_le_add
        · exact Finset.sum_le_sum fun j hj => (hdot j).trans
            (mul_le_mul_of_nonneg_left (hslope j (Finset.mem_erase.mp hj).1) heps.le)
        · exact (hdot zero).trans (mul_le_mul_of_nonneg_left hcenter heps.le)
      _ ≤ (n : ℝ) * (eps * t) + eps * (delta + B * t) := by
        simp only [Finset.sum_const, nsmul_eq_mul]
        exact add_le_add_left (mul_le_mul_of_nonneg_right hcard (mul_nonneg heps.le ht)) _
      _ = eps * (delta + (B + n) * t) := by ring
  have htr : t ≤ r := by
    by_contra! hrt
    have hk0 : k ≠ zero := by
      intro h
      have ht0 : t = 0 := by simp [t, slopeError, h]
      linarith only [hr, hrt, ht0]
    have htk : t = |d k| := by simp [t, slopeError, hk0]
    have hpen : ridge * t ^ 2 ≤ ∑ j, if j.val = 0 then 0 else ridge * d j ^ 2 := by
      have h := Finset.single_le_sum (f := fun j : Fin n =>
        if j.val = 0 then 0 else ridge * d j ^ 2)
        (fun j _ => by split_ifs <;> first | exact le_rfl | exact mul_nonneg hridge.le (sq_nonneg _))
        (Finset.mem_univ k)
      simpa only [ite_eq_right ((hzero_iff k).not.mpr hk0), htk, sq_abs] using h
    have hlower : (∑ j, if j.val = 0 then 0 else ridge * d j ^ 2) ≤
        ∑ j, score X y w ridge b j * d j := by
      simpa only [hstat, sub_zero, d] using score_difference_lower X y w ridge b c hw
    have hfit : ridge * t ^ 2 ≤ eps * (delta + (B + n) * t) :=
      hpen.trans (hlower.trans hupper)
    have hquad : ridge * r ^ 2 * t ≤ ridge * t ^ 2 * r := by
      nlinarith only [mul_nonneg (mul_nonneg hridge.le (mul_nonneg hr.le ht))
        (sub_nonneg.mpr hrt.le)]
    have hscale : eps * (delta + (B + n) * t) * r ≤ eps * (delta + (B + n) * r) * t := by
      nlinarith only [mul_nonneg heps.le (mul_nonneg hdelta.le (sub_nonneg.mpr hrt.le))]
    exact (not_le_of_gt (mul_lt_mul_of_pos_right hstrict (hr.trans hrt)))
      (hquad.trans ((mul_le_mul_of_nonneg_right hfit hr.le).trans hscale))
  intro j
  by_cases hj : j.val = 0
  · have hje := (hzero_iff j).mp hj
    rw [ite_eq_left hj, hje]
    exact hcenter.trans (add_le_add_right (mul_le_mul_of_nonneg_left htr hB.le) delta)
  · simpa only [ite_eq_right hj, d] using (hslope j ((hzero_iff j).not.mp hj)).trans htr

end NutriForm.Validation.Logistic
