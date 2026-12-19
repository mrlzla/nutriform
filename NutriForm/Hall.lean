module
public import NutriForm.Contrast

@[expose] public section

namespace NutriForm.Hall

/-- A reported arm-level outcome for a specified study and endpoint. Positive rates mean loss. -/
structure Arm where
  controlledFeeding : Bool
  prescribedEnergyReduction : Bool
  baselineEnergyKcalPerDay : Rat
  interventionEnergyKcalPerDay : Rat
  baselineCarbGramsPerDay : Rat
  interventionCarbGramsPerDay : Rat
  reportedLossGramsPerDay : Rat
  deriving Repr

def Arm.controlledEnergyReduction (arm : Arm) : Prop :=
  arm.controlledFeeding = true ∧ arm.prescribedEnergyReduction = true ∧
    arm.interventionEnergyKcalPerDay < arm.baselineEnergyKcalPerDay

/-- Restriction is a strict decrease in reported carbohydrate grams per day from baseline. -/
def Arm.carbohydrateRestricted (arm : Arm) : Prop :=
  arm.interventionCarbGramsPerDay < arm.baselineCarbGramsPerDay

def Necessity (arms : List Arm) (loss : Arm → Rat) : Prop :=
  ∀ arm ∈ arms, arm.controlledEnergyReduction → 0 < loss arm → arm.carbohydrateRestricted

def EmpiricalNecessity (arms : List Arm) : Prop :=
  Necessity arms Arm.reportedLossGramsPerDay

def Arm.isEmpiricalCounterexample (arm : Arm) : Bool :=
  arm.controlledFeeding && arm.prescribedEnergyReduction &&
    decide (arm.interventionEnergyKcalPerDay < arm.baselineEnergyKcalPerDay) &&
    decide (0 < arm.reportedLossGramsPerDay) &&
    decide (arm.baselineCarbGramsPerDay ≤ arm.interventionCarbGramsPerDay)

/-- Whether a valid absolute error bound guarantees positive underlying arm-mean loss. -/
def Arm.guaranteesPositiveLoss (arm : Arm) (error : Rat) : Bool :=
  decide (0 ≤ error ∧ error < arm.reportedLossGramsPerDay)

/-- Hall et al. (2015), Table 2 menus and Table 3 six-day cumulative fat loss of 463 g. -/
def hall2015ReducedFat : Arm where
  controlledFeeding := true
  prescribedEnergyReduction := true
  baselineEnergyKcalPerDay := 2740
  interventionEnergyKcalPerDay := 1918
  baselineCarbGramsPerDay := 350
  interventionCarbGramsPerDay := 352
  reportedLossGramsPerDay := 463 / 6

/-- Hall et al. (2015), Table 2 menus and Table 3 six-day cumulative fat loss of 245 g. -/
def hall2015ReducedCarbohydrate : Arm :=
  { hall2015ReducedFat with
    interventionCarbGramsPerDay := 140
    reportedLossGramsPerDay := 245 / 6 }

def hall2015Arms : List Arm :=
  [hall2015ReducedFat, hall2015ReducedCarbohydrate]

/-- Figure 3A gives the steady rate reached after several days of the reduced-fat diet. -/
def hall2015ReducedFatSteady : Arm :=
  { hall2015ReducedFat with reportedLossGramsPerDay := Hall2015.report.fatRestricted }

def summary (error : Rat) : String := Id.run do
  let arm := hall2015ReducedFat
  let steady := hall2015ReducedFatSteady
  let rate := arm.reportedLossGramsPerDay
  let verdict := if arm.isEmpiricalCounterexample then "refute" else "leave open"
  let sensitivity (endpoint : Arm) : String :=
    if endpoint.guaranteesPositiveLoss error then "guarantees positive loss"
    else "allows zero loss"
  let result := if error < 0 then s!"Invalid absolute error bound ({error} g/day)."
    else s!"An assumed absolute arm-mean error bound of {error} g/day " ++
      sensitivity arm ++ " for the six-day mean and " ++ sensitivity steady ++ " for the steady rate."
  return s!"The Hall 2015 results {verdict} carbohydrate restriction as a requirement " ++
    "for reported short-term mean fat loss under controlled energy reduction.\n" ++
    s!"The reduced-fat diet cut energy from {arm.baselineEnergyKcalPerDay} to " ++
    s!"{arm.interventionEnergyKcalPerDay} kcal/day and raised carbohydrate from " ++
    s!"{arm.baselineCarbGramsPerDay} to {arm.interventionCarbGramsPerDay} g/day. " ++
    s!"Fat-balance loss averaged {rate} g/day over six days. " ++
    s!"The steady rate reached after several days was {steady.reportedLossGramsPerDay} g/day.\n" ++
    "See Tables 2 and 3 and Figures 3A and 3D. Restriction means a drop in grams/day from baseline.\n" ++
    "The reported carbohydrate change is +2 g/day. An absolute error at most 2 g/day " ++
    "in that change still rules out a decrease.\n" ++
    "A valid absolute error bound below the reported rate guarantees strictly positive underlying " ++
    s!"loss ({rate} g/day for the six-day mean, {steady.reportedLossGramsPerDay} g/day for the steady rate).\n" ++
    result

end NutriForm.Hall
