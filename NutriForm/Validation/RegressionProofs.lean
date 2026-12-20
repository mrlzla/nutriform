module
public import NutriForm.Validation.RegressionCheck
public import NutriForm.Validation.RegressionOptimality
import Mathlib.Tactic.NormNum

public section
namespace NutriForm.Validation.Regression

/-- The witness minimizes the real squared-error objective uniquely.
    The actual numerical coefficients have individually bounded errors. -/
def accurate {m n : Nat} (x : Mat m n) (y : Vec m) (b : Vec n) (c : Certificate n) : Prop :=
  (∀ a : Fin n → ℝ,
    loss x y (fun i => (c.optimum i : ℝ)) ≤ loss x y a ∧
    (loss x y (fun i => (c.optimum i : ℝ)) = loss x y a →
      a = fun i => (c.optimum i : ℝ))) ∧
  ∀ i, |(b i : ℝ) - (c.optimum i : ℝ)| ≤ (c.units i : ℝ)/1000000000000000000 ∧
    (c.units i : ℝ)/1000000000000000000 ≤ 1/100000000

theorem passed {p : Prop} [Decidable p] {x : Unit}
    (h : (guard p : Option Unit) = some x) : p := by
  by_cases ok : p
  · exact ok
  · simp [guard,ok] at h

private theorem lift_le {a b : ℚ} (h : a ≤ b) : (a : ℝ) ≤ (b : ℝ) := by
  exact_mod_cast h

theorem certifySystem_sound {n : Nat} {g : Mat n n} {r b : Vec n} {c : Certificate n}
    (h : certifySystem g r b = some c) :
    (∃ w, inverse g w) ∧ system g r c.optimum ∧
    ∀ i, |(b i : ℝ) - (c.optimum i : ℝ)| ≤ (c.units i : ℝ)/1000000000000000000 ∧
      (c.units i : ℝ)/1000000000000000000 ≤ 1/100000000 := by
  simp only [certifySystem, bind, Option.bind_eq_some_iff, pure, Option.some.injEq] at h
  obtain ⟨w,_,_,inv,_,sol,_,err,rfl⟩ := h
  refine ⟨⟨w,?_⟩,?_,?_⟩
  · simpa only [view_eq] using passed inv
  · simpa only [view_eq] using passed sol
  intro i
  have bounds := passed err i
  change -bound _ ≤ _ ∧ _ ≤ bound _ ∧ bound _ ≤ tolerance at bounds
  have castBounds := And.intro (And.intro (lift_le bounds.1) (lift_le bounds.2.1)) (lift_le bounds.2.2)
  unfold bound tolerance at castBounds
  rw [abs_le]
  push_cast at castBounds
  exact castBounds

theorem certify_sound {m n : Nat} {x : Mat m n} {y : Vec m} {b : Vec n}
    {c : Certificate n} (h : certify x y b = some c) : accurate x y b c := by
  simp only [certify,bind,Option.bind_eq_some_iff] at h
  obtain ⟨_,_,hc⟩ := h
  obtain ⟨⟨w,hw⟩,hs,he⟩ := certifySystem_sound hc
  exact ⟨optimal hs hw,he⟩

/-- This covers the actual array inputs and every output coefficient.
    Even a faulty witness generator cannot bypass the acceptance checks. -/
theorem verify_sound {xs : Array (Array Float)} {y b : Array Float} {c : Certificate b.size}
    (h : verify xs y b = some c) :
    ∃ p, faithful xs y b p ∧ accurate p.design p.response p.candidate c := by
  simp only [verify, readProblem, bind, Option.bind_eq_some_iff, pure, Option.some.injEq] at h
  obtain ⟨p,⟨_,hf,rfl⟩,hc⟩ := h
  exact ⟨_,passed hf,certify_sound hc⟩

theorem verifiedOLS_sound {xs : Array (Array Float)} {y b : Array Float}
    (h : verifiedOLS xs y = some b) :
    NutriForm.Statistics.leastSquares xs y = some b ∧
    ∃ p c, faithful xs y b p ∧ accurate p.design p.response p.candidate c := by
  simp only [verifiedOLS, bind, Option.bind_eq_some_iff, pure, Option.some.injEq] at h
  obtain ⟨_,qr,c,checked,rfl⟩ := h
  obtain ⟨p,hp,ha⟩ := verify_sound checked
  exact ⟨qr,p,c,hp,ha⟩

end NutriForm.Validation.Regression
