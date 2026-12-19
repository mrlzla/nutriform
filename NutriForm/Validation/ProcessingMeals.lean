module
public import NutriForm.Food.Processing
public import NutriForm.Validation.Benchmark
public import NutriForm.Numbers

@[expose] public section
namespace NutriForm.Validation.ProcessingMeals
open Food.Processing Benchmark

/-- Ratio forecasts use assigned texture and offered densities, never grams
    consumed, eating duration, or test energy intake. -/
structure Menu where
  texture : Texture
  referenceED : Rat
  candidateED : Rat
  deriving Repr

structure Pair where
  cohort : String
  comparison : String
  menu : Menu
  referenceRate : Rat
  candidateRate : Rat
  referenceEnergy : Rat
  candidateEnergy : Rat
  deriving Repr

def pct (x : Rat) := 100*(x-1)

/-- Ratios of published group summaries, second diet relative to first.
    Multiple rows in each paper receive one study's weight in total. -/
def meals : List Pair := [
  ⟨"Heuven 2024","breakfast",⟨.harder,1.88,1.89⟩,73,53,773,669⟩,
  ⟨"Heuven 2024","lunch",⟨.harder,1.40,1.50⟩,64,44,660,621⟩,
  ⟨"Lasschuijt 2025","low density",⟨.harder,1.94,1.87⟩,34,24,710,570⟩,
  ⟨"Lasschuijt 2025","high density",⟨.harder,3.87,3.84⟩,32,26,1143,1104⟩,
  -- Teo's two directly published extreme arm means. Texture and processing both change.
  ⟨"Teo 2022","soft UPF to hard minimal",⟨.harder,1.23,1.11⟩,52.3,30.3,789.4,482.9⟩,
  -- Zijlstra measured rates at a separate session. Calories from grams times offered density.
  ⟨"Zijlstra 2010","luncheon meat",⟨.harder,2.59,2.66⟩,25,21,157*2.59,148*2.66⟩,
  ⟨"Zijlstra 2010","meat replacer",⟨.harder,1.02,1.03⟩,19,19,171*1.02,160*1.03⟩,
  ⟨"Zijlstra 2010","candy",⟨.harder,4.14,4.10⟩,8,8,143*4.14,138*4.10⟩]

/-- Cross-over menu contrasts across a longer window. The 2023 pilot excludes
    fixed snacks. The Restructure study reports rounded daily arm means. -/
def daily : List Pair := [
  ⟨"Lasschuijt 2023","minimal",⟨.harder,1,1⟩,52,30,2078,1892⟩,
  ⟨"Lasschuijt 2023","processed",⟨.harder,1,1⟩,61,31,2450,1501⟩]

def noRate (m : Menu) : Menu := {m with texture := .unchanged}

def predicted (m : Menu) (rate : Option Rat := none) : Option Rat := do
  guard (m.referenceED > 0 && m.candidateED > 0)
  let r := rate.getD (rateRatio m.texture)
  let y ← intakeRatio (← calibration) r (m.candidateED/m.referenceED)
  -- Convert only the Float power result at the benchmark boundary.
  let ratio ← CLI.parseRat y.toString
  return pct ratio

def energyRow (p : Pair) (useObservedRate := false) : Option Row := do
  guard (p.referenceRate > 0 && p.candidateRate > 0 && p.referenceEnergy > 0 && p.candidateEnergy > 0)
  let base ← predicted (noRate p.menu)
  let y ← predicted p.menu (if useObservedRate then some (p.candidateRate/p.referenceRate) else none)
  return ⟨p.cohort,p.comparison,pct (p.candidateEnergy/p.referenceEnergy),base,y,y,y⟩

def hardRate : Rat := pct (rateRatio .harder)

def rateRow (p : Pair) : Row :=
  ⟨p.cohort,p.comparison,pct (p.candidateRate/p.referenceRate),0,hardRate,hardRate,hardRate⟩

def rateAnchor : Row := ⟨"Bolhuis 2014","hard vs soft",hardRate,0,hardRate,hardRate,hardRate⟩

def rateSuite : Suite :=
  ⟨"Structure to rate","Eating rate change","pp","Unchanged rate","Hard/soft ratio",
    [rateAnchor],meals.map rateRow,
    "Texture manipulation varies between foods. Heuven includes water and Zijlstra uses a separate session."⟩

