module
public import NutriForm.Hall
public import Mathlib.Tactic.Linarith

@[expose] public section

namespace NutriForm.Hall

/-- A hypothetical absolute discrepancy between the reported and underlying arm-mean rates. -/
def WithinAbsoluteError (arm : Arm) (error trueLoss : Rat) : Prop :=
  |trueLoss - arm.reportedLossGramsPerDay| ≤ error

theorem necessity_refuted_of_witness {arms : List Arm} {loss : Arm → Rat} {arm : Arm}
    (member : arm ∈ arms) (reduced : arm.controlledEnergyReduction)
    (positive : 0 < loss arm) (unrestricted : ¬ arm.carbohydrateRestricted) :
    ¬ Necessity arms loss :=
  fun necessary => unrestricted (necessary arm member reduced positive)

theorem Arm.isEmpiricalCounterexample_correct (arm : Arm) :
    arm.isEmpiricalCounterexample = true ↔
      arm.controlledEnergyReduction ∧ 0 < arm.reportedLossGramsPerDay ∧
        ¬ arm.carbohydrateRestricted := by
  simp [isEmpiricalCounterexample, controlledEnergyReduction, carbohydrateRestricted, not_lt,
    and_assoc]

theorem empirical_necessity_refuted {arms : List Arm} {arm : Arm}
    (member : arm ∈ arms) (witness : arm.isEmpiricalCounterexample = true) :
    ¬ EmpiricalNecessity arms := by
  obtain ⟨reduced, positive, unrestricted⟩ := arm.isEmpiricalCounterexample_correct.mp witness
  exact necessity_refuted_of_witness member reduced positive unrestricted

theorem no_loss_within_negative_error {arm : Arm} {error trueLoss : Rat}
    (negative : error < 0) : ¬ WithinAbsoluteError arm error trueLoss := by
  intro bounded
  exact (not_le_of_gt negative) ((abs_nonneg _).trans bounded)

theorem Arm.guaranteesPositiveLoss_correct (arm : Arm) (error : Rat) :
    arm.guaranteesPositiveLoss error = true ↔
      0 ≤ error ∧ ∀ x, WithinAbsoluteError arm error x → 0 < x := by
  have lowerEndpoint : 0 ≤ error →
      WithinAbsoluteError arm error (arm.reportedLossGramsPerDay - error) := by
    intro valid
    unfold WithinAbsoluteError
    rw [abs_le]
    constructor <;> linarith
  simp only [guaranteesPositiveLoss, decide_eq_true_eq]
  constructor
  · rintro ⟨valid, below⟩
    refine ⟨valid, fun x bounded => ?_⟩
    rw [WithinAbsoluteError, abs_le] at bounded
    linarith [bounded.1]
  · rintro ⟨valid, positive⟩
    exact ⟨valid, sub_pos.mp (positive _ (lowerEndpoint valid))⟩

theorem true_necessity_refuted {arms : List Arm} {arm : Arm} {loss : Arm → Rat}
    {error : Rat} (member : arm ∈ arms) (witness : arm.isEmpiricalCounterexample = true)
    (guaranteed : arm.guaranteesPositiveLoss error = true)
    (bounded : WithinAbsoluteError arm error (loss arm)) :
    ¬ Necessity arms loss := by
  obtain ⟨reduced, _, unrestricted⟩ := arm.isEmpiricalCounterexample_correct.mp witness
  have positive := ((arm.guaranteesPositiveLoss_correct error).mp guaranteed).2 _ bounded
  exact necessity_refuted_of_witness member reduced positive unrestricted

theorem hall2015_empirical_necessity_refuted_in {arms : List Arm}
    (member : hall2015ReducedFat ∈ arms) : ¬ EmpiricalNecessity arms :=
  empirical_necessity_refuted member (by decide +kernel)

theorem hall2015_empirical_necessity_refuted : ¬ EmpiricalNecessity hall2015Arms :=
  hall2015_empirical_necessity_refuted_in (by simp [hall2015Arms])

