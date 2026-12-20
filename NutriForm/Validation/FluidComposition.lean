module
public import NutriForm.Validation.AdaptiveEnergy
meta import NutriForm.Validation.AdaptiveEnergy
meta import NutriForm.Validation.Benchmark
meta import NutriForm.Validation.ProcessingBody

/-! Daily change in scale weight and its compartments under known feeding.
Expenditure reuses `AdaptiveEnergy`. Glycogen has its own energy ledger, and
extracellular and glycogen-associated water contribute to scale weight. -/
public section
namespace NutriForm.Validation.FluidComposition
open Benchmark
open ProcessingBody (MassChange)

/-- The equilibrium reference before changing the diet. -/
structure Baseline where
  maintenanceKcal : Rat
  carbohydrateG : Rat
  sodiumMg : Rat
  fatKg : Rat
  deriving Repr, DecidableEq

/-- Absolute daily intakes in kcal, grams of carbohydrate and mg of sodium. -/
structure Intake where
  kcal : Rat
  carbohydrateG : Rat
  sodiumMg : Rat
  deriving Repr, DecidableEq

def Baseline.intake (b : Baseline) : Intake := ⟨b.maintenanceKcal, b.carbohydrateG, b.sodiumMg⟩

structure State where
  fatKg : Rat
  leanTissueChangeKg : Rat
  glycogenKg : Rat
  extracellularWaterChangeKg : Rat
  restingAdaptation : Rat
  activityAdaptation : Rat
  deriving Repr, DecidableEq

private def initialGlycogenKg : Rat := 0.5
private def glycogenKcalPerKg : Rat := 4200
private def fatKcalPerKg : Rat := 9300
private def leanKcalPerKg : Rat := 1100

def State.rested (b : Baseline) : State := ⟨b.fatKg, 0, initialGlycogenKg, 0, 0, 0⟩

def State.glycogenChangeKg (s : State) : Rat := s.glycogenKg - initialGlycogenKg

def State.glycogenWaterChangeKg (s : State) : Rat := 2.7 * s.glycogenChangeKg

def State.fatFreeChangeKg (s : State) : Rat :=
  s.leanTissueChangeKg + s.glycogenChangeKg + s.glycogenWaterChangeKg + s.extracellularWaterChangeKg

def State.massChange (s : State) (b : Baseline) : MassChange :=
  let fat := s.fatKg - b.fatKg
  ⟨fat + s.fatFreeChangeKg, fat⟩

/-- Change in stored energy from baseline, with lean tissue in hydrated kg. -/
def State.storedEnergy (s : State) (b : Baseline) : Rat :=
  fatKcalPerKg * (s.fatKg - b.fatKg) + leanKcalPerKg * s.leanTissueChangeKg +
    glycogenKcalPerKg * s.glycogenChangeKg

structure Day where
  closing : State
  expenditure : AdaptiveEnergy.Expenditure
  storedKcal : Rat
  glycogenKcal : Rat
  deriving Repr, DecidableEq

structure Parameters where
  glycogenResponseKg : Rat
  sodiumResponseKgPerG : Rat
  deriving Repr, DecidableEq

