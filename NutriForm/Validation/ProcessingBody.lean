module
public import NutriForm.Validation.ProcessingTrials
meta import NutriForm.Validation.Benchmark
meta import NutriForm.Validation.ProcessingTrials

/-! Study-level transfer from a daily energy intake contrast to changes in
weight and fat mass. All inputs are differences between randomized diets. -/
public section
namespace NutriForm.Validation.ProcessingBody
open Benchmark

structure MassChange where
  weightKg : Rat
  fatKg : Rat
  deriving Repr, DecidableEq

def MassChange.fatFreeKg (x : MassChange) : Rat := x.weightKg - x.fatKg

private structure Intake where
  kcalPerDay : Rat
  low : Rat
  high : Rat

private def Intake.point (x : Rat) : Intake := ⟨x, x, x⟩

private structure Trial where
  study : String
  days : Nat
  intake : Intake
  observed : MassChange

/-- Hall et al. Figure 3 arm changes, in kg, subtracted UPF minus unprocessed.
The 14-day intervention duration is used for all Hall contrasts. -/
private def hall : Trial :=
  ⟨"Hall 2019", 14, .point ProcessingTrials.hall, ⟨0.9 - (-0.9), 0.4 - (-0.3)⟩⟩

/-- Hamano et al. Figure 2A/B/D. Fat mass is a BIA estimate; p = 0.052. -/
private def hamano : Trial :=
  ⟨"Hamano 2024", 7, ⟨813.5, 342.4, 1284.7⟩, ⟨1.1, 1.1⟩⟩

/-- Dicken et al. Table 2 and Supplementary Table 9, with signs reversed.
The diary estimate has SE 110.2; its range uses the normal approximation. -/
private def update : Trial :=
  let spread : Rat := 1.96 * 110.2
  ⟨"UPDATE 2025", 56, ⟨327.3, 327.3 - spread, 327.3 + spread⟩, ⟨0.96, 0.98⟩⟩

/-- A Hall-calibrated linear response to cumulative energy intake. The
fat-free residual includes water and cannot be interpreted as muscle. -/
def project (days : Nat) (kcalPerDay : Rat) : MassChange :=
  let scale := days * kcalPerDay / (hall.days * hall.intake.kcalPerDay)
  ⟨scale * hall.observed.weightKg, scale * hall.observed.fatKg⟩

/-- Forde et al. slow minus fast UPF across 14 days. The paper's text
reports the 0.43 kg fat loss as a change on the slow diet. -/
def restructureProjection : MassChange := project 14 ProcessingTrials.slowerMinusFaster

private def row (endpoint : MassChange → Rat) (intake : Intake) (t : Trial) : Row :=
  let atIntake := fun x => endpoint (project t.days x)
  ⟨t.study, "UPF minus comparison diet", endpoint t.observed, 0,
    atIntake intake.kcalPerDay, atIntake intake.low, atIntake intake.high⟩

private def makeSuite (name endpoint : String) (getMass : MassChange → Rat)
    (reportedIntake : Bool) : Suite :=
  let input := if reportedIntake then "reported intake" else "Hall intake"
  let assumptions := if reportedIntake then
    "Hall response per cumulative kcal. Held-out trial intake is supplied. Bounds vary reported intake only. UPDATE uses food diaries."
  else
    "Hall response and 508 kcal/day intake difference fixed. Held-out trial supplies duration. Bounds use the fixed point scenario."
  ⟨name ++ " from " ++ input, endpoint, "kg", "No difference", "Hall cumulative intake response",
    [row getMass hall.intake hall],
    [hamano, update].map (fun t => row getMass (if reportedIntake then t.intake else hall.intake) t),
    assumptions⟩

def suites : Option (List Suite) := do
  let all := [
    makeSuite "Weight" "Difference in body weight change" MassChange.weightKg true,
    makeSuite "Fat mass" "Difference in whole-body fat mass change" MassChange.fatKg true,
    makeSuite "Weight" "Difference in body weight change" MassChange.weightKg false,
    makeSuite "Fat mass" "Difference in whole-body fat mass change" MassChange.fatKg false]
  guard (all.all Suite.valid)
  return all

#guard project 14 508 == ⟨1.8, 0.7⟩
#guard (project 14 508).fatFreeKg == 1.1
#guard project 56 0 == ⟨0, 0⟩
#guard project 7 (-508) == ⟨-0.9, -0.35⟩
#guard restructureProjection.fatKg == -(0.7 * 369 / 508)
#guard (suites.getD []).map (fun s => (studies s.train, studies s.test)) ==
  List.replicate 4 (["Hall 2019"], ["Hamano 2024", "UPDATE 2025"])

end NutriForm.Validation.ProcessingBody