theorem hall2015_steady_threshold (error : Rat) :
    (0 ≤ error ∧ ∀ x, WithinAbsoluteError hall2015ReducedFatSteady error x → 0 < x) ↔
      0 ≤ error ∧ error < 89 := by
  rw [← Arm.guaranteesPositiveLoss_correct]
  exact ⟨of_decide_eq_true, decide_eq_true⟩

theorem hall2015_six_day_threshold (error : Rat) :
    (0 ≤ error ∧ ∀ x, WithinAbsoluteError hall2015ReducedFat error x → 0 < x) ↔
      0 ≤ error ∧ error < 463 / 6 := by
  rw [← Arm.guaranteesPositiveLoss_correct]
  exact ⟨of_decide_eq_true, decide_eq_true⟩

theorem hall2015_true_necessity_refuted_in {arms : List Arm} {loss : Arm → Rat}
    {error : Rat} (member : hall2015ReducedFat ∈ arms) (valid : 0 ≤ error)
    (below : error < 463 / 6) (bounded : WithinAbsoluteError hall2015ReducedFat error
      (loss hall2015ReducedFat)) :
    ¬ Necessity arms loss :=
  true_necessity_refuted member (by decide +kernel) (decide_eq_true ⟨valid, below⟩) bounded

/-- The change is intervention minus baseline, in carbohydrate grams per day. -/
def WithinCarbohydrateError (arm : Arm) (error trueChange : Rat) : Prop :=
  |trueChange - (arm.interventionCarbGramsPerDay - arm.baselineCarbGramsPerDay)| ≤ error

theorem hall2015_carbohydrate_threshold (error : Rat) :
    (0 ≤ error ∧ ∀ change, WithinCarbohydrateError hall2015ReducedFat error change → 0 ≤ change) ↔
      0 ≤ error ∧ error ≤ 2 := by
  have changeExact :
      hall2015ReducedFat.interventionCarbGramsPerDay -
        hall2015ReducedFat.baselineCarbGramsPerDay = 2 := by decide +kernel
  simp only [WithinCarbohydrateError, changeExact, abs_le]
  constructor
  · rintro ⟨valid, guarantee⟩
    have lowerEndpoint := guarantee (2 - error) (by constructor <;> linarith)
    exact ⟨valid, by linarith⟩
  · rintro ⟨valid, below⟩
    exact ⟨valid, fun _ bounded => by linarith [bounded.1]⟩

theorem hall2015_true_counterexample_with_carbohydrate_error
    {lossError carbError trueLoss trueCarbChange : Rat}
    (lossErrorValid : 0 ≤ lossError) (lossErrorBelow : lossError < 463 / 6)
    (carbErrorValid : 0 ≤ carbError) (carbErrorBelow : carbError ≤ 2)
    (lossBounded : WithinAbsoluteError hall2015ReducedFat lossError trueLoss)
    (carbBounded : WithinCarbohydrateError hall2015ReducedFat carbError trueCarbChange) :
    0 < trueLoss ∧ 0 ≤ trueCarbChange :=
  ⟨((hall2015_six_day_threshold lossError).mpr ⟨lossErrorValid, lossErrorBelow⟩).2 _ lossBounded,
    ((hall2015_carbohydrate_threshold carbError).mpr ⟨carbErrorValid, carbErrorBelow⟩).2 _
      carbBounded⟩

example : hall2015ReducedFat.isEmpiricalCounterexample = true := by decide +kernel
example : hall2015ReducedCarbohydrate.isEmpiricalCounterexample = false := by decide +kernel
example : hall2015ReducedFatSteady.isEmpiricalCounterexample = true := by decide +kernel
example : hall2015ReducedFat.guaranteesPositiveLoss (-1) = false := by decide +kernel
example : hall2015ReducedFat.guaranteesPositiveLoss 0 = true := by decide +kernel
example : hall2015ReducedFat.guaranteesPositiveLoss 77 = true := by decide +kernel
example : hall2015ReducedFat.guaranteesPositiveLoss (463 / 6) = false := by decide +kernel
example : hall2015ReducedFatSteady.guaranteesPositiveLoss 88 = true := by decide +kernel
example : hall2015ReducedFatSteady.guaranteesPositiveLoss 89 = false := by decide +kernel

end NutriForm.Hall