private def advance (p : Parameters) (b : Baseline) (opening : State) (food : Intake) : Day :=
  let carbRatio := max 0 (1 + (food.carbohydrateG - b.carbohydrateG) / max 1 b.carbohydrateG)
  let glycogenTarget := max 0 (initialGlycogenKg + p.glycogenResponseKg * (carbRatio - 1) / (carbRatio + 1))
  let glycogen := (opening.glycogenKg + glycogenTarget) / 2
  let sodiumSignalG := (food.sodiumMg - b.sodiumMg) / 1000 + 4 * (carbRatio - 1)
  let extracellular := (2 * opening.extracellularWaterChangeKg + 3 * p.sodiumResponseKgPerG * sodiumSignalG) / 5
  let fatChange := opening.fatKg - b.fatKg
  let tissueWeight := fatChange + opening.leanTissueChangeKg
  let expState : AdaptiveEnergy.State :=
    ⟨⟨tissueWeight, fatChange⟩, opening.restingAdaptation, opening.activityAdaptation⟩
  let intakeChange := food.kcal - b.maintenanceKcal
  let expenditure := (AdaptiveEnergy.step expState intakeChange).expenditure
  -- Fluids contribute to moving mass. Lean tissue alone drives the lean resting-mass term.
  let expenditure := { expenditure with maintenance := expenditure.maintenance +
    10 * (opening.fatFreeChangeKg - opening.leanTissueChangeKg) }
  let stored := intakeChange - expenditure.total
  let glycogenKcal := glycogenKcalPerKg * (glycogen - opening.glycogenKg)
  let tissueKcal := stored - glycogenKcal
  let partitionConstant := 10.4 * leanKcalPerKg / fatKcalPerKg
  -- Rounding the partition fraction to 1e-4 keeps rational denominators tractable.
  let leanShare := ((10000 * partitionConstant / (partitionConstant + max 0 opening.fatKg)).floor : Rat) / 10000
  let fatKg := max 0 (opening.fatKg + (1 - leanShare) * tissueKcal / fatKcalPerKg)
  let leanKg := opening.leanTissueChangeKg + (tissueKcal - fatKcalPerKg * (fatKg - opening.fatKg)) / leanKcalPerKg
  ⟨⟨fatKg, leanKg, glycogen, extracellular, expenditure.restingAdaptation, expenditure.activityAdaptation⟩,
    expenditure, stored, glycogenKcal⟩

private def constant (p : Parameters) (b : Baseline) (food : Intake) (days : Nat) : State :=
  (List.replicate days food).foldl (fun opening entry => (advance p b opening entry).closing) (State.rested b)

private structure Exposure where
  baseline : Baseline
  diet : Intake
  days : Nat

private def Exposure.predict (e : Exposure) (p : Parameters) : MassChange :=
  (constant p e.baseline e.diet e.days).massChange e.baseline

private def Exposure.adaptive (e : Exposure) : MassChange :=
  AdaptiveEnergy.project e.days (e.diet.kcal - e.baseline.maintenanceKcal)

-- Hall 2015 Tables 1–3, doi:10.1016/j.cmet.2015.07.021.
private def hallRestriction (reducedCarb : Bool) : Exposure :=
  ⟨⟨2740, 350, 4514, 42⟩, if reducedCarb then ⟨1918, 140, 4514⟩ else ⟨1918, 352, 4533⟩, 6⟩

-- Juraschek 2020 Methods and Table 2, doi:10.1161/HYPERTENSIONAHA.119.13932.
private def dashSodium (dashDiet : Bool) : Exposure :=
  -- High-sodium reference. Scale the menu targets by the high-sodium kcal provision.
  let highKcal : Rat := if dashDiet then 2629.6 else 2620.9
  let moreKcal : Rat := if dashDiet then 6.13 else 14.09
  let sodiumScale := highKcal / 2100
  ⟨⟨highKcal, 250, 3450 * sodiumScale, 28⟩, ⟨highKcal + moreKcal, 250, 1150 * sodiumScale⟩, 28⟩

private def dashWeight (dashDiet : Bool) : Rat := if dashDiet then -0.17 else -0.26

private def bestOnGrid (loss : Rat → Rat) (initial increment : Rat) (intervals : Nat) : Rat :=
  ((List.range (intervals + 1)).foldl (fun (best, error) i =>
    let candidate := initial + i * increment
    let candidateError := loss candidate
    if candidateError < error then (candidate, candidateError) else (best, error))
    (initial, loss initial)).1

/-- Sequential calibration on DASH-Sodium low-minus-high weight contrasts, then
on the Hall 2015 reduced-carbohydrate minus reduced-fat scale-weight contrast. -/
def calibrated : Thunk (Parameters) := Thunk.mk fun _ =>
  let sodium := bestOnGrid (fun response =>
    ([true, false].map fun dashDiet =>
      let residual := ((dashSodium dashDiet).predict ⟨0, response⟩).weightKg - dashWeight dashDiet
      residual * residual).sum) 0 0.0025 80
  let glycogen := bestOnGrid (fun response =>
    let p : Parameters := ⟨response, sodium⟩
    let lowCarb := ((hallRestriction true).predict p).weightKg
    let lowFat := ((hallRestriction false).predict p).weightKg
    (lowCarb - lowFat - (-1.85 - (-1.30))).abs) 0 0.01 70
  ⟨glycogen, sodium⟩

