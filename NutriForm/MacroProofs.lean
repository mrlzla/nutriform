module
public import NutriForm.Macros
import Mathlib.Tactic.Linarith

@[expose] public section

namespace NutriForm.Macros

/-- Energy conservation in terms of signed changes in protein and carbohydrate
  and the amount of fat removed. -/
theorem isocaloric_iff_substitution (before after : Intake) :
    Isocaloric before after ↔
      4 * (after.protein - before.protein) + 4 * (after.carbohydrate - before.carbohydrate) =
        9 * (before.fat - after.fat) := by
  unfold Isocaloric Intake.energy
  constructor <;> intro h <;> linarith

theorem fat_reduction_requires_substitution {before after : Intake}
    (sameEnergy : Isocaloric before after) (lessFat : after.fat < before.fat) :
    before.protein < after.protein ∨ before.carbohydrate < after.carbohydrate := by
  have balance := (isocaloric_iff_substitution before after).mp sameEnergy
  by_cases protein : before.protein < after.protein
  · exact Or.inl protein
  · exact Or.inr (by linarith [le_of_not_gt protein])

theorem carbohydrate_change_at_fixed_protein {before after : Intake}
    (sameProtein : before.protein = after.protein) :
    Isocaloric before after ↔
      after.carbohydrate - before.carbohydrate = (9 / 4) * (before.fat - after.fat) := by
  rw [isocaloric_iff_substitution]
  constructor <;> intro h <;> linarith

/-- Every positive calorie target alone admits distinct nonnegative macro splits. -/
theorem positive_energy_has_distinct_intakes {energy : Rat} (positive : 0 < energy) :
    ∃ first second : Intake,
      first.Nonnegative ∧ second.Nonnegative ∧ first.energy = energy ∧
        second.energy = energy ∧ first ≠ second := by
  let first : Intake := ⟨energy / 4, 0, 0⟩
  let second : Intake := ⟨0, energy / 9, 0⟩
  refine ⟨first, second, ?_, ?_, ?_, ?_, ?_⟩
  · simp [first, Intake.Nonnegative]
    linarith
  · simp [second, Intake.Nonnegative]
    linarith
  · dsimp [first, Intake.energy]
    linarith
  · dsimp [second, Intake.energy]
    linarith
  · intro equal
    have sameProtein := congrArg Intake.protein equal
    change energy / 4 = 0 at sameProtein
    linarith

/-- The algorithm returns precisely the feasible menu entries with no feasible
  menu entry that dominates them under the supplied scores. -/
theorem mem_frontier_iff {menu : List Intake} {requirements : Requirements}
    {objectives : Objectives} {intake : Intake} :
    intake ∈ frontier menu requirements objectives ↔
      intake ∈ menu ∧ requirements.Accepts intake ∧
        ∀ candidate ∈ menu, requirements.Accepts candidate →
          ¬ objectives.Dominates candidate intake := by
  simp [frontier]
  exact fun _ => and_comm

theorem mem_maximizers_iff {menu : List Intake} {requirements : Requirements}
    {score : Intake → Rat} {intake : Intake} :
    intake ∈ maximizers menu requirements score ↔
      intake ∈ menu ∧ requirements.Accepts intake ∧
        ∀ candidate ∈ menu, requirements.Accepts candidate → score candidate ≤ score intake := by
  simp [maximizers, mem_frontier_iff, Objectives.Dominates, and_iff_right_of_imp le_of_lt]

namespace Example

theorem example_substitution :
    Isocaloric startingIntake carbohydrateFavored ∧
      startingIntake.protein = carbohydrateFavored.protein ∧
      startingIntake.fat - carbohydrateFavored.fat = 16 ∧
      carbohydrateFavored.carbohydrate - startingIntake.carbohydrate = 36 := by decide +kernel

/-- Even with the gram floors, the exact calorie constraint has several solutions. -/
theorem multiple_feasible_intakes :
    requirements.Accepts proteinFavored ∧ requirements.Accepts carbohydrateFavored ∧
      proteinFavored ≠ carbohydrateFavored := by decide +kernel

theorem example_frontier :
    frontier menu requirements objectives = [proteinFavored, carbohydrateFavored] := by
  decide +kernel

/-- On the same menu and constraints, changing positive score weights reverses
  which of the two Pareto alternatives is the unique maximizer. -/
theorem optimum_reversal :
    maximizers menu requirements proteinWeighted = [proteinFavored] ∧
      maximizers menu requirements carbohydrateWeighted = [carbohydrateFavored] := by
  decide +kernel

theorem no_shared_optimum :
    ¬ ∃ intake, intake ∈ maximizers menu requirements proteinWeighted ∧
      intake ∈ maximizers menu requirements carbohydrateWeighted := by
  rw [optimum_reversal.1, optimum_reversal.2]
  rintro ⟨intake, protein, carbohydrate⟩
  simp only [List.mem_singleton] at protein carbohydrate
  exact multiple_feasible_intakes.2.2 (protein.symm.trans carbohydrate)

end Example
end NutriForm.Macros
