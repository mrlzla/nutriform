module
public import NutriForm.Validation.LogisticBound
public import Mathlib.Analysis.SpecialFunctions.Log.Basic
import Mathlib.Analysis.Calculus.Deriv.Pow
import Mathlib.Analysis.Calculus.LocalExtr.Basic
import Mathlib.Analysis.SpecialFunctions.ExpDeriv
import Mathlib.Analysis.SpecialFunctions.Log.Deriv
import Mathlib.Topology.Order.Compact
import Mathlib.Tactic.FieldSimp
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.Positivity
import Mathlib.Tactic.Ring

open scoped BigOperators

public section
namespace NutriForm.Validation.Logistic

/-- Weighted binary logistic loss with a ridge penalty on all slopes. -/
@[expose] noncomputable def loss {m n : Nat} (X : Fin m → Fin n → ℝ) (y w : Fin m → ℝ)
    (ridge : ℝ) (b : Fin n → ℝ) : ℝ :=
  (∑ i, w i * (Real.log (1 + Real.exp (logit X b i)) - y i * logit X b i)) +
    (ridge / 2) * ∑ j, if j.val = 0 then 0 else (b j) ^ 2

private theorem softplus_nonneg (z : ℝ) : 0 ≤ Real.log (1 + Real.exp z) :=
  Real.log_nonneg (le_add_of_nonneg_right (Real.exp_pos _).le)

private theorem le_softplus (z : ℝ) : z ≤ Real.log (1 + Real.exp z) := by
  calc
    z = Real.log (Real.exp z) := (Real.log_exp _).symm
    _ ≤ _ := Real.log_le_log (Real.exp_pos _) (le_add_of_nonneg_left zero_le_one)

private theorem row_nonneg (z y : ℝ) (hy : y = 0 ∨ y = 1) :
    0 ≤ Real.log (1 + Real.exp z) - y * z := by
  rcases hy with rfl | rfl
  · simpa using softplus_nonneg z
  · simpa using sub_nonneg.mpr (le_softplus z)

