module

public import NutriForm.Hall

@[expose] public section
namespace NutriForm.Hall

/-- Different experiments can measure loss during a deficit without prescribing
an energy reduction. Do not silently use them as interchangeable interventions. -/
inductive Protocol where
  | prescribedCut (arms : List Arm)
  | isocaloricSwitch
  | freeIntake

structure Experiment where
  pmid : Nat
  protocol : Protocol

def experiments : List Experiment :=
  [⟨26278052, .prescribedCut hall2015Arms⟩,
   ⟨27385608, .isocaloricSwitch⟩,
   ⟨33479499, .freeIntake⟩]

def eligible (studies : List Experiment) : List Arm :=
  studies.flatMap fun study => match study.protocol with
    | .prescribedCut arms => arms
    | _ => []

def refutes (studies : List Experiment) : Bool :=
  (eligible studies).any Arm.isEmpiricalCounterexample

/-- Independent symmetric error limits on loss and on the carbohydrate change.
The prescribed energy reduction itself is taken as given. -/
def robust (lossError carbError : Rat) : Bool :=
  hall2015ReducedFat.guaranteesPositiveLoss lossError &&
    decide (0 ≤ carbError ∧ carbError ≤
      hall2015ReducedFat.interventionCarbGramsPerDay - hall2015ReducedFat.baselineCarbGramsPerDay)

/-- Table 3 gives change in DXA fat mass in kg. Convert to grams lost, without
assuming an identical measurement window or that both estimates are unbiased. -/
def dxaChangeKg : Rat := -588 / 1000
def dxaLoss : Rat := -(1000 * dxaChangeKg)
def balanceLoss : Rat := hall2015ReducedFat.reportedLossGramsPerDay * 6

/-- Only under an additional common-quantity assumption. Both errors in total g. -/
def commonRange (b d : Rat) : Interval :=
  ⟨max (balanceLoss - b) (dxaLoss - d), min (balanceLoss + b) (dxaLoss + d)⟩

def report : String :=
  let arm := hall2015ReducedFat
  let verdict := if refutes experiments then "refuted" else "no counterexample found"
  s!"Necessity of carbohydrate restriction for reported mean fat loss under a prescribed energy cut — {verdict}.\n" ++
  s!"Hall 2015, reduced-fat menu (PMID 26278052, Tables 2–3). Energy {arm.baselineEnergyKcalPerDay} → " ++
  s!"{arm.interventionEnergyKcalPerDay} kcal/day. Carbohydrate {arm.baselineCarbGramsPerDay} → " ++
  s!"{arm.interventionCarbGramsPerDay} g/day. Estimated cumulative fat loss " ++
  s!"{balanceLoss} g in six days by fat balance. DXA also estimated a loss of {dxaLoss} g.\n" ++
  "Restriction means fewer total grams/day than baseline. The finding concerns an arm mean. Individual responses can differ.\n" ++
  "Hall 2016 matched prescribed energy. Hall 2021 allowed free intake. Neither supplies the prescribed cut.\n" ++
  "Underlying loss and intake need separate error assumptions. See docs/HALL.md."

end NutriForm.Hall