/-- Advance one day from any opening state on the same baseline reference. -/
def step (b : Baseline) (opening : State) (food : Intake) : Day := advance calibrated.get b opening food

/-- End-of-day ledgers in schedule order. -/
def run (b : Baseline) (opening : State) (food : List Intake) : List Day :=
  let parameters := calibrated.get
  (food.foldl (fun (state, days) entry =>
    let day := advance parameters b state entry
    (day.closing, day :: days)) (opening, [])).2.reverse

/-- End state after a constant diet from the opening reference state. -/
def project (b : Baseline) (food : Intake) (days : Nat) : State := constant calibrated.get b food days

private structure Trial where
  study : String
  arm : String
  exposure : Exposure
  observed : MassChange
  scenarioBaselines : List Baseline := []

private def hall2015 : List Trial :=
  [⟨"Hall 2015", "Reduced carbohydrate, day 6", hallRestriction true, ⟨-1.85, -0.529⟩, []⟩,
   ⟨"Hall 2015", "Reduced fat, day 6", hallRestriction false, ⟨-1.30, -0.588⟩, []⟩]

-- Hall 2016 Tables 1–2 and Figure 2, doi:10.3945/ajcn.116.133561.
private def hall2016 : List Trial :=
  let baseline : Baseline := ⟨2995, 338, 2665, 87.4 * 0.289⟩
  let ketogenic : Intake := ⟨2738, 35.8, 4910⟩
  let scenarios := [2911, 3079].map fun kcal => { baseline with maintenanceKcal := kcal }
  [⟨"Hall 2016", "Ketogenic switch, day 15", ⟨baseline, ketogenic, 15⟩, ⟨-1.6, -0.2⟩, scenarios⟩,
   ⟨"Hall 2016", "Ketogenic switch, day 28", ⟨baseline, ketogenic, 28⟩, ⟨-2.2, -0.5⟩, scenarios⟩]

-- Buga 2021 Tables 1–3, doi:10.3389/fnut.2021.618520.
private def buga2021 (ketoneSalts : Bool) : List Trial :=
  let diet : Intake := if ketoneSalts then ⟨1845, 40, 6100⟩ else ⟨1752, 38, 2351⟩
  let baseline : Baseline := ⟨diet.kcal / 0.75, 260, 3000, if ketoneSalts then 31.1 else 34.5⟩
  let scenarioBaselines := [0.9, 1.1].flatMap fun scale =>
    [220, 300].flatMap fun carb => [2500, 3500].map fun sodium =>
      { baseline with
        maintenanceKcal := baseline.maintenanceKcal * scale
        carbohydrateG := carb
        sodiumMg := sodium }
  let readings : List (Nat × MassChange) := if ketoneSalts then
    [(14, ⟨-3.8, -1.7⟩), (28, ⟨-5.8, -3.4⟩), (42, ⟨-7.3, -4.8⟩)]
    else [(14, ⟨-4.6, -1.7⟩), (28, ⟨-6.2, -3.1⟩), (42, ⟨-8.0, -4.4⟩)]
  let arm := if ketoneSalts then "Ketogenic with ketone salts" else "Ketogenic with placebo"
  readings.map fun (days, observed) =>
    ⟨"Buga 2021", s!"{arm}, day {days}", ⟨baseline, diet, days⟩, observed, scenarioBaselines⟩

private def row (p : Parameters) (endpoint : MassChange → Rat) (trial : Trial) : Row :=
  let exposure := trial.exposure
  let prediction := endpoint (exposure.predict p)
  let scenarios := trial.scenarioBaselines.map fun baseline =>
    endpoint ({ exposure with baseline }.predict p)
  ⟨trial.study, trial.arm, endpoint trial.observed, endpoint exposure.adaptive, prediction,
    scenarios.foldl min prediction, scenarios.foldl max prediction⟩

