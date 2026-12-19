module
public import NutriForm.Validation.ProcessingTrials
public import NutriForm.Validation.ProcessingMeals
public import NutriForm.Validation.ProcessingGut
public import NutriForm.Validation.FryingTransfer

@[expose] public section
namespace NutriForm.Validation.UPF
open Benchmark ProcessingMeals Food.Processing

/-- Predict an intervention relative to an observed reference meal. A
    first-course scenario can optionally be layered on the main course.
    This composition is exploratory and has no joint validation cohort. -/
structure Meal where
  rateRatio : Rat
  densityOnly : Rat
  withTexture : Rat
  predictedGrams : Rat
  massScenario : Rat
  energyScenario : Rat
  deriving Repr

def forecast (menu : Menu) (referenceKcal preloadGrams preloadKcal : Rat) : Option Meal := do
  guard (referenceKcal > 0)
  let fixed := referenceKcal * (1+(← predicted (noRate menu))/100)
  let meal := referenceKcal * (1+(← predicted menu)/100)
  guard (fixed > 0 && meal > 0)
  let x := Course.mk preloadGrams preloadKcal meal
  let a ← courseIntake x byMass
  let b ← courseIntake x byEnergy
  return ⟨rateRatio menu.texture,fixed,meal,meal/menu.candidateED,a+preloadKcal,b+preloadKcal⟩

/-- A stronger density comparator keeps eaten grams constant. This is
    different from keeping energy constant. -/
def densityControl : Option Suite := do
  let add := fun (p : Pair) => do
    let r ← energyRow p
    pure {r with baseline := pct (p.menu.candidateED/p.menu.referenceED)}
  return ⟨"Density vs fixed mass","High vs low energy density at matched texture",
    "pp of reference energy","Fixed grams","Assigned-density elasticity",
    ← (karl.drop 2).mapM add,← densityRows.mapM add,
    "Same held-out sandwich trial as Density. The constant-grams rule uses served density only."⟩

def restricted : Option Suite := do
  let some all := (← energySuites).find? (·.name == "Meal") | none
  let test := all.test.filter (·.study != "Teo 2022")
  return {all with
    name := "Meal without Teo", test,
    assumptions := "Sensitivity omitting the contrast that changes both processing class and texture."}

/-- Hold texture fixed while removing the contribution of density, or
    reuse the original hard-meal percentage without estimating an elasticity. -/
def mealControls : Option (List Suite) := do
  let some all := (← energySuites).find? (·.name == "Meal") | none
  let speed ← predicted ⟨.harder,1,1⟩
  let arm := fun (control : Rat) (r : Row) => {r with baseline := control}
  let against := fun (name : String) (control : Rat) =>
    {all with
     name := "Meal vs " ++ name
     baselineName := name
     train := all.train.map (arm control)
     test := all.test.map (arm control)
     assumptions := "Same eight held-out contrasts. Only the reference rule changes. Training rows include separate factorial manipulations."}
  return [against "texture alone" speed,against "Bolhuis contrast" (-13)]

def noDisplacement : Suite :=
  let reset := fun (r : Row) => {r with baseline := 0}
  {preloadSuite with
    name := "Satiety vs none",baselineName := "Zero displacement",
    train := preloadSuite.train.map reset,test := preloadSuite.test.map reset}

def mixedOnly : Option Suite := do
  let s ← FryingTransfer.suite
  let mix ← s.test.mapM fun r => do
    let a ← FryingTransfer.excluded.find? (fun x => x.group == r.study && x.item == r.arm)
    let b ← mixedPolarPct a.initial a.bath a.fraction
    pure {r with baseline := b}
  return {s with name := "TPC vs mixing",baselineName := "Uncalibrated mixing",test := mix}

/-- A suite's individual rows and alternative comparators do not count as
    independent replications. No cross-endpoint combined score. -/
def suites : Option (List Suite) := do
  let all := [ProcessingTrials.intake,rateSuite] ++ (← energySuites) ++ (← mealControls) ++
    [← densityControl,← restricted,preloadSuite,noDisplacement,← FryingTransfer.suite,← mixedOnly] ++
    (← ProcessingGut.suites)
  guard (all.all Suite.valid && (all.map (·.name)).eraseDups.length == all.length)
  return all

end NutriForm.Validation.UPF
