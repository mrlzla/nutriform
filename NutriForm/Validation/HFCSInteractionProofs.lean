module
public import NutriForm.Validation.HFCSInteraction
import Mathlib.Tactic.Positivity
import Mathlib.Tactic.Ring

public section
namespace NutriForm.Validation.HFCSInteraction

theorem interactionReplay :
    (fitInteraction yau).predict 0 0 = yau.water ∧
    (fitInteraction yau).predict pureDose 0 = yau.glucose ∧
    (fitInteraction yau).predict 0 pureDose = yau.fructose ∧
    (fitInteraction yau).predict mixedDose mixedDose = yau.freeMixture := by
  decide +kernel

theorem additiveMixed : (fitAdditive yau).predict mixedDose mixedDose = 5227/100 := by
  decide +kernel

theorem doseLinearReplay :
    (fitInteraction yau).predictDoseLinear 0 0 = yau.water ∧
    (fitInteraction yau).predictDoseLinear pureDose 0 = yau.glucose ∧
    (fitInteraction yau).predictDoseLinear 0 pureDose = yau.fructose ∧
    (fitInteraction yau).predictDoseLinear mixedDose mixedDose = yau.freeMixture := by
  decide +kernel

def additiveSSE (y : TrainingMeans) (m : Model) : Rat :=
  (m.predictAdditive 0 0 - y.water)^2 +
  (m.predictAdditive pureDose 0 - y.glucose)^2 +
  (m.predictAdditive 0 pureDose - y.fructose)^2 +
  (m.predictAdditive mixedDose mixedDose - y.freeMixture)^2

theorem additiveLeastSquares (m : Model) :
    additiveSSE yau (fitAdditiveLeastSquares yau) ≤ additiveSSE yau m := by
  let best := fitAdditiveLeastSquares yau
  have gap : additiveSSE yau m - additiveSSE yau best =
      (m.predictAdditive 0 0 - best.predictAdditive 0 0)^2 +
      (m.predictAdditive pureDose 0 - best.predictAdditive pureDose 0)^2 +
      (m.predictAdditive 0 pureDose - best.predictAdditive 0 pureDose)^2 +
      (m.predictAdditive mixedDose mixedDose - best.predictAdditive mixedDose mixedDose)^2 := by
    unfold additiveSSE best fitAdditiveLeastSquares fitAdditive yau
      Model.predict Model.predictAdditive mixedDose pureDose
    ring
  apply sub_nonneg.mp
  rw [gap]
  positivity

theorem crossDifference (m : Model) (g f : Rat) :
    m.predict g f - m.predict g 0 - m.predict 0 f + m.predict 0 0 =
      m.interaction * g * f := by
  unfold Model.predict Model.predictAdditive
  ring

/-- A separable correction can also match all four fitted means. The training
design leaves each sugar's pure response at the half dose unmeasured. -/
theorem separableReplay :
    ∃ (glucoseEffect fructoseEffect : Rat → Rat),
      glucoseEffect 0 = 0 ∧ fructoseEffect 0 = 0 ∧
      yau.water + glucoseEffect pureDose = yau.glucose ∧
      yau.water + fructoseEffect pureDose = yau.fructose ∧
      yau.water + glucoseEffect mixedDose + fructoseEffect mixedDose = yau.freeMixture := by
  let additive := fitAdditive yau
  let residual := yau.freeMixture - additive.predict mixedDose mixedDose
  refine ⟨fun g => additive.glucoseSlope * g + residual * g * (pureDose - g) /
      (mixedDose * mixedDose), fun f => additive.fructoseSlope * f, ?_⟩
  decide +kernel

theorem separateDifference (m : Model) (g f : Rat) :
    m.predictSeparate g f - m.predict g f =
      m.interaction / 2 * (g+f) * (pureDose - (g+f)) := by
  unfold Model.predictSeparate Model.predict
  ring

theorem separateNoInteraction (m : Model) (g f : Rat) :
    m.predictSeparate g f - m.predictSeparate g 0 -
      m.predictSeparate 0 f + m.predictSeparate 0 0 = 0 := by
  unfold Model.predictSeparate Model.predictAdditive
  ring

theorem separateHoldouts :
    let m := fitInteraction yau
    let a := fitAdditiveLeastSquares yau
    let err := fun (h : Holdout) => h.absoluteError (m.predictSeparate h.glucoseGrams h.fructoseGrams)
    let p := patterson (55/100)
    p.error m < err p ∧ err p < p.error a ∧ err le < le.error a ∧
      err p + err le < p.error m + le.error m := by decide +kernel

theorem digitizedAreas :
    (patterson (55/100)).observed = 8595/100 ∧
    le.observed = (1299/1) / (180156/10000) := by
  decide +kernel

theorem independentHoldoutErrors :
    let p := patterson (55/100)
    let bilinear := fitInteraction yau
    let additive := fitAdditive yau
    let leastSquares := fitAdditiveLeastSquares yau
    p.error bilinear < p.error leastSquares ∧
    p.absoluteError (bilinear.predictDoseLinear p.glucoseGrams p.fructoseGrams) <
      p.error leastSquares ∧
    p.error leastSquares < p.error additive ∧
    le.error additive < le.error leastSquares ∧
    le.error leastSquares < le.error bilinear ∧
    le.error leastSquares <
      le.absoluteError (bilinear.predictDoseLinear le.glucoseGrams le.fructoseGrams) := by
  decide +kernel

theorem pattersonCompositionSensitivity :
    ∀ share ∈ ([42/100, 55/100, 60/100] : List Rat),
      let p := patterson share
      let bilinear := fitInteraction yau
      let leastSquares := fitAdditiveLeastSquares yau
      p.error bilinear < p.error leastSquares ∧
      p.absoluteError (bilinear.predictDoseLinear p.glucoseGrams p.fructoseGrams) <
        p.error leastSquares ∧
      p.error leastSquares < p.error (fitAdditive yau) := by
  intro share h
  simp only [List.mem_cons, List.not_mem_nil, or_false] at h
  rcases h with rfl | rfl | rfl <;> decide +kernel

end NutriForm.Validation.HFCSInteraction
