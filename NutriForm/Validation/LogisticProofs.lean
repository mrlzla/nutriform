module
public import NutriForm.Validation.LogisticCheck
public import NutriForm.Validation.LogisticExistence
public import NutriForm.Validation.SigmoidProofs
public import NutriForm.Validation.RegressionProofs
import Mathlib.Data.Rat.BigOperators
import Mathlib.Tactic.Linarith

public section
namespace NutriForm.Validation.Logistic
open Regression (Vec Mat Problem view view_eq passed)

theorem sum_cast {n : Nat} (v : Vec n) :
    (sum v : ℝ) = ∑ i, (v i : ℝ) := by
  rw [sum, ← List.ofFn_eq_map, List.sum_ofFn, Rat.cast_sum]

theorem dot_cast {n : Nat} (a b : Vec n) :
    (Regression.dot a b : ℝ) = ∑ j, (a j : ℝ) * (b j : ℝ) := by
  rw [Regression.dot, ← List.ofFn_eq_map, List.sum_ofFn, Rat.cast_sum]
  simp only [Rat.cast_mul]

theorem lift_le {a b : Rat} (h : a ≤ b) : (a : ℝ) ≤ (b : ℝ) := by exact_mod_cast h
theorem lift_lt {a b : Rat} (h : a < b) : (a : ℝ) < (b : ℝ) := by exact_mod_cast h

def covers (z d : ℝ) (s : Probe) : Prop :=
  (s.low : ℝ) ≤ sig z ∧ sig z ≤ s.high ∧
  sig (z + -d) ≤ s.leftUpper ∧ (s.rightLower : ℝ) ≤ sig (z+d)

theorem probe_sound {z d : Rat} {s : Probe} (h : probe z d = some s) :
    covers z d s := by
  simp only [probe, bind, Option.bind_eq_some_iff, pure, Option.some.injEq] at h
  obtain ⟨⟨a,b⟩,h₁,⟨_,l⟩,h₂,⟨r,_⟩,h₃,rfl⟩ := h
  have left := (bracket_sound h₂).2
  have right := (bracket_sound h₃).1
  rw [Rat.cast_sub, sub_eq_add_neg] at left
  rw [Rat.cast_add] at right
  exact ⟨(bracket_sound h₁).1,(bracket_sound h₁).2,left,right⟩

theorem term_sound (a y : Rat) {z d : ℝ} {s : Probe} (h : covers z d s) :
    (term a y s false : ℝ) ≤ (a : ℝ) * (sig z - y) ∧
    (a : ℝ) * (sig z - y) ≤ (term a y s true : ℝ) := by
  by_cases ha : 0 ≤ a
  · have hh : 0 ≤ (a : ℝ) := by exact_mod_cast ha
    simp only [term,ha,ite_true,Bool.false_eq_true,ite_false,Rat.cast_mul,Rat.cast_sub]
    exact ⟨mul_le_mul_of_nonneg_left (sub_le_sub_right h.1 _) hh,
      mul_le_mul_of_nonneg_left (sub_le_sub_right h.2.1 _) hh⟩
  · have hh : (a : ℝ) ≤ 0 := by exact_mod_cast (le_of_not_ge ha)
    simp only [term,ha,ite_true,Bool.false_eq_true,ite_false,Rat.cast_mul,Rat.cast_sub]
    exact ⟨mul_le_mul_of_nonpos_left (sub_le_sub_right h.2.1 _) hh,
      mul_le_mul_of_nonpos_left (sub_le_sub_right h.1 _) hh⟩

@[expose] noncomputable def realVec {n : Nat} (v : Vec n) (i : Fin n) : ℝ := v i
@[expose] noncomputable def realMat {m n : Nat} (a : Mat m n) (i : Fin m) (j : Fin n) : ℝ := a i j

theorem residuals_sound {m n : Nat} (p : Problem m n) (w : Vec m) (q : Rat)
    (s : Fin m → Probe) (c : Limits) (hw : ∀ i, 0 < w i)
    (hs : ∀ i, covers (logit (realMat p.design) (realVec p.candidate) i) c.delta (s i))
    (h : residuals p w q s c) :
    (∀ j, |score (realMat p.design) (realVec p.response) (realVec w) q
      (realVec p.candidate) j| ≤ c.eps) ∧
    intercept (realMat p.design) (realVec p.response) (realVec w) (realVec p.candidate) (-c.delta) < 0 ∧
    0 < intercept (realMat p.design) (realVec p.response) (realVec w) (realVec p.candidate) c.delta := by
  refine ⟨?_,?_,?_⟩
  · intro j
    have low := lift_le (h.1 j).1
    have high := lift_le (h.1 j).2
    simp only [endpoint,Rat.cast_neg,Rat.cast_add,sum_cast,apply_ite
      (fun a : Rat => (a : ℝ)),Rat.cast_zero,Rat.cast_mul] at low high
    have bound i := term_sound (w i * p.design i j) (p.response i) (hs i)
    simp only [Rat.cast_mul] at bound
    rw [abs_le]
    exact ⟨low.trans (add_le_add_left (Finset.sum_le_sum fun i _ => (bound i).1) _),
      le_trans (add_le_add_left (Finset.sum_le_sum fun i _ => (bound i).2) _) high⟩
  · have hleft := lift_lt h.2.1
    simp only [sum_cast,Rat.cast_zero,Rat.cast_mul,Rat.cast_sub] at hleft
    apply lt_of_le_of_lt _ hleft
    exact Finset.sum_le_sum fun i _ => mul_le_mul_of_nonneg_left
      (sub_le_sub_right (hs i).2.2.1 _) (by change 0 ≤ (w i : ℝ); exact_mod_cast (hw i).le)
  · have hright := lift_lt h.2.2
    simp only [sum_cast,Rat.cast_zero,Rat.cast_mul,Rat.cast_sub] at hright
    apply lt_of_lt_of_le hright
    exact Finset.sum_le_sum fun i _ => mul_le_mul_of_nonneg_left
      (sub_le_sub_right (hs i).2.2.2 _) (by change 0 ≤ (w i : ℝ); exact_mod_cast (hw i).le)

