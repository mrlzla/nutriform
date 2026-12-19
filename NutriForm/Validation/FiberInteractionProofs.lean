module
public import NutriForm.Validation.FiberInteraction
public import Mathlib

@[expose] public section
namespace NutriForm.Validation.FiberInteraction

/-- A single matched-carb contrast can fit any interaction weight. -/
theorem anchor_invariant (endpoint : Endpoint) (doseWeight : Rat) :
    training.forecast endpoint doseWeight = training.glucose.contrast endpoint := by
  cases endpoint <;> simp [JuiceStudy.forecast, predict, training, Glucose.contrast,
    Insulin.Matrix.trainPomace]

/-- An independent replication at the anchor dose cannot separate the models. -/
theorem guzman_same_dose (endpoint : Endpoint) (doseWeight : Rat) :
    guzmanHoldout.forecast endpoint doseWeight = training.glucose.contrast endpoint := by
  rw [← anchor_invariant endpoint doseWeight]
  rfl

/-- The modeled treatment contrast vanishes when there is no added fiber. -/
theorem zero_fiber (endpoint : Endpoint) (doseWeight carbGrams : Rat) :
    predict endpoint doseWeight carbGrams 0 = 0 := by
  simp [predict]

/-- The slope in carbohydrate is proportional to the interaction weight and
fiber dose. Subtracting predictions gives the within-cohort contrast of contrasts
that a factorial dose experiment would measure. -/
theorem dose_difference (endpoint : Endpoint) (doseWeight high low fiber : Rat) :
    predict endpoint doseWeight high fiber - predict endpoint doseWeight low fiber =
      training.glucose.contrast endpoint * (fiber / training.addedPomaceFiberGrams) *
        (doseWeight * (high - low) / training.availableCarbGrams) := by
  unfold predict
  ring

theorem forecast_interpolation (endpoint : Endpoint) (doseWeight carb fiber : Rat) :
    predict endpoint doseWeight carb fiber =
      (1 - doseWeight) * predict endpoint 0 carb fiber +
        doseWeight * predict endpoint 1 carb fiber := by
  unfold predict
  ring

/-- The two model forecasts bound every constrained mixture. -/
theorem forecast_bounds (endpoint : Endpoint) (doseWeight carb fiber : Rat)
    (h₀ : 0 ≤ doseWeight) (h₁ : doseWeight ≤ 1) :
    let additive := predict endpoint 0 carb fiber
    let proportional := predict endpoint 1 carb fiber
    min additive proportional ≤ predict endpoint doseWeight carb fiber ∧
      predict endpoint doseWeight carb fiber ≤ max additive proportional := by
  dsimp only
  rw [forecast_interpolation endpoint doseWeight carb fiber]
  let a := predict endpoint 0 carb fiber
  let p := predict endpoint 1 carb fiber
  have h : 0 ≤ 1 - doseWeight := sub_nonneg.mpr h₁
  have ha := mul_le_mul_of_nonneg_left (min_le_left a p) h
  have hp := mul_le_mul_of_nonneg_left (min_le_right a p) h₀
  have ka := mul_le_mul_of_nonneg_left (le_max_left a p) h
  have kp := mul_le_mul_of_nonneg_left (le_max_right a p) h₀
  change min a p ≤ (1 - doseWeight) * a + doseWeight * p ∧
    (1 - doseWeight) * a + doseWeight * p ≤ max a p
  constructor <;> nlinarith only [ha, hp, ka, kp]

-- The proportional peak alternative reproduces the Matrix first-bin model
-- at the two scored doses for the calibrated 5 g formulation.
example : training.forecast .peak 1 = Insulin.Matrix.trainPomace.predict Insulin.Matrix.absorb := by
  decide +kernel

example : huangHoldout.forecast .peak 1 =
    Insulin.Matrix.huangHoldout.predict Insulin.Matrix.absorb := by
  decide +kernel

example : guzmanHoldout.glucose.contrast .peak = -8 ∧
    huangHoldout.glucose.contrast .peak = -(315273/25000) ∧
    huangHoldout.glucose.contrast .area2h = -(315273/500) := by
  decide +kernel

example : mae [] .peak (fun _ => 0) = none := by decide +kernel

example : mae juiceHoldouts .peak (fun _ => 0) = some (515273/50000) ∧
    mae juiceHoldouts .peak (fun r => r.forecast .peak 0) = some (115273/50000) ∧
    mae juiceHoldouts .peak (fun r => r.forecast .peak 1) = some (11222689/9650000) := by
  decide +kernel

example : mae juiceHoldouts .area2h (fun _ => 0) = some (356273/1000) ∧
    mae juiceHoldouts .area2h (fun r => r.forecast .area2h 0) = some (274273/1000) ∧
    mae juiceHoldouts .area2h (fun r => r.forecast .area2h 1) = some (50607189/193000) := by
  decide +kernel

example : chenLow.contrast = -(45/10) ∧ chenHigh.contrast = -(93/10) ∧
    chenLow.forecasts = [-(459/100), -(70227/48250), -(804627/48250)] ∧
    chenHigh.forecasts = [-(1233/125), -(377298/120625), -(4322898/120625)] := by
  decide +kernel

end NutriForm.Validation.FiberInteraction
