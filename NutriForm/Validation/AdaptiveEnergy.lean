module
public import NutriForm.Validation.ProcessingBody
meta import NutriForm.Validation.Benchmark
meta import NutriForm.Validation.ProcessingBody

/-! Daily changes relative to baseline maintenance. Intake is the input,
and expenditure changes determine what remains available to store or mobilize. -/
public section
namespace NutriForm.Validation.AdaptiveEnergy
open Benchmark
open ProcessingBody (MassChange)

structure State where
  mass : MassChange
  restingAdaptation : Rat
  activityAdaptation : Rat
  deriving Repr, DecidableEq

def State.rested : State := ⟨⟨0, 0⟩, 0, 0⟩

/-- All entries are changes in kcal/day relative to the opening maintenance baseline. -/
structure Expenditure where
  thermic : Rat
  maintenance : Rat
  restingAdaptation : Rat
  activityAdaptation : Rat
  deriving Repr, DecidableEq

def Expenditure.total (e : Expenditure) : Rat :=
  e.thermic + e.maintenance + e.restingAdaptation + e.activityAdaptation

structure Day where
  closing : State
  expenditure : Expenditure
  storedKcal : Rat
  deriving Repr, DecidableEq

private def restingMassCost (change : MassChange) : Rat :=
  3.2 * change.fatKg + 22 * change.fatFreeKg

private def movementMassCost (change : MassChange) : Rat := 10 * change.weightKg

private structure Anchor where
  intake : Rat
  mass : MassChange
  total : Rat
  resting : Rat
  thermic : Rat

/-- Levine Table 1 pre-intervention and week-eight differences.
Fat kg uses the reported daily energy stored as fat. -/
private def gain : Anchor :=
  ⟨1000, ⟨4.7, 389 * 56 / 9300⟩, 3361 - 2807, 1772 - 1693, 354 - 218⟩

/-- Racette CALERIE phase 1 six-month changes. The intake change multiplies
mean baseline expenditure by the achieved restriction. Resting expenditure
accounted for 43% of the expenditure drop. TEF is assumed at 10% of intake. -/
private def loss : Anchor :=
  let intake : Rat := -(0.249 * 2761)
  let weight : Rat := 70.7 - 79.3
  let total : Rat := 2447 - 2761
  ⟨intake, ⟨weight, weight * 0.855⟩, total, 0.43 * total, 0.1 * intake⟩

private def restingTarget (a : Anchor) (intake : Rat) : Rat :=
  (a.resting - restingMassCost a.mass) / a.intake * intake

private def activityTarget (a : Anchor) (intake : Rat) : Rat :=
  (a.total - a.resting - a.thermic - movementMassCost a.mass) / a.intake * intake

private def tissueMass (stored fatShare : Rat) : MassChange :=
  let weight := stored / (9300 * fatShare + 1100 * (1 - fatShare))
  ⟨weight, weight * fatShare⟩

/-- Exact bookkeeping in the two-tissue approximation. -/
def tissueEnergy (m : MassChange) : Rat := 9300 * m.fatKg + 1100 * m.fatFreeKg

private def advance (adaptive : Bool) (opening : State) (intake : Rat) : Day :=
  let a := if intake < 0 then loss else gain
  let rest := if adaptive then (6 * opening.restingAdaptation + restingTarget a intake) / 7 else 0
  let activity :=
    if adaptive then (6 * opening.activityAdaptation + activityTarget a intake) / 7 else 0
  let expenditure : Expenditure :=
    ⟨a.thermic / a.intake * intake, restingMassCost opening.mass + movementMassCost opening.mass,
      rest, activity⟩
  let stored := intake - expenditure.total
  let partition := if stored < 0 then loss else gain
  let change := tissueMass stored (partition.mass.fatKg / partition.mass.weightKg)
  let mass : MassChange :=
    ⟨opening.mass.weightKg + change.weightKg, opening.mass.fatKg + change.fatKg⟩
  ⟨⟨mass, rest, activity⟩, expenditure, stored⟩