@[expose] def accurate {m n : Nat} (p : Problem m n) (w : Vec m) (q : Rat) (c : Limits) : Prop :=
  let f := loss (realMat p.design) (realVec p.response) (realVec w) q
  (∃ b, ∀ a, f b ≤ f a) ∧
  ∀ b, (∀ a, f b ≤ f a) → ∀ j,
    |(p.candidate j : ℝ) - b j| ≤ (error c j : ℝ) ∧
    (error c j : ℝ) ≤ 1/100000000

theorem abs_cast (x : Rat) : (magnitude x : ℝ) = |(x : ℝ)| := by
  by_cases h : x < 0
  · have hn : (x : ℝ) < 0 := by exact_mod_cast h
    simp [magnitude,h,abs_of_neg hn]
  · have hp : (0 : ℝ) ≤ x := by exact_mod_cast (not_lt.mp h)
    simp [magnitude,h,abs_of_nonneg hp]

theorem check_sound {m n : Nat} {p : Problem m n} {w : Vec m} {q : Rat}
    {c : Limits} (h : check p w q c = some ()) : accurate p w q c := by
  simp only [check,bind,Option.bind_eq_some_iff] at h
  obtain ⟨_,hg,_,hb,_,hp,_,ho,hs⟩ := h
  obtain ⟨_,hn,hq,hw,hx⟩ := passed hg
  obtain ⟨hy,⟨neg,hneg⟩,⟨pos,hpos⟩⟩ := passed hb
  obtain ⟨hB,he,hd,hr,hrow,hstrict,hslope,hint⟩ := passed hp
  let zero : Fin n := ⟨0,hn⟩
  have x0 : ∀ i, realMat p.design i zero = 1 := by
    intro i
    simp [realMat, hx i zero rfl]
  have weights : ∀ i, 0 < realVec w i := by
    intro i
    simpa [realVec] using lift_lt (hw i)
  have both : ∀ i, realVec p.response i = 0 ∨ realVec p.response i = 1 := by
    intro i
    rcases hy i with a|a <;> simp [realVec,a]
  have hqr : (0 : ℝ) < q := by simpa using lift_lt hq
  obtain ⟨opt,hopt,_⟩ := exists_minimum _ _ _ _ zero rfl x0 weights both
    ⟨neg,by simp [realVec,hneg]⟩ ⟨pos,by simp [realVec,hpos]⟩ hqr
  refine ⟨⟨opt,hopt⟩,?_⟩
  intro b hmin j
  have ready := passed ho
  unfold complete at ready
  have pp := of_decide_eq_true ready
  simp only [view_eq] at pp
  have all := passed hs
  simp only [view_eq] at all
  have probes (i : Fin m) :
      covers (logit (realMat p.design) (realVec p.candidate) i) c.delta
        ((probe (Regression.dot (p.design i) p.candidate) c.delta).getD default) := by
    obtain ⟨s,h⟩ := Option.isSome_iff_exists.mp (pp i)
    rw [h,Option.getD_some]
    simpa only [dot_cast,logit,realMat,realVec] using probe_sound h
  obtain ⟨scoreBound,left,right⟩ := residuals_sound p w q _ c hw probes all
  have rows : ∀ i, ∑ k, |realMat p.design i k| ≤ (c.maxRow : ℝ) := by
    intro i
    simpa only [realMat,sum_cast,abs_cast] using lift_le (hrow i)
  have strict := lift_lt hstrict
  push_cast at strict
  have hxerr := coefficient_error_bound _ _ _ _ _ b zero c.maxRow c.eps c.delta c.slope
    rfl x0 weights hqr (by simpa using lift_lt hB) (by simpa using lift_lt he)
    (by simpa using lift_lt hd) (by simpa using lift_lt hr) rows
    (score_eq_zero_of_minimum _ _ _ _ _ hmin) scoreBound left right strict j
  constructor
  · simpa only [error, Limits.interceptBound, realVec, apply_ite (fun x : Rat => (x : ℝ)),
      Rat.cast_add,Rat.cast_mul] using hxerr
  · have u : error c j ≤ Regression.tolerance := by
      unfold error
      split <;> assumption
    simpa [Regression.tolerance] using lift_le u

theorem verify_sound {xs y weights ridge b c} (h : verify xs y weights ridge b = some c) :
    ∃ (p : Problem xs.size b.size) (w : Vec xs.size) (q : Rat),
      Regression.faithful xs y b p ∧ Regression.represents weights w ∧
      Sensitivity.binary64 ridge = some q ∧ accurate p w q c := by
  simp only [verify,Regression.readProblem,bind,Option.bind_eq_some_iff,pure,Option.some.injEq] at h
  obtain ⟨_,⟨_,hf,rfl⟩,q,hq,_,hw,⟨⟩,hc,rfl⟩ := h
  exact ⟨_,_,q,passed hf,passed hw,hq,check_sound hc⟩

end NutriForm.Validation.Logistic