def karl : List Pair := [
  ⟨"Karl 2013","slower low ED",⟨.unchanged,1.2,1.2⟩,80,20,697,601⟩,
  ⟨"Karl 2013","slower high ED",⟨.unchanged,1.6,1.6⟩,80,20,999,733⟩,
  ⟨"Karl 2013","higher ED slow",⟨.unchanged,1.2,1.6⟩,20,20,601,733⟩,
  ⟨"Karl 2013","higher ED fast",⟨.unchanged,1.2,1.6⟩,80,80,697,999⟩]

def densityRows : List Pair := [
  ⟨"Lasschuijt 2025","fast texture",⟨.unchanged,1.94,3.87⟩,34,32,710,1143⟩,
  ⟨"Lasschuijt 2025","slow texture",⟨.unchanged,1.87,3.84⟩,24,26,570,1104⟩]

def resDaily : Option Row := do
  let pred ← predicted ⟨.harder,1.53,1.53⟩
  return ⟨"Restructure","two weeks",pct (2301/2671),0,pred,pred,pred⟩

def energySuites : Option (List Suite) := do
  let anchors ← karl.mapM (energyRow · true)
  let tests ← meals.mapM (energyRow · false)
  let densityTests ← densityRows.mapM (energyRow · false)
  let units := "pp of reference energy"
  let standard := fun r => {r with baseline := 0 : Row}
  -- Only the rate ratio was fitted on Bolhuis. The reported lunch contrast
  -- is shown on a normalized, equal-density scenario for the training ledger.
  let harder ← predicted ⟨.harder,1,1⟩
  let train := anchors ++ [Row.mk "Bolhuis 2014" "texture anchor" (-13) 0 harder harder harder]
  let reduced ← predicted ⟨.unchanged,1,0.75⟩
  return [
    ⟨"Density","High vs low energy density at matched texture",units,"No intake change",
      "Assigned-density elasticity",(anchors.drop 2).map standard,densityTests.map standard,
      "Same sandwich trial as two meal rows. Density range exceeds the oatmeal training range."⟩,
    ⟨"Meal","Harder vs softer meal intake",units,"Density alone","Texture plus density",
      train,tests,"Bolhuis anchors texture, Karl anchors energy response. No excluded rate enters the primary forecast."⟩,
    ⟨"Meal vs zero","Harder vs softer meal intake",units,"No intake change","Texture plus density",
      train.map standard,tests.map standard,"Same meals, different comparator."⟩,
    ⟨"Measured pace","Harder vs softer meal intake",units,"Density alone","Observed rate plus density",
      anchors,← meals.mapM (energyRow · true),
      "Diagnostic only. Most rates include grams consumed during the endpoint meal."⟩,
    ⟨"Daily","Harder vs softer daily intake",units,"No intake change","Meal rule extrapolated",
      train,(← daily.mapM (energyRow · false)) ++ [← resDaily],
      "One-day pilot and two-week menus. Reference and comparator served densities treated as matched."⟩,
    ⟨"Daily density","Two-day intake after lowering density",units,"No intake change","Density elasticity",
      (anchors.drop 2).map standard,[⟨"Rolls 2006","25% lower ED",-24,0,reduced,reduced,reduced⟩],
      "Normalized percent reported in the paper. No pace measurement required."⟩]

/-- Flood & Rolls 2007 Tables 2–3. Balanced male/female portions.
    Outcome is displacement of the subsequent entrée only. -/
def soupGrams : Rat := (396+527)/2
def soupEnergy : Rat := (129+172)/2
def soupDisplaced : Rat := 936-(704+658+677+654)/4
def byMass : Displacement := ⟨soupDisplaced/soupGrams,0⟩
def byEnergy : Displacement := ⟨0,soupDisplaced/soupEnergy⟩

def preloadRow (id label : String) (grams kcal displacement : Rat) : Row :=
  let pred := byMass.perGram*grams
  ⟨id,label,displacement,byEnergy.perKcal*kcal,pred,pred,pred⟩

def preloadSuite : Suite :=
  ⟨"Satiety","Main course kcal displaced after a served preload","kcal",
    "Fit per preload kcal","Fit per preload gram",
    [preloadRow "Soup 2007" "four soups averaged" soupGrams soupEnergy soupDisplaced],
    [preloadRow "Apple 2009" "whole" 266 128 (1024-709),
     preloadRow "Apple 2009" "puree" 266 128 (1024-800),
     preloadRow "Apple 2009" "juice with fiber" 266 123 (1024-866),
     preloadRow "Apple 2009" "juice" 266 125 (1024-890),
     preloadRow "Salad 2013" "fixed salad" 300 100 123],
    "Soup and apple 15 min, salad 20 min. Different cohorts in the same research group. The fixed-mass model cannot resolve food form."⟩

end NutriForm.Validation.ProcessingMeals
