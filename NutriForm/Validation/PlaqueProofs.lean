module
public import NutriForm.Validation.Plaque
import Mathlib.Algebra.Order.Field.Rat
import Mathlib.Tactic.Ring

public section

namespace NutriForm.Insulin.Plaque

theorem clampPav_bounds (pav : Rat) : 0 ≤ clampPav pav ∧ clampPav pav ≤ 100 := by
  unfold clampPav
  exact ⟨le_min (by decide) (le_max_left _ _), min_le_left _ _⟩

theorem advance_valid (p : Params) (state : State) (step : Step)
    (hpav : 0 ≤ state.ldlMgDlYears) (hyears : 0 ≤ state.years)
    (hduration : 0 ≤ step.years) (hldl : 0 ≤ step.ldlMgDl) :
    (advance p state step).valid = true := by
  have bounds := clampPav_bounds (state.pav + p.change step)
  have he : 0 ≤ step.exposure := mul_nonneg hduration hldl
  simp [advance, State.valid, bounds.1, bounds.2, add_nonneg hpav he,
    add_nonneg hyears hduration]

theorem trajectory_exposure (p : Params) (state : State) (steps : List Step) :
    (steps.foldl (advance p) state).ldlMgDlYears =
      state.ldlMgDlYears + (steps.map Step.exposure).sum := by
  induction steps generalizing state with
  | nil => simp
  | cons step rest ih =>
    simp [List.foldl_cons, ih, advance, add_assoc]

theorem change_contrast (p : Params) (years comparatorLdl activeLdl : Rat) :
    p.change ⟨years, activeLdl⟩ - p.change ⟨years, comparatorLdl⟩ =
      contrast p.depositionPpPerMgDlYear years comparatorLdl activeLdl := by
  simp only [Params.change, Step.exposure, contrast]
  ring

end NutriForm.Insulin.Plaque

namespace NutriForm.Validation.Plaque

theorem suite_valid : suite.valid = true := by decide +kernel

theorem positive_fitted_slope : 0 < slope := by decide +kernel

theorem held_out_both_direction_correct :
    suite.test.all (fun r => r.predicted < 0 && r.observed < 0) = true := by
  decide +kernel

theorem held_out_both_underestimate_regression :
    suite.test.all (fun r => r.observed < r.predicted) = true := by
  decide +kernel

theorem decreasing_ldl_scenario_decreases_pav :
    (forecast 40 1 [⟨1, 25⟩]).any (fun low =>
      (forecast 40 1 [⟨1, 75⟩]).any (fun high =>
        low.pav < high.pav && low.ldlMgDlYears < high.ldlMgDlYears)) = true := by
  decide +kernel

theorem rejects_negative_ldl : forecast 40 1 [⟨1, -1⟩] = none := by decide +kernel

end NutriForm.Validation.Plaque