private def dashRow (p : Parameters) (dashDiet : Bool) : Row :=
  let exposure := dashSodium dashDiet
  let prediction := (exposure.predict p).weightKg
  ⟨"DASH-Sodium", if dashDiet then "DASH diet, low minus high sodium" else "Control diet, low minus high sodium",
    dashWeight dashDiet, exposure.adaptive.weightKg, prediction, prediction, prediction⟩

private def suite (p : Parameters) (endpoint : String) (getMass : MassChange → Rat)
    (extraCalibration : List Row := []) : Suite :=
  ⟨"Dynamic body composition: " ++ endpoint, "Change in " ++ endpoint, "kg",
    "Adaptive expenditure", "Glycogen, water and fat/lean partitioning",
    hall2015.map (row p getMass) ++ extraCalibration,
    (hall2016 ++ buga2021 true ++ buga2021 false).map (row p getMass),
    "Published arm means. Bounds vary opening expenditure, carbohydrate and sodium inputs where applicable. " ++
    "Hall 2016 uses pre-switch DLW expenditure. Buga uses prescribed restriction with assumed pre-trial carbohydrate and sodium. " ++
    "Fat-free mass is scale weight minus DXA fat."⟩

def suites : Thunk (Option (List Suite)) := Thunk.mk fun _ => do
  let p := calibrated.get
  let all := [suite p "scale weight" MassChange.weightKg ([true, false].map (dashRow p)),
    suite p "fat mass" MassChange.fatKg, suite p "fat-free mass" MassChange.fatFreeKg]
  guard (all.all Suite.valid)
  return all

private def testBaseline : Baseline := ⟨2500, 300, 3000, 30⟩

#guard (project testBaseline testBaseline.intake 14) == State.rested testBaseline
#guard (project testBaseline ⟨2500, 40, 3000⟩ 0) == State.rested testBaseline
#guard let b := testBaseline
       let day := step b (State.rested b) ⟨2500, 40, 3000⟩
       day.closing.glycogenWaterChangeKg < 0 && day.closing.extracellularWaterChangeKg < 0 &&
       day.closing.storedEnergy b == day.storedKcal && day.storedKcal + day.expenditure.total == 0
#guard let b := testBaseline
       let opening := project b ⟨2300, 75, 3000⟩ 3
       let first := step b opening ⟨2700, 300, 4000⟩
       let second := step b opening ⟨2700, 300, 3000⟩
       first.closing.glycogenKg > opening.glycogenKg &&
       first.closing.extracellularWaterChangeKg > second.closing.extracellularWaterChangeKg &&
       first.closing.fatKg == second.closing.fatKg &&
       first.closing.storedEnergy b - opening.storedEnergy b == first.storedKcal
#guard let food : Intake := ⟨2000, 300, 3000⟩
       let thin := project { testBaseline with fatKg := 10 } food 1
       let heavier := project testBaseline food 1
       thin.leanTissueChangeKg < heavier.leanTissueChangeKg
#guard let b := testBaseline
       let food : Intake := ⟨2400, 100, 3500⟩
       (run b (State.rested b) (List.replicate 4 food)).getLast?.map (·.closing) == some (project b food 4)
#guard (suites.get.getD []).map (fun s => (studies s.train, studies s.test)) ==
  [(["Hall 2015", "DASH-Sodium"], ["Hall 2016", "Buga 2021"]),
   (["Hall 2015"], ["Hall 2016", "Buga 2021"]), (["Hall 2015"], ["Hall 2016", "Buga 2021"])]

#guard (suites.get.getD []).map (fun s => (Benchmark.score s.test).map fun score =>
    (decide (score.upper < score.baseline), decide (score.model < score.baseline))) ==
  [some (true, true), some (false, false), some (true, true)]

end NutriForm.Validation.FluidComposition
