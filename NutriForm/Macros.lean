module
public import Std

/-!
An exact accounting and optimization model for a user-supplied finite menu. Intake
is in grams and the stipulated energy factors for protein, fat and carbohydrate are
4, 9 and 4 kcal/g. Score functions and lower bounds are inputs to the model.
-/

@[expose] public section

namespace NutriForm.Macros

structure Intake where
  protein : Rat
  fat : Rat
  carbohydrate : Rat
  deriving Repr, DecidableEq

def Intake.energy (intake : Intake) : Rat :=
  4 * intake.protein + 9 * intake.fat + 4 * intake.carbohydrate

def Intake.Nonnegative (intake : Intake) : Prop :=
  0 ≤ intake.protein ∧ 0 ≤ intake.fat ∧ 0 ≤ intake.carbohydrate

instance (intake : Intake) : Decidable intake.Nonnegative := by
  unfold Intake.Nonnegative
  infer_instance

def Isocaloric (before after : Intake) : Prop := before.energy = after.energy

instance (before after : Intake) : Decidable (Isocaloric before after) :=
  inferInstanceAs (Decidable (before.energy = after.energy))

structure Requirements where
  energy : Rat
  minimum : Intake
  deriving Repr

/-- An exact energy target and inclusive, externally supplied gram floors. -/
def Requirements.Accepts (requirements : Requirements) (intake : Intake) : Prop :=
  intake.energy = requirements.energy ∧ intake.Nonnegative ∧
    requirements.minimum.protein ≤ intake.protein ∧
    requirements.minimum.fat ≤ intake.fat ∧
    requirements.minimum.carbohydrate ≤ intake.carbohydrate

instance (requirements : Requirements) (intake : Intake) :
    Decidable (requirements.Accepts intake) := by
  unfold Requirements.Accepts
  infer_instance

/-- Both supplied scores are to be maximized. -/
structure Objectives where
  first : Intake → Rat
  second : Intake → Rat

def Objectives.Dominates (objectives : Objectives) (candidate other : Intake) : Prop :=
  objectives.first other ≤ objectives.first candidate ∧
    objectives.second other ≤ objectives.second candidate ∧
    (objectives.first other < objectives.first candidate ∨
      objectives.second other < objectives.second candidate)

instance (objectives : Objectives) (candidate other : Intake) :
    Decidable (objectives.Dominates candidate other) := by
  unfold Objectives.Dominates
  infer_instance

/-- Feasible, undominated entries in their original menu order. -/
def frontier (menu : List Intake) (requirements : Requirements) (objectives : Objectives) :
    List Intake :=
  let feasible := menu.filter fun intake => decide (requirements.Accepts intake)
  feasible.filter fun intake =>
    !(feasible.any fun candidate => decide (objectives.Dominates candidate intake))

/-- Return all feasible maximizers of one score, retaining ties. -/
def maximizers (menu : List Intake) (requirements : Requirements) (score : Intake → Rat) :
    List Intake :=
  frontier menu requirements ⟨score, fun _ => 0⟩

namespace Example

/-- Synthetic inputs for demonstrating the checker and optimization. -/
def requirements : Requirements := ⟨800, ⟨30, 20, 40⟩⟩

def startingIntake : Intake := ⟨40, 40, 70⟩
def proteinFavored : Intake := ⟨90, 24, 56⟩
def carbohydrateFavored : Intake := ⟨40, 24, 106⟩
def belowFatFloor : Intake := ⟨110, 16, 54⟩
def wrongEnergy : Intake := ⟨105, 24, 110⟩

def menu : List Intake :=
  [startingIntake, proteinFavored, carbohydrateFavored, belowFatFloor, wrongEnergy]

def objectives : Objectives := ⟨Intake.protein, Intake.carbohydrate⟩

def proteinWeighted (intake : Intake) : Rat := 2 * intake.protein + intake.carbohydrate
def carbohydrateWeighted (intake : Intake) : Rat := intake.protein + 2 * intake.carbohydrate

end Example

def summary : String :=
  let displayIntake (intake : Intake) := s!"({intake.protein}, {intake.fat}, {intake.carbohydrate})"
  let displayIntakes (intakes : List Intake) := String.intercalate ", " (intakes.map displayIntake)
  let requirements := Example.requirements
  let before := Example.startingIntake
  let after := Example.carbohydrateFavored
  let fatDecrease := before.fat - after.fat
  let carbohydrateIncrease := after.carbohydrate - before.carbohydrate
  let pareto := frontier Example.menu requirements Example.objectives
  let proteinBest := maximizers Example.menu requirements Example.proteinWeighted
  let carbohydrateBest := maximizers Example.menu requirements Example.carbohydrateWeighted
  s!"Synthetic menu with {requirements.energy} kcal and minimum " ++
    s!"{displayIntake requirements.minimum} g (protein, fat, carbohydrate).\n" ++
    s!"At fixed protein and energy, replacing {fatDecrease} g fat takes " ++
    s!"{carbohydrateIncrease} g carbohydrate in this example.\n" ++
    s!"Pareto frontier for protein and carbohydrate grams {displayIntakes pareto}.\n" ++
    s!"Maximizing 2 × protein + carbohydrate selects {displayIntakes proteinBest}.\n" ++
    s!"Maximizing protein + 2 × carbohydrate selects {displayIntakes carbohydrateBest}.\n" ++
    "The menu, floors and scores are illustrative inputs. An applied optimum depends on those choices."

end NutriForm.Macros
