module
public import NutriForm.Validation.RidgeCheck
public import NutriForm.Validation.RidgeOptimality
public import NutriForm.Validation.RegressionProofs
public import NutriForm.Validation.MealHistory

public section
namespace NutriForm.Validation.Regression

def ridgeAccurate (xs : Array (Array Float)) (y weights : Array Float)
    (ridge : Float) (b : Array Float) (c : Certificate b.size) : Prop :=
  ∃ (p : Problem xs.size b.size) (w : Vec xs.size) (q : Rat),
    faithful xs y b p ∧ represents weights w ∧ Sensitivity.binary64 ridge = some q ∧
    ridgeInputs p.design w q ∧
    (∀ a : Fin b.size → ℝ,
      ridgeLoss p.design p.response w q (fun i => (c.optimum i : ℝ)) ≤
        ridgeLoss p.design p.response w q a ∧
      (ridgeLoss p.design p.response w q (fun i => (c.optimum i : ℝ)) =
        ridgeLoss p.design p.response w q a → a = fun i => (c.optimum i : ℝ))) ∧
    ∀ i, |(p.candidate i : ℝ) - (c.optimum i : ℝ)| ≤ (c.units i : ℝ)/1000000000000000000 ∧
      (c.units i : ℝ)/1000000000000000000 ≤ 1/100000000

theorem verifyRidge_sound {xs y weights ridge b c}
    (h : verifyRidge xs y weights ridge b = some c) :
    ridgeAccurate xs y weights ridge b c := by
  simp only [verifyRidge, readProblem, bind, Option.bind_eq_some_iff, pure, Option.some.injEq] at h
  obtain ⟨_,⟨_,hf,rfl⟩,q,hq,_,hw,_,hi,hc⟩ := h
  obtain ⟨⟨inv,hInv⟩,systemEq,errors⟩ := certifySystem_sound hc
  have data := passed hi
  exact ⟨_,_,q,passed hf,passed hw,hq,data,
    ridgeOptimal systemEq hInv data.2.2.2.1 data.2.2.1,errors⟩

end NutriForm.Validation.Regression
namespace NutriForm.Validation.MealHistory

/-- At the outer population fit, the numerical solver, normalized weights
    and data exclusion all belong to the same regression problem. -/
theorem certifiedFit_sound {src excluded result}
    (h : certifiedFit src excluded = some result) :
    fit src excluded = some result.coefficients ∧
    ∃ rows, trainingRows src excluded = some rows ∧
      Regression.ridgeAccurate (rows.map (·.x)) (rows.map (·.y)) (normalizedWeights rows)
        10 result.coefficients result.certificate := by
  simp only [certifiedFit,bind,Option.bind_eq_some_iff,pure,Option.some.injEq] at h
  obtain ⟨rows,hr,b,hb,cert,hc,rfl⟩ := h
  refine ⟨?_,rows,hr,Regression.verifyRidge_sound hc⟩
  simp only [fit,bind,Option.bind_eq_some_iff]
  exact ⟨rows,hr,hb⟩

end NutriForm.Validation.MealHistory
