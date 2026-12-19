module
public import NutriForm.Validation.DoseResponse
public import NutriForm.Insulin.IntegrationProofs
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.NormNum

public section
namespace NutriForm.Insulin.DoseResponse

theorem absorbed_bounds (g f : Rat) :
    0 ≤ absorbedFructose g f ∧ absorbedFructose g f ≤ max 0 f := by
  unfold absorbedFructose Dynamics.bounded
  exact ⟨le_min (le_max_left ..) (le_max_left ..), min_le_left ..⟩

theorem no_fructose (g : Rat) : absorbedFructose g 0 = 0 := by
  have h := absorbed_bounds g 0
  simp at h
  exact le_antisymm h.2 h.1

theorem availableMeal_le (a : Integration.Meal) (hg : 0 ≤ a.grams)
    (hf : 0 ≤ a.food.fructoseShare) : (availableMeal a).grams ≤ a.grams := by
  have h := (absorbed_bounds (a.grams - a.grams * a.food.fructoseShare)
    (a.grams * a.food.fructoseShare)).2
  rw [max_eq_right (mul_nonneg hg hf)] at h
  simp only [availableMeal]
  linarith

theorem step_balance {p : Dynamics.Settings} {m : Integration.Model} {u : Dynamics.Input}
    {t out : Trajectory} {a : Integration.Meal} (h : step p m u t a = some out) :
    out.body.valid p ∧ t.unabsorbed ≤ out.unabsorbed ∧
    out.body.total + out.unabsorbed = t.body.total + t.unabsorbed + u.net + 4*a.grams := by
  unfold step at h
  simp only [Option.bind_eq_bind, Option.bind_eq_some_iff] at h
  obtain ⟨_, hv, b, hb, hr⟩ := h
  simp [guard] at hv
  injection hr with heq
  subst out
  have hBalance := Integration.step_balance hb
  refine ⟨hBalance.1, ?_, ?_⟩
  · have hLe : (if m.tracer = true then availableMeal a else a).grams ≤ a.grams := by
      split
      · exact availableMeal_le a hv.1 hv.2.1
      · exact le_rfl
    simp only
    linarith
  · simp only
    linarith [hBalance.2]

theorem calibrated_fructose_anchors :
    absorbedFructose 0 15 = 135/10 ∧ absorbedFructose 0 25 = 20 ∧
    absorbedFructose 0 (75/2) = 2745/100 ∧ absorbedFructose 0 50 = 342/10 ∧
    absorbedFructose (25/2) 50 = 386/10 ∧ absorbedFructose 25 50 = 435/10 ∧
    absorbedFructose 50 50 = 50 := by
  norm_num [absorbedFructose, pureAbsorbed, rescue, ramp, Dynamics.bounded, min_def, max_def]

end NutriForm.Insulin.DoseResponse

namespace NutriForm.Validation.DoseResponse
open HFCSInteraction NutriForm.Insulin.DoseResponse

theorem calibrated_glucose_anchors :
    glucoseShape 10 + leanWater = lean10 ∧ glucoseShape 25 + leanWater = lean25 ∧
    glucoseShape 75 + leanWater = lean75 := by
  norm_num [glucoseShape, interpolate, leanWater, lean10, lean25, lean75, ramp, Insulin.Dynamics.bounded, min_def, max_def]

theorem yau_anchors :
    predict 0 0 = yau.water ∧ predict 36 0 = yau.glucose ∧
    predict 0 36 = yau.fructose ∧ predict 18 18 = yau.freeMixture := by
  norm_num [predict, predictWith, predictFrom, predictUsing, predictCurve, glucoseRelative, glucoseShape, interpolate, leanWater, lean10, lean25, lean75,
    yau, mixedDose, pureDose, absorbedFructose, pureAbsorbed, rescue, ramp,
    Insulin.Dynamics.bounded, min_def, max_def]

end NutriForm.Validation.DoseResponse
