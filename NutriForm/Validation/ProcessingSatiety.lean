module
public import NutriForm.Validation.ProcessingMeals
public import NutriForm.Insulin.Matrix
meta import NutriForm.Food.Processing
meta import NutriForm.Insulin.Matrix
meta import NutriForm.Validation.Benchmark
meta import NutriForm.Validation.ProcessingMeals

@[expose] public section
namespace NutriForm.Validation.ProcessingSatiety
open Benchmark

inductive Form
  | solid | puree | drink | mixed
  deriving Repr, DecidableEq

/-- Displacement is control entrée energy minus intervention entrée energy.
    Scheduled first-course comparisons use the acute model directly. -/
structure Preload where
  study : String
  arm : String
  form : Form
  minutes : Nat
  energy : Rat
  displaced : Rat
  deriving Repr

/-- Apple 2009, Tables 1 and 3. Soup 2007, Tables 2 and 3. -/
def anchors : List Preload :=
  [⟨"Apple 2009","apple segments",.solid,15,128,1024-709⟩,
   ⟨"Apple 2009","applesauce",.puree,15,128,1024-800⟩,
   ⟨"Apple 2009","juice with fiber",.drink,15,123,1024-866⟩,
   ⟨"Apple 2009","juice",.drink,15,125,1024-890⟩,
   ⟨"Soup 2007","four soups averaged",.mixed,15,
     ProcessingMeals.soupEnergy,ProcessingMeals.soupDisplaced⟩]

/-- Displacement per preload kcal, pooled within each assigned physical form. -/
def compensation (form : Form) : Rat :=
  let rows := anchors.filter (·.form == form)
  (rows.map Preload.displaced).sum / (rows.map Preload.energy).sum

def acute (p : Preload) : Rat := compensation p.form * p.energy

/-- Houchins Table 2 reports energy including the 400 kcal preload.
    The no-preload baseline is paired to the corresponding intervention period.
    The salad is the same contrast as in the original soup transfer. -/
def firstCourses : List Preload :=
  [⟨"Houchins 2013","solid fruit",.solid,0,400,821-(678-400)⟩,
   ⟨"Houchins 2013","juice",.drink,0,400,785-(891-400)⟩,
   ⟨"Salad 2013","fixed salad",.solid,20,100,123⟩]

def acuteRow (p : Preload) : Row :=
  let y := acute p
  ⟨p.study,p.arm,p.displaced,ProcessingMeals.byEnergy.perKcal*p.energy,y,y,y⟩

def formSuite : Suite :=
  ⟨"Preload form","Main course kcal displaced after a fixed first course","kcal",
    "Soup kcal calibration","Form-specific kcal calibration",
    anchors.map acuteRow,firstCourses.map acuteRow,
    "Apple and soup coefficients transfer to immediate fruit and a 20-minute solid salad. Dose response is linear."⟩

/-- Rat conversion preserves the native kJ differences in Chungchunlam's tables. -/
def drinkPair (minutes : Nat) (water carb whey : Rat) : List Preload :=
  let study := "Chungchunlam 2012"
  let time := s!" at {minutes} min"
  [⟨study,"maltodextrin" ++ time,.drink,minutes,1370.4/4.184,(water-carb)/4.184⟩,
   ⟨study,"whey" ++ time,.drink,minutes,1333/4.184,(water-whey)/4.184⟩]

/-- Almiron-Roig et al. (2009), abstract, and Chungchunlam (2012), thesis
    Chapter 3, Tables 3.1 and 3.5. Both use a water control. -/
def delayedMeals : List Preload :=
  [⟨"Almiron-Roig 2009","fiber-enriched drinking yogurt",.drink,60,111,602-490⟩,
   ⟨"Almiron-Roig 2009","regular drinking yogurt",.drink,60,111,602-495⟩,
   ⟨"Almiron-Roig 2009","banana",.solid,60,111,602-520⟩,
   ⟨"Almiron-Roig 2009","crackers",.solid,60,111,602-533⟩] ++
  drinkPair 30 2852.7 2289 2209 ++ drinkPair 60 3251.6 2611.4 2387.7 ++
  drinkPair 120 3300.1 2852.6 2431

/-- Apple MRI gastric half-times and their reported SEMs. A mixed course
    has no assigned timing curve. It only occurs in the calibration ledger. -/
def halfTime (form : Form) : Option (Rat × Rat) :=
  match form with
  | .solid => some (Insulin.Matrix.halfEmptyingMinutes .wholeFruit,3.3)
  | .puree => some (Insulin.Matrix.halfEmptyingMinutes .blendedFruit,2.8)
  | .drink => some (Insulin.Matrix.halfEmptyingMinutes .juice,2.9)
  | .mixed => none

/-- Test the assumption that displacement at later times is proportional
    to the retained gastric fraction, normalized to the acute calibration. -/
def retention (halfMinutes : Rat) (atMinutes : Nat) : Rat :=
  let retained := fun t => 1 - Insulin.Matrix.gastricDelivered halfMinutes t
  retained (max 15 atMinutes) / retained 15

def timedRow (p : Preload) : Row :=
  let base := acute p
  let (y, lo, hi) := match halfTime p.form with
    | none => (base,base,base)
    | some (halfMinutes, sem) =>
      (base * retention halfMinutes p.minutes,
       base * retention (halfMinutes-sem) p.minutes,
       base * retention (halfMinutes+sem) p.minutes)
  ⟨p.study,p.arm,p.displaced,base,y,lo,hi⟩

def timeSuite : Suite :=
  ⟨"Preload timing","Main course kcal displaced after a timed snack","kcal",
    "Form without timing","Form with gastric retention",
    anchors.map timedRow,delayedMeals.map timedRow,
    "Apple MRI half-times are transferred to other foods as a hypothesis. Bounds vary half-time by one reported SEM."⟩

def fullCompensationSuite : Suite :=
  let compare (p : Preload) := {timedRow p with baseline := p.energy}
  {timeSuite with
    name := "Preload timing vs full compensation"
    baselineName := "Preload kcal"
    train := anchors.map compare
    test := delayedMeals.map compare}

def suites : Option (List Benchmark.Suite) := do
  let results := [formSuite,timeSuite,fullCompensationSuite]
  guard (results.all Suite.valid)
  return results

#guard compensation .solid == (315/128 : Rat)
#guard compensation .drink == (292/248 : Rat)
#guard acute ⟨"example","example",.mixed,15,ProcessingMeals.soupEnergy,0⟩ ==
  ProcessingMeals.soupDisplaced
#guard retention 38 15 == 1
#guard retention 38 60 > retention 38 120
#guard suites.isSome
#guard ((score formSuite.test).map Scores.nStudies) == some 2
#guard ((score timeSuite.test).map Scores.nRows) == some 10

end NutriForm.Validation.ProcessingSatiety
