module
public import NutriForm.Validation.LogisticProofs
public import NutriForm.Validation.CertifiedLogistic
import Mathlib.Algebra.Order.BigOperators.Group.Finset
import Mathlib.Tactic.Linarith

public section
namespace NutriForm.Validation.Logistic
open Regression (Problem passed Vec)

theorem fit_sound {rows ridge f} (h : fit rows ridge = some f) :
    VascularRisk.fit rows ridge = some f.beta ∧
    ∃ (p : Problem (rows.map (·.x)).size f.beta.size) (w : Vec (rows.map (·.x)).size) (q : Rat),
      Regression.faithful (rows.map (·.x)) (rows.map (·.y)) f.beta p ∧
      Regression.represents (weights rows) w ∧ Sensitivity.binary64 ridge = some q ∧
      accurate p w q f.bounds := by
  simp only [fit,bind,Option.bind_eq_some_iff,pure,Option.some.injEq] at h
  obtain ⟨_,hb,_,hc,rfl⟩ := h
  exact ⟨hb,verify_sound hc⟩

private theorem dot_error {n : Nat} (x b : Vec n) (c : Fin n → ℝ) (limits : Limits)
    (bounds : ∀ j, |(b j : ℝ) - c j| ≤ (error limits j : ℝ)) :
    |(Regression.dot x b : ℝ) - ∑ j, (x j : ℝ)*c j| ≤
      (sum (fun j => magnitude (x j) * error limits j) : ℝ) := by
  rw [dot_cast, ← Finset.sum_sub_distrib, sum_cast]
  apply le_trans (Finset.abs_sum_le_sum_abs _ _)
  apply Finset.sum_le_sum
  intro i _
  rw [← mul_sub, abs_mul, Rat.cast_mul, abs_cast]
  exact mul_le_mul_of_nonneg_left (bounds i) (abs_nonneg _)

/-- A certified prediction is close to the sigmoid evaluated at every
    admissible coefficient vector, including each real minimizer from fit_sound.
    This result includes numerical rounding in the native prediction. -/
theorem predict_sound {f x y} (h : predict f x = some y)
    (b : Vec f.beta.size) (hb : Regression.represents f.beta b)
    (c : Fin f.beta.size → ℝ)
    (bounds : ∀ j, |(b j : ℝ) - c j| ≤ (error f.bounds j : ℝ)) :
    y = VascularRisk.probability f.beta x ∧
    ∃ (a : Vec f.beta.size) (v : Rat), Regression.represents x a ∧
      Sensitivity.binary64 y = some v ∧
      |(v : ℝ) - sig (∑ j, (a j : ℝ)*c j)| ≤ 1/10000000 := by
  simp only [predict,bind,Option.bind_eq_some_iff,pure,Option.some.injEq] at h
  obtain ⟨_,_,v,hv,_,ha,_,hb',⟨l,_⟩,hl,⟨_,u⟩,hu,_,he,rfl⟩ := h
  refine ⟨rfl,_,v,passed ha,hv,?_⟩
  have eq {b' : Vec f.beta.size} (h' : Regression.represents f.beta b') : b' = b := by
    funext j
    exact Option.some.inj ((h'.2 j).symm.trans (hb.2 j))
  rw [eq (passed hb')] at hl hu
  have e := abs_le.mp (dot_error (fun j => (Regression.entry x j.val).getD 0) b c f.bounds bounds)
  simp only [Regression.view_eq] at hl hu
  have lo := (bracket_sound hl).1
  have hi := (bracket_sound hu).2
  rw [Rat.cast_sub] at lo
  rw [Rat.cast_add] at hi
  obtain ⟨h₁,h₂⟩ := passed he
  have left := lift_le h₁
  have right := lift_le h₂
  unfold probabilityLimit at left right
  push_cast at left right
  rw [abs_le]
  have high := hi.trans right
  have low := left.trans lo
  let a := fun j : Fin f.beta.size => (Regression.entry x j.val).getD 0
  have upper : sig (∑ j, (a j : ℝ)*c j) ≤ (v : ℝ) + 1/10000000 :=
    le_trans (sig_monotone (by dsimp [a]; linarith only [e.1])) high
  have lower : (v : ℝ) - 1/10000000 ≤ sig (∑ j, (a j : ℝ)*c j) :=
    le_trans low (sig_monotone (by dsimp [a]; linarith only [e.2]))
  simp only [Regression.view_eq]
  dsimp [a] at upper lower
  constructor <;> linarith only [upper,lower]

/-- End-to-end numerical guarantee for a fitted model and one held-out row.
    The minimum exists and every minimizing vector gives a probability within
    the limit of the actual binary64 result returned by the numerical model. -/
theorem fit_predict_sound {rows ridge f x y} (trained : fit rows ridge = some f)
    (scored : predict f x = some y) :
    ∃ (p : Problem (rows.map (·.x)).size f.beta.size)
        (w : Vec (rows.map (·.x)).size) (q : Rat),
      Regression.faithful (rows.map (·.x)) (rows.map (·.y)) f.beta p ∧
      Regression.represents (weights rows) w ∧ Sensitivity.binary64 ridge = some q ∧
      accurate p w q f.bounds ∧
      ∀ c, (∀ a, loss (realMat p.design) (realVec p.response) (realVec w) q c ≤
        loss (realMat p.design) (realVec p.response) (realVec w) q a) →
        ∃ (z : Vec f.beta.size) (v : Rat), Regression.represents x z ∧
          Sensitivity.binary64 y = some v ∧
          |(v : ℝ) - sig (∑ j, (z j : ℝ)*c j)| ≤ 1/10000000 := by
  obtain ⟨_,p,w,q,hp,hw,hq,ha⟩ := fit_sound trained
  refine ⟨p,w,q,hp,hw,hq,ha,?_⟩
  intro c hc
  exact (predict_sound scored p.candidate hp.2.1 c (fun j => (ha.2 c hc j).1)).2

end NutriForm.Validation.Logistic