/-- One day with a signed intake change in kcal/day from pre-intervention maintenance. -/
def step (opening : State) (intake : Rat) : Day := advance true opening intake

/-- End-of-day ledgers for a schedule of signed intake changes. -/
def run (opening : State) (intake : List Rat) : List Day :=
  (intake.foldl (fun (state, days) kcal =>
    let day := step state kcal
    (day.closing, day :: days)) (opening, [])).2.reverse

private def constant (adaptive : Bool) (days : Nat) (intake : Rat) : State :=
  Nat.rec State.rested (fun _ state => (advance adaptive state intake).closing) days

/-- Body mass changes from a constant intake perturbation and a rested opening state. -/
def project (days : Nat) (intake : Rat) : MassChange := (constant true days intake).mass

/-- Same mass feedback, partition, and thermic effect of food with both adaptive terms at zero. -/
def projectMassFeedback (days : Nat) (intake : Rat) : MassChange :=
  (constant false days intake).mass

/-- Conditional first-arm minus second-arm prediction from each arm's
signed intake change from its own maintenance baseline. -/
def projectContrast (days : Nat) (firstIntake secondIntake : Rat) : MassChange :=
  let first := project days firstIntake
  let second := project days secondIntake
  ⟨first.weightKg - second.weightKg, first.fatKg - second.fatKg⟩

private structure Trial where
  study : String
  arm : String
  days : Nat
  intake : Rat
  observed : MassChange
  low : Rat
  high : Rat

private def calibration : List Trial :=
  [⟨"Levine 1999", "8-week overfeeding", 56, gain.intake, gain.mass, gain.intake, gain.intake⟩,
   ⟨"CALERIE phase 1", "6-month restriction", 182, loss.intake, loss.mass, loss.intake, loss.intake⟩]

private def deBoer : Trial :=
  -- Table 2 and Results, last week of restriction before refeeding.
  -- Prescribed 4.2 MJ/day relative to measured maintenance intake in Table 4.
  let kcal : Rat := (4.2 - 10.04) / 0.004184
  ⟨"de Boer 1986", "Eight-week restriction", 56, kcal, ⟨82.5 - 93.3, -7.8⟩, kcal, kcal⟩

private def bray : List (Trial × Rat) :=
  -- Bray Table, intake and expenditure changes in kJ/day.
  let assess := fun arm (kj weight fat expenditure : Rat) =>
    let kcal := kj / 4.184
    (Trial.mk "Bray 2012" arm 56 kcal ⟨weight, fat⟩ kcal kcal, expenditure / 4.184)
  [assess "Low protein" 3866 3.16 3.66 176,
   assess "Normal protein" 4088 6.05 3.45 2186,
   assess "High protein" 3783 6.51 3.44 1898]

private def nonUpf : List Trial :=
  -- Bouchard: 84 additive 1000-kcal doses spread over 100 days. Fat from the follow-up analysis.
  ⟨"Bouchard 1990", "Overfeeding twins", 100, 840, ⟨8.1, 5.4⟩, 840, 840⟩ ::
    deBoer :: bray.map Prod.fst

private def upf : List Trial :=
  let spread : Rat := 1.96 * 110.2
  [⟨"Hamano 2024", "UPF minus comparison diet", 7, 813.5, ⟨1.1, 1.1⟩, 342.4, 1284.7⟩,
   ⟨"UPDATE 2025", "UPF minus comparison diet", 56, 327.3, ⟨0.96, 0.98⟩,
     327.3 - spread, 327.3 + spread⟩]

private def row (baseline : Nat → Rat → MassChange) (endpoint : MassChange → Rat)
    (t : Trial) : Row :=
  let prediction := fun intake => endpoint (project t.days intake)
  ⟨t.study, t.arm, endpoint t.observed, endpoint (baseline t.days t.intake),
    prediction t.intake, prediction t.low, prediction t.high⟩

