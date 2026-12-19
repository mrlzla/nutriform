module

public import NutriForm.Validation.Protein
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.Ring

public section

namespace NutriForm.Protein

theorem step_exists {state : State} {flows : Flows}
    (h : state.Valid ∧ flows.Valid state) :
    ∃ next, step state flows = some next := by
  simp [step, h]

theorem step_conserves {state next : State} {flows : Flows} (h : step state flows = some next) :
    next.total = state.total + flows.intake := by
  unfold step at h
  split at h
  · cases h
    simp only [State.total]
    ring
  · contradiction

theorem step_body_balance {state next : State} {flows : Flows}
    (h : step state flows = some next) :
    next.body - state.body = flows.absorbed - flows.excretion := by
  unfold step at h
  split at h
  · cases h
    simp only [State.body]
    ring
  · contradiction

theorem step_valid {state next : State} {flows : Flows} (h : step state flows = some next) :
    next.Valid := by
  unfold step at h
  split at h
  · rename_i valid
    cases h
    obtain ⟨⟨_, _, _, fecal, excreted⟩,
      ⟨⟨_, _, unabsorbed, _, synthesis, excretion⟩, gut, tissue, freeAmino⟩⟩ := valid
    unfold State.Valid
    constructor
    · exact sub_nonneg.mpr gut
    constructor
    · exact sub_nonneg.mpr freeAmino
    constructor
    · exact add_nonneg (sub_nonneg.mpr tissue) synthesis
    constructor
    · exact add_nonneg fecal unabsorbed
    · exact add_nonneg excreted excretion
  · contradiction

theorem mealFSR_acceptance (grams : Rat) :
    (mealFSR grams).isSome = true ↔ 0 ≤ grams ∧ grams ≤ 40 := by
  by_cases h : 0 ≤ grams ∧ grams ≤ 40 <;> simp [mealFSR, h]

theorem mealFSR_calibration : mealFSR 0 = some calibrationZero ∧
    mealFSR 20 = some calibrationTwenty ∧ mealFSR 40 = some calibrationForty := by
  decide +kernel

theorem dailyMealFSR_equal_servings : dailyMealFSR 80 4 = mealFSR 20 := by
  decide +kernel

/-- An ingested amount available to the gut cannot be spent twice. -/
theorem step_rejects_double_spend :
    step ⟨0, 0, 0, 0, 0⟩ ⟨1, 1, 1, 0, 0, 0⟩ = none := by
  decide +kernel

theorem stepFractions_example :
    stepFractions ⟨0, 0, 0, 0, 0⟩ 25 ⟨1/2, 3/4, 0, 1/2, 1/2⟩ =
      some ⟨2, 3/8, 3/4, 1/2, 3/8⟩ := by
  decide +kernel

end NutriForm.Protein

namespace NutriForm.Validation.Protein

theorem transfer_rows : suite.test.length = 2 ∧ contrastSuite.test.length = 1 ∧
    Benchmark.studies suite.test = [testStudy] ∧
    Benchmark.studies suite.train = [trainingStudy] ∧ testStudy ≠ trainingStudy := by
  decide +kernel

theorem suites_valid : suites.all Benchmark.Suite.valid = true := by
  decide +kernel

theorem absolute_holdout_scores :
    (Benchmark.score suite.test).map (fun scores => (scores.baseline, scores.model)) =
      some (1/200, 341/40000) := by
  decide +kernel

theorem contrast_holdout_scores :
    (Benchmark.score contrastSuite.test).map (fun scores => (scores.baseline, scores.model)) =
      some (1/100, 713/100000) := by
  decide +kernel

theorem nitrogen_balance_domain_edges :
    (NutriForm.Protein.dailyNitrogenBalance (84/160)).isSome = true ∧
    (NutriForm.Protein.dailyNitrogenBalance (171/160)).isSome = true ∧
    NutriForm.Protein.dailyNitrogenBalance (83/160) = none ∧
    NutriForm.Protein.dailyNitrogenBalance (172/160) = none := by
  decide +kernel

theorem nitrogen_balance_holdout_scores :
    (Benchmark.score nitrogenBalanceSuite.test).map
      (fun scores => (scores.nStudies, scores.baseline, scores.model)) =
      some (2, 59/40, 95049689/5642360) := by
  decide +kernel

end NutriForm.Validation.Protein
