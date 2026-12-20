module
public import NutriForm.Validation.GlucoseUpdate
public import Mathlib.Data.Matrix.Mul
public import Mathlib.LinearAlgebra.Matrix.Notation
import Mathlib.Tactic

/-! The exact recursive glucose update is the Sherman–Morrison step. If the covariance `P`
    is the inverse of an information matrix `G` and is symmetric, the updated covariance is
    the inverse of `G + x xᵀ` and the updated adjustment solves the updated normal equations.
    Without decay the recursion therefore reproduces the batch ridge fit whose penalty is the
    prior information. -/
public section
namespace NutriForm.Validation.GlucoseUpdate
open Matrix
open Regression (Vec)

/-- View a function table as a Mathlib matrix. -/
abbrev toM {n : Nat} (P : Mat n) : Matrix (Fin n) (Fin n) ℚ := Matrix.of P

theorem dot_eq {n : Nat} (a b : Vec n) : dot a b = a ⬝ᵥ b := by
  rw [dot, ← List.ofFn_eq_map, List.sum_ofFn]
  rfl

theorem v_eq {n : Nat} (s : Step n) : s.v = toM s.P *ᵥ s.x := by
  funext i
  simp [Step.v, dot_eq, mulVec, dotProduct]

theorem den_eq {n : Nat} (s : Step n) : s.den = 1 + s.x ⬝ᵥ (toM s.P *ᵥ s.x) := by
  rw [Step.den, dot_eq, v_eq]

theorem covariance_eq {n : Nat} (s : Step n) :
    toM s.covariance = toM s.P - s.den⁻¹ • vecMulVec s.v s.v := by
  ext i j
  simp [Step.covariance, Step.covarianceAt, vecMulVec_apply, div_eq_inv_mul]

theorem adjustment_eq {n : Nat} (s : Step n) :
    s.adjustment = s.θ + (s.residual / s.den) • s.v := by
  funext i
  simp only [Step.adjustment, Step.adjustmentAt, Pi.add_apply, Pi.smul_apply, smul_eq_mul]
  ring

/-- The updated covariance is the inverse of the updated information matrix. -/
theorem covariance_inverse {n : Nat} (s : Step n) (G : Matrix (Fin n) (Fin n) ℚ)
    (hGP : G * toM s.P = 1) (hsym : (toM s.P)ᵀ = toM s.P) (hden : s.den ≠ 0) :
    (G + vecMulVec s.x s.x) * toM s.covariance = 1 := by
  have hv : s.v = toM s.P *ᵥ s.x := v_eq s
  have hGv : G *ᵥ s.v = s.x := by rw [hv, mulVec_mulVec, hGP, one_mulVec]
  have hxP : s.x ᵥ* toM s.P = s.v := by rw [hv, ← mulVec_transpose, hsym]
  have hd : s.den = 1 + s.x ⬝ᵥ s.v := by rw [den_eq, ← hv]
  have key : (1 : ℚ) - s.den⁻¹ * (1 + s.x ⬝ᵥ s.v) = 0 := by
    rw [← hd, inv_mul_cancel₀ hden, sub_self]
  rw [covariance_eq, add_mul, mul_sub, mul_sub, Matrix.mul_smul, Matrix.mul_smul, hGP,
    mul_vecMulVec, hGv, vecMulVec_mul, hxP, vecMulVec_mul_vecMulVec]
  ext i j
  simp only [Matrix.add_apply, Matrix.sub_apply, Matrix.smul_apply, vecMulVec_apply,
    Pi.smul_apply, smul_eq_mul]
  linear_combination (s.x i * s.v j) * key

/-- The covariance stays symmetric. -/
theorem covariance_symm {n : Nat} (s : Step n) (hsym : (toM s.P)ᵀ = toM s.P) :
    (toM s.covariance)ᵀ = toM s.covariance := by
  ext i j
  have h := congrFun (congrFun hsym i) j
  simp only [transpose_apply, of_apply] at h
  simp only [transpose_apply, of_apply, Step.covariance, Step.covarianceAt, h]
  ring

/-- The updated adjustment solves the updated normal equations. The target relative to the
    population forecast is `residual + xᵀθ`. -/
theorem adjustment_solves {n : Nat} (s : Step n) (G : Matrix (Fin n) (Fin n) ℚ)
    (hGP : G * toM s.P = 1) (hden : s.den ≠ 0) :
    (G + vecMulVec s.x s.x) *ᵥ s.adjustment = G *ᵥ s.θ + (s.residual + s.x ⬝ᵥ s.θ) • s.x := by
  have hv : s.v = toM s.P *ᵥ s.x := v_eq s
  have hGv : G *ᵥ s.v = s.x := by rw [hv, mulVec_mulVec, hGP, one_mulVec]
  have hd : s.den = 1 + s.x ⬝ᵥ s.v := by rw [den_eq, ← hv]
  have key : s.residual / s.den * (1 + s.x ⬝ᵥ s.v) = s.residual := by
    rw [← hd]; field_simp
  rw [adjustment_eq, add_mulVec, mulVec_add, mulVec_add, mulVec_smul, mulVec_smul, hGv,
    vecMulVec_mulVec, vecMulVec_mulVec]
  ext i
  simp only [Pi.add_apply, Pi.smul_apply, smul_eq_mul, MulOpposite.smul_eq_mul_unop,
    MulOpposite.unop_op]
  linear_combination (s.x i) * key