private def suite (label endpoint : String) (getMass : MassChange → Rat)
    (upfComparison : Bool) : Suite :=
  let baseline := if upfComparison then ProcessingBody.project else projectMassFeedback
  let baselineName := if upfComparison then "Hall cumulative intake response" else "Mass feedback plus thermic effect"
  let assumptions := if upfComparison then
    "One-arm-equivalent intake contrasts from maintenance. UPDATE uses food diaries and both arms lost weight. Bounds vary intake only."
  else
    "Bouchard intake averaged over 100 days. de Boer assumes prescribed intake during restriction. Bray uses each arm’s energy intake. Bounds are point scenarios."
  ⟨label, endpoint, "kg", baselineName, "Adaptive expenditure",
    calibration.map (row baseline getMass), (if upfComparison then upf else nonUpf).map (row baseline getMass),
    assumptions⟩

private def expenditureRow (trial : Trial) (observed : Rat) (window : Nat) : Row :=
  let meanDaily := fun adaptive =>
    let soFar := constant adaptive (trial.days - window) trial.intake
    let daily := (List.replicate window trial.intake).foldl (fun (opening, total) intake =>
      let day := advance adaptive opening intake
      (day.closing, total + day.expenditure.total)) (soFar, 0)
    daily.2 / window
  let predicted := meanDaily true
  ⟨trial.study, trial.arm, observed, meanDaily false, predicted, predicted, predicted⟩

private def expenditureSuite : Thunk (Suite) := Thunk.mk fun _ =>
  ⟨"Adaptive expenditure in controlled feeding: expenditure", "Change in daily energy expenditure",
    "kcal/day", "Mass feedback plus thermic effect", "Adaptive expenditure",
    calibration.zipWith (fun t x => expenditureRow t x 14) [gain.total, loss.total],
    (expenditureRow deBoer ((8.92 - 10.52) / 0.004184) 2) ::
      bray.map (fun (t, x) => expenditureRow t x 14),
    "de Boer uses the final two days of restriction. Bray and both calibration studies use the final 14 days."⟩

def suites : Thunk (Option (List Suite)) := Thunk.mk fun _ => do
  let all := [
    suite "Adaptive expenditure in controlled feeding: weight" "Change in weight" MassChange.weightKg false,
    suite "Adaptive expenditure in controlled feeding: fat" "Change in fat mass" MassChange.fatKg false,
    suite "Adaptive expenditure in UPF trials: weight" "Difference in weight change" MassChange.weightKg true,
    suite "Adaptive expenditure in UPF trials: fat" "Difference in fat mass change" MassChange.fatKg true,
    expenditureSuite.get]
  guard (all.all Suite.valid)
  return all

#guard project 0 (-1000) == State.rested.mass
#guard project 56 0 == State.rested.mass
#guard projectContrast 56 400 400 == State.rested.mass
#guard (step State.rested (-500)).closing.restingAdaptation < 0
#guard (step State.rested 500).closing.activityAdaptation > 0
#guard (project 56 500).weightKg < (projectMassFeedback 56 500).weightKg
#guard (project 56 (-500)).weightKg > (projectMassFeedback 56 (-500)).weightKg
#guard let first := step State.rested 500
       let second := step first.closing 0
       second.closing.restingAdaptation == 6 * first.closing.restingAdaptation / 7 &&
       second.closing.activityAdaptation == 6 * first.closing.activityAdaptation / 7
#guard let opening := (step State.rested 500).closing
       let day := step opening (-500)
       day.expenditure.total + day.storedKcal == -500 &&
       tissueEnergy day.closing.mass - tissueEnergy opening.mass == day.storedKcal
#guard ((run State.rested (List.replicate 7 500)).getLast?.map (·.closing.mass)) ==
  some (project 7 500)
#guard (suites.get.getD []).map (fun s => (studies s.train, studies s.test)) ==
  List.replicate 2 (["Levine 1999", "CALERIE phase 1"], ["Bouchard 1990", "de Boer 1986", "Bray 2012"]) ++
  List.replicate 2 (["Levine 1999", "CALERIE phase 1"], ["Hamano 2024", "UPDATE 2025"]) ++
  [(["Levine 1999", "CALERIE phase 1"], ["de Boer 1986", "Bray 2012"])]

end NutriForm.Validation.AdaptiveEnergy