private theorem exists_minimizer {m n : Nat} (X : Fin m → Fin n → ℝ) (y w : Fin m → ℝ)
    (ridge : ℝ) (zero : Fin n) (hz : zero.val = 0) (hx : ∀ i, X i zero = 1)
    (hw : ∀ i, 0 < w i) (hy : ∀ i, y i = 0 ∨ y i = 1)
    (hn : ∃ i, y i = 0) (hp : ∃ i, y i = 1) (hr : 0 < ridge) :
    ∃ c, ∀ a, loss X y w ridge c ≤ loss X y w ridge a := by
  classical
  rcases hn with ⟨neg, hneg⟩
  rcases hp with ⟨pos, hpos⟩
  let row (b : Fin n → ℝ) (i : Fin m) :=
    w i * (Real.log (1 + Real.exp (logit X b i)) - y i * logit X b i)
  let sq (b : Fin n → ℝ) (j : Fin n) := if j.val = 0 then 0 else (b j) ^ 2
  have hrow (b : Fin n → ℝ) (i : Fin m) : 0 ≤ row b i :=
    mul_nonneg (hw i).le (row_nonneg _ _ (hy i))
  have hsq (b : Fin n → ℝ) (j : Fin n) : 0 ≤ sq b j := by
    dsimp [sq]
    split <;> positivity
  -- The loss at zero yields a nonempty sublevel set.
  let C := loss X y w ridge (fun _ => 0)
  let S : Set (Fin n → ℝ) := {b | loss X y w ridge b ≤ C}
  let M := 1 + C / (ridge / 2)
  have hbounds (b : Fin n → ℝ) (hb : b ∈ S) :
      (∀ j, j ≠ zero → |b j| ≤ M) ∧ (∀ i, row b i ≤ C) := by
    change (∑ i, row b i) + (ridge / 2) * ∑ j, sq b j ≤ C at hb
    have hrows : 0 ≤ ∑ i, row b i := Finset.sum_nonneg fun i _ => hrow b i
    have hsqs : 0 ≤ ∑ j, sq b j := Finset.sum_nonneg fun j _ => hsq b j
    have hr2 : 0 < ridge / 2 := by positivity
    constructor
    · intro j hj
      have hj' : j.val ≠ 0 := fun h => hj (Fin.ext (h.trans hz.symm))
      have hterm : sq b j ≤ ∑ k, sq b k :=
        Finset.single_le_sum (fun k _ => hsq b k) (Finset.mem_univ _)
      have hpen : (ridge / 2) * ∑ k, sq b k ≤ C := by linarith
      have hterm' : sq b j ≤ C / (ridge / 2) :=
        (le_div_iff₀ hr2).2 ((mul_comm (sq b j) _).trans_le
          ((mul_le_mul_of_nonneg_left hterm hr2.le).trans hpen))
      simp only [sq, hj', ite_false] at hterm'
      calc
        |b j| ≤ 1 + (b j) ^ 2 := by
          rw [← sq_abs]
          nlinarith [sq_nonneg (|b j| - 1)]
        _ ≤ M := add_le_add_right hterm' 1
    · intro i
      have hterm : row b i ≤ ∑ k, row b k :=
        Finset.single_le_sum (fun k _ => hrow b k) (Finset.mem_univ _)
      exact hterm.trans (by linarith [mul_nonneg hr2.le hsqs])
  -- Each slope is bounded by the ridge penalty, so the non-intercept part
  -- of each linear predictor is uniformly bounded on the sublevel set.
  let rest (b : Fin n → ℝ) (i : Fin m) := ∑ j ∈ Finset.univ.erase zero, X i j * b j
  let bound (i : Fin m) := ∑ j ∈ Finset.univ.erase zero, |X i j| * M
  have hsplit (b : Fin n → ℝ) (i : Fin m) : logit X b i = rest b i + b zero := by
    rw [logit, ← Finset.sum_erase_add _ _ (Finset.mem_univ zero), hx, one_mul]
  have hrest (b : Fin n → ℝ) (hb : b ∈ S) (i : Fin m) : |rest b i| ≤ bound i := by
    calc
      |rest b i| ≤ ∑ j ∈ Finset.univ.erase zero, |X i j * b j| :=
        Finset.abs_sum_le_sum_abs _ _
      _ ≤ bound i := by
        apply Finset.sum_le_sum
        intro j hj
        rw [abs_mul]
        exact mul_le_mul_of_nonneg_left ((hbounds b hb).1 j (Finset.ne_of_mem_erase hj)) (abs_nonneg _)
  let B := max M (max (C / w neg + bound neg) (C / w pos + bound pos))
  have hbox : S ⊆ Set.pi Set.univ (fun _ => Set.Icc (-B) B) := by
    intro b hb j _
    apply abs_le.mp
    by_cases hj : j = zero
    · subst j
      -- A zero label bounds the intercept above and a one label bounds it below.
      have ha : logit X b neg ≤ C / w neg := by
        apply (le_div_iff₀ (hw neg)).2
        rw [mul_comm]
        apply le_trans (mul_le_mul_of_nonneg_left (le_softplus _) (hw neg).le)
        simpa [row, hneg] using (hbounds b hb).2 neg
      have hc : -logit X b pos ≤ C / w pos := by
        apply (le_div_iff₀ (hw pos)).2
        rw [mul_comm]
        have h : -logit X b pos ≤ Real.log (1 + Real.exp (logit X b pos)) -
            logit X b pos := by linarith [softplus_nonneg (logit X b pos)]
        apply le_trans (mul_le_mul_of_nonneg_left h (hw pos).le)
        simpa [row, hpos] using (hbounds b hb).2 pos
      rw [hsplit] at ha hc
      have hu : b zero ≤ C / w neg + bound neg := by
        linarith [(abs_le.mp (hrest b hb neg)).1]
      have hl : -b zero ≤ C / w pos + bound pos := by
        linarith [(abs_le.mp (hrest b hb pos)).2]
      have hlB : -b zero ≤ B :=
        hl.trans ((le_max_right _ _).trans (le_max_right M _))
      exact abs_le.mpr ⟨by simpa only [neg_neg] using neg_le_neg hlB,
        hu.trans ((le_max_left _ _).trans (le_max_right M _))⟩
    · exact ((hbounds b hb).1 j hj).trans (le_max_left _ _)
  have hlogit (i : Fin m) : Continuous (fun b : Fin n → ℝ => logit X b i) := by
    unfold logit
    exact continuous_finsetSum _ (fun j _ => continuous_const.mul (continuous_apply j))
  have hcont : Continuous (loss X y w ridge) := by
    unfold loss
    refine (continuous_finsetSum _ (fun i _ => ?_)).add (continuous_const.mul
      (continuous_finsetSum _ (fun j _ => ?_)))
    · exact continuous_const.mul
        (((continuous_const.add (Real.continuous_exp.comp (hlogit i))).log
          (fun b => by
            change (1 + Real.exp (logit X b i)) ≠ 0
            positivity)).sub (continuous_const.mul (hlogit i)))
    · split
      · exact continuous_const
      · exact (continuous_apply j).pow 2
  have hclosed : IsClosed S := isClosed_le hcont continuous_const
  have hcompact : IsCompact S := (isCompact_univ_pi (fun _ => isCompact_Icc)).of_isClosed_subset hclosed hbox
  have hzero : (fun _ => 0) ∈ S := show loss X y w ridge (fun _ => 0) ≤ C from le_rfl
  obtain ⟨c, hc, hmin⟩ := hcompact.exists_isMinOn ⟨_, hzero⟩ hcont.continuousOn
  refine ⟨c, fun a => ?_⟩
  by_cases ha : a ∈ S
  · exact hmin ha
  · exact (show loss X y w ridge c ≤ C from hc).trans
      (le_of_not_ge (show ¬ loss X y w ridge a ≤ C from ha))

private theorem sig_eq_exp_div (z : ℝ) : sig z = Real.exp z / (1 + Real.exp z) := by
  rw [sig, Real.exp_neg]
  have h : Real.exp z ≠ 0 := (Real.exp_pos _).ne'
  have h' : (1 + Real.exp z) ≠ 0 := by positivity
  have h'' : (1 + (Real.exp z)⁻¹) ≠ 0 := by positivity
  field_simp [h, h', h'']
  ring

/-- At every global minimizer, the derivative along each coefficient vanishes. -/
theorem score_eq_zero_of_minimum {m n : Nat} (X : Fin m → Fin n → ℝ)
    (y w : Fin m → ℝ) (ridge : ℝ) (c : Fin n → ℝ)
    (hmin : ∀ a, loss X y w ridge c ≤ loss X y w ridge a) (j : Fin n) :
    score X y w ridge c j = 0 := by
  let shift (t : ℝ) (k : Fin n) := c k + if k = j then t else 0
  have hshift : shift 0 = c := by funext k; simp [shift]
  have hlogit (i : Fin m) (t : ℝ) :
      logit X (shift t) i = logit X c i + X i j * t := by
    simp [logit, shift, mul_add, Finset.sum_add_distrib, mul_ite]
  have hz (i : Fin m) : HasDerivAt (fun t => logit X (shift t) i) (X i j) 0 := by
    simp only [hlogit]
    simpa using ((hasDerivAt_id (0 : ℝ)).const_mul (X i j)).const_add (logit X c i)
  have hrow (i : Fin m) : HasDerivAt
      (fun t => w i * (Real.log (1 + Real.exp (logit X (shift t) i)) -
        y i * logit X (shift t) i))
      (w i * X i j * (sig (logit X c i) - y i)) 0 := by
    have hexp := ((hz i).exp).const_add 1
    have hlog := hexp.log (by positivity)
    have htotal := (hlog.sub ((hz i).const_mul (y i))).const_mul (w i)
    simp only [hshift] at htotal
    convert htotal using 1
    rw [sig_eq_exp_div]
    ring
  have hsq (k : Fin n) : HasDerivAt
      (fun t => if k.val = 0 then 0 else (shift t k) ^ 2)
      (if k = j then (if j.val = 0 then 0 else 2 * c j) else 0) 0 := by
    by_cases hk : k = j
    · subst k
      by_cases hj : j.val = 0
      · simpa only [hj, ite_true] using hasDerivAt_const (0 : ℝ) (0 : ℝ)
      · have ht := ((hasDerivAt_id (0 : ℝ)).const_add (c j)).fun_pow 2
        simpa [shift, hj] using ht
    · by_cases hk' : k.val = 0
      · simpa only [hk, hk', ite_true, ite_false] using hasDerivAt_const (0 : ℝ) (0 : ℝ)
      · simpa only [shift, hk, hk', ite_false, add_zero] using
          hasDerivAt_const (0 : ℝ) (c k ^ 2)
  have hrows := HasDerivAt.fun_sum (u := Finset.univ) (fun i _ => hrow i)
  have hsqs := (HasDerivAt.fun_sum (u := Finset.univ) (fun k _ => hsq k)).const_mul (ridge / 2)
  have hderiv : HasDerivAt (fun t => loss X y w ridge (shift t))
      (score X y w ridge c j) 0 := by
    unfold score loss
    convert hrows.add hsqs using 1
    simp only [Finset.sum_ite_eq', Finset.mem_univ, ite_true]
    split <;> ring
  have hlocal : IsLocalMin (fun t => loss X y w ridge (shift t)) 0 :=
    (isMinOn_univ_iff.2 (fun t => by simpa only [hshift] using hmin (shift t))).isLocalMin
      Filter.univ_mem
  exact hlocal.hasDerivAt_eq_zero hderiv

/-- With both classes observed and a positive ridge penalty on the slopes, the
weighted logistic loss attains a minimum whose penalized score vanishes. -/
theorem exists_minimum {m n : Nat} (X : Fin m → Fin n → ℝ) (y w : Fin m → ℝ)
    (ridge : ℝ) (zero : Fin n) (hz : zero.val = 0) (hx : ∀ i, X i zero = 1)
    (hw : ∀ i, 0 < w i) (hy : ∀ i, y i = 0 ∨ y i = 1)
    (hn : ∃ i, y i = 0) (hp : ∃ i, y i = 1) (hr : 0 < ridge) :
    ∃ c, (∀ a, loss X y w ridge c ≤ loss X y w ridge a) ∧
      ∀ j, score X y w ridge c j = 0 := by
  obtain ⟨c, hmin⟩ := exists_minimizer X y w ridge zero hz hx hw hy hn hp hr
  exact ⟨c, hmin, score_eq_zero_of_minimum X y w ridge c hmin⟩

end NutriForm.Validation.Logistic