/-- Exact recursion over observations `(x, z)`, where `z` is the target minus the
    population forecast. -/
def stepWith {n : Nat} (P : Mat n) (θ : Vec n) (o : Vec n × ℚ) : Step n :=
  ⟨P, θ, o.1, o.2 - dot o.1 θ⟩

def runExact {n : Nat} : Mat n → Vec n → List (Vec n × ℚ) → Mat n × Vec n
  | P, θ, [] => (P, θ)
  | P, θ, o :: os => runExact (stepWith P θ o).covariance (stepWith P θ o).adjustment os

/-- Every step of the recursion has a nonzero denominator. -/
def Defined {n : Nat} : Mat n → Vec n → List (Vec n × ℚ) → Prop
  | _, _, [] => True
  | P, θ, o :: os => (stepWith P θ o).den ≠ 0 ∧
      Defined (stepWith P θ o).covariance (stepWith P θ o).adjustment os

/-- Without decay, the recursion reproduces the batch fit: the final covariance inverts the
    accumulated information and the final adjustment solves its normal equations. -/
theorem runExact_batch {n : Nat} :
    ∀ (os : List (Vec n × ℚ)) (P : Mat n) (θ : Vec n) (G : Matrix (Fin n) (Fin n) ℚ),
      G * toM P = 1 → (toM P)ᵀ = toM P → Defined P θ os →
      (G + (os.map fun o => vecMulVec o.1 o.1).sum) * toM (runExact P θ os).1 = 1 ∧
        (G + (os.map fun o => vecMulVec o.1 o.1).sum) *ᵥ (runExact P θ os).2 =
          G *ᵥ θ + (os.map fun o => o.2 • o.1).sum
  | [], P, θ, G, hGP, _, _ => by simp [runExact, hGP]
  | o :: os, P, θ, G, hGP, hsym, ⟨hden, hdef⟩ => by
    have h1 := covariance_inverse (stepWith P θ o) G hGP hsym hden
    have h2 := adjustment_solves (stepWith P θ o) G hGP hden
    have hs := covariance_symm (stepWith P θ o) hsym
    have ih := runExact_batch os _ _ _ h1 hs hdef
    have hz : (stepWith P θ o).residual + (stepWith P θ o).x ⬝ᵥ (stepWith P θ o).θ = o.2 := by
      simp only [stepWith, dot_eq]
      ring
    rw [h2, hz] at ih
    have hx : (stepWith P θ o).x = o.1 := rfl
    rw [hx] at ih
    simp only [runExact, List.map_cons, List.sum_cons]
    constructor
    · rw [← add_assoc]; exact ih.1
    · rw [← add_assoc, ih.2, add_assoc]
      rfl

private theorem passed {p : Prop} [Decidable p] {x : Unit}
    (h : (guard p : Option Unit) = some x) : p := by
  by_cases ok : p
  · exact ok
  · simp [guard, ok] at h

/-- A successful check bounds every returned entry against the exact step from the decoded
    starting state. -/
theorem check_sound {p : PersonalGlucose.Pending} {y : Float} {u : PersonalGlucose.State}
    {w : ℚ} (h : check p y u = some w) :
    ∃ (s : Step p.effects.size) (θ' : Vec p.effects.size) (P' : Mat p.effects.size),
      0 < s.den ∧
      (∀ i, gap (θ' i) (s.adjustment i) ≤ tolerance) ∧
      (∀ i j, gap (P' i j) (s.covariance i j) ≤ tolerance) ∧
      readVec u.adjustment p.effects.size = some θ' ∧
      readMat u.covariance p.effects.size = some P' := by
  simp only [check, bind, Option.bind_eq_some_iff, pure, Option.some.injEq] at h
  obtain ⟨P, hP, θ, hθ, x, hx, e, he, yy, hy, _, hden, θ', hθ', P', hP', _, hall, rfl⟩ := h
  have hv : (fun i => (Vector.ofFn (Step.v ⟨P, θ, x, yy - e⟩))[i]) =
      Step.v (⟨P, θ, x, yy - e⟩ : Step p.effects.size) := by
    funext i; simp
  have hden' := passed hden
  have hall' := passed hall
  rw [hv] at hden' hall'
  have mem : ∀ g ∈ ((List.finRange p.effects.size).map
      (fun i => gap (θ' i) ((⟨P, θ, x, yy - e⟩ : Step _).adjustment i)) ++
      (List.finRange p.effects.size).flatMap fun i => (List.finRange p.effects.size).map
        fun j => gap (P' i j) ((⟨P, θ, x, yy - e⟩ : Step _).covariance i j)),
      g ≤ tolerance := by
    intro g hg
    simpa using List.all_eq_true.mp hall' g hg
  refine ⟨⟨P, θ, x, yy - e⟩, θ', P', hden', fun i => ?_, fun i j => ?_, hθ', hP'⟩
  · exact mem _ (List.mem_append_left _ (List.mem_map.mpr ⟨i, List.mem_finRange i, rfl⟩))
  · exact mem _ (List.mem_append_right _ (List.mem_flatMap.mpr
      ⟨i, List.mem_finRange i, List.mem_map.mpr ⟨j, List.mem_finRange j, rfl⟩⟩))

end NutriForm.Validation.GlucoseUpdate
