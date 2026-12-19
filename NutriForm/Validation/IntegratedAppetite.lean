module
public import NutriForm.Validation.Interactions
public import NutriForm.Validation.Benchmark
meta import NutriForm.Validation.Interactions
meta import NutriForm.Validation.Benchmark

/-! Controlled whey-preload challenges with gastric and endocrine measurements,
subjective hunger, and observed subsequent buffet intake from the same visits.
The embedded observations are published arm means. -/
@[expose] public section
namespace NutriForm.Validation.IntegratedAppetite
open Benchmark

inductive Time
  | minute60 | minute180
  deriving Repr, DecidableEq

def Time.minutes : Time → Nat
  | .minute60 => 60
  | .minute180 => 180

structure Signals where
  retainedPct : Rat
  ghrelinPgMl : Rat
  cckPmolL : Rat
  glp1PmolL : Rat
  deriving Repr

structure Sample extends Signals where
  hungerMm : Rat
  deriving Repr

structure Visit where
  label : String
  drinkKcal : Rat
  early : Sample
  late : Sample
  buffetKcal : Rat
  deriving Repr

def Visit.at (visit : Visit) : Time → Sample
  | .minute60 => visit.early
  | .minute180 => visit.late

structure Contrast where
  study : String
  group : String
  control : Visit
  treatment : Visit
  deriving Repr

/-- ACTRN12611000706976, young adults. Gastric retention is 100 minus
Table 1 emptying. GLP-1 at 60 min comes from Table 2C. See the accompanying
source notes for points digitized from the article figures. -/
def calibration : List Contrast :=
  let study := "Whey dose by sex (ACTRN12611000706976)"
  let men : Visit := ⟨"control",2,⟨⟨5,1800,4.4,23⟩,52⟩,⟨⟨0,2000,4.0,23⟩,74⟩,1342⟩
  let women : Visit := ⟨"control",2,⟨⟨7,1350,2.4,17.2⟩,43⟩,⟨⟨1,1400,2.2,17⟩,66⟩,822⟩
  [⟨study,"young men",men,⟨"30 g whey",120,⟨⟨28,1400,6.6,35⟩,39⟩,⟨⟨2,1950,4.2,35⟩,66⟩,1110⟩⟩,
   ⟨study,"young men",men,⟨"70 g whey",280,⟨⟨51,1200,7.8,39.1⟩,47⟩,⟨⟨14,1250,6.1,46⟩,60⟩,1160⟩⟩,
   ⟨study,"young women",women,⟨"30 g whey",120,⟨⟨35,1100,4.1,22.5⟩,36⟩,⟨⟨0,1300,2.7,22⟩,64⟩,815⟩⟩,
   ⟨study,"young women",women,⟨"70 g whey",280,⟨⟨63,1050,4.6,24.7⟩,39⟩,⟨⟨25,900,4.5,28⟩,55⟩,735⟩⟩]

/-- The younger and older men in the 2020 analysis (ACTRN12614000846628)
were reported separately in 2018. Their contrasts belong to one held-out
study. The controls and outcomes use means from the corresponding age group. -/
def holdout : List Contrast :=
  let study := "Macronutrient substitution by age (ACTRN12614000846628)"
  let young : Visit := ⟨"control",2,⟨⟨4,1950,1.2,20⟩,45⟩,⟨⟨1,2081,1.1,19⟩,79⟩,1218⟩
  let old : Visit := ⟨"control",2,⟨⟨2,1800,2.0,15⟩,38⟩,⟨⟨0,2069,1.8,16⟩,56⟩,972⟩
  [⟨study,"young men",young,⟨"P280",280,⟨⟨43,1450,3.0,29⟩,34⟩,⟨⟨7,1295,2.5,32⟩,60⟩,1118⟩⟩,
   ⟨study,"young men",young,⟨"M280",280,⟨⟨23,1350,2.4,19⟩,40⟩,⟨⟨1,2029,1.6,25⟩,66⟩,1193⟩⟩,
   ⟨study,"young men",young,⟨"M504",504,⟨⟨53,1300,2.8,27⟩,42⟩,⟨⟨11,1245,2.5,31⟩,65⟩,1143⟩⟩,
   ⟨study,"older men",old,⟨"P280",280,⟨⟨39,1400,3.1,28⟩,37⟩,⟨⟨11,1302,3.0,35⟩,53⟩,1020⟩⟩,
   ⟨study,"older men",old,⟨"M280",280,⟨⟨14,1450,2.7,18⟩,38⟩,⟨⟨0,2091,1.9,21⟩,55⟩,1026⟩⟩,
   ⟨study,"older men",old,⟨"M504",504,⟨⟨44,1350,3.2,26⟩,34⟩,⟨⟨15,1254,3.0,33⟩,58⟩,957⟩⟩]

def Contrast.label (c : Contrast) : String := c.group ++ ", " ++ c.treatment.label

def Contrast.hungerSuppression (c : Contrast) (time : Time) : Rat :=
  (c.control.at time).hungerMm - (c.treatment.at time).hungerMm

def Contrast.intakeSuppression (c : Contrast) : Rat := c.control.buffetKcal - c.treatment.buffetKcal

def Contrast.extraKcal (c : Contrast) : Rat := c.treatment.drinkKcal - c.control.drinkKcal

structure SignalsContrast where
  retentionFractionChange : Rat
  hormoneIndex : Rat
  deriving Repr

/-- The hormone index is the mean of three signed fractional responses versus
controls at the same clock time. Higher CCK and GLP-1 and lower ghrelin give
positive values. The relative scaling is a modeling assumption. -/
def Signals.contrast (control treatment : Signals) : Option SignalsContrast := do
  guard (control.ghrelinPgMl > 0 && control.cckPmolL > 0 && control.glp1PmolL > 0)
  return ⟨(treatment.retainedPct - control.retainedPct) / 100,
    ((1 - treatment.ghrelinPgMl / control.ghrelinPgMl) +
      (treatment.cckPmolL / control.cckPmolL - 1) +
      (treatment.glp1PmolL / control.glp1PmolL - 1)) / 3⟩

def Contrast.signals (c : Contrast) (time : Time) : Option SignalsContrast :=
  (c.control.at time).toSignals.contrast (c.treatment.at time).toSignals

inductive Inputs
  | gastric | hormonal | joint
  deriving Repr, DecidableEq

def Inputs.design (inputs : Inputs) (x : SignalsContrast) : List Rat :=
  match inputs with
  | .gastric => [x.retentionFractionChange]
  | .hormonal => [x.hormoneIndex]
  | .joint => [x.retentionFractionChange,x.hormoneIndex]

structure Fit where
  inputs : Inputs
  hungerWeights : List Rat
  kcalPerMm : Rat
  kcalPerPreloadKcal : Rat
  deriving Repr

def times : List Time := [.minute60,.minute180]

/-- Fit the two links on training contrasts. The intake coefficient uses
observed late hunger strictly within the training study. -/
def fit (inputs : Inputs) (train : List Contrast) : Option Fit := do
  let snapshots := train.flatMap fun c => times.map fun t => (c,t)
  let design ← snapshots.mapM fun (c,t) => inputs.design <$> c.signals t
  let hungerWeights ← Interactions.leastSquares design
    (snapshots.map fun (c,t) => c.hungerSuppression t)
  let energyY := train.map Contrast.intakeSuppression
  let some [kcalPerMm] := Interactions.leastSquares
      (train.map fun c => [c.hungerSuppression .minute180]) energyY | none
  let some [kcalPerPreloadKcal] := Interactions.leastSquares
      (train.map fun c => [c.extraKcal]) energyY | none
  return ⟨inputs,hungerWeights,kcalPerMm,kcalPerPreloadKcal⟩

/-- Measured-predictor conditional forecast of hunger suppression in mm. -/
def Fit.hunger (f : Fit) (controlHungerMm : Rat) (x : SignalsContrast) : Rat :=
  max (controlHungerMm - 100) <| min controlHungerMm <|
    Interactions.dot (f.inputs.design x) f.hungerWeights

/-- Conditional forecast of the next buffet's energy displacement in kcal.
This accepts gastric retention and hormone readings from before the buffet. -/
def Fit.intake (f : Fit) (controlHungerMm controlBuffetKcal : Rat) (x : SignalsContrast) : Rat :=
  min controlBuffetKcal (f.kcalPerMm * f.hunger controlHungerMm x)

/-- Held-out hunger is an outcome only. The reference control hunger defines
what a zero contrast means and bounds plausible VAS predictions. -/
def hungerPrediction (f : Fit) (c : Contrast) (time : Time) : Option Rat := do
  return f.hunger (c.control.at time).hungerMm (← c.signals time)

def intakePrediction (f : Fit) (c : Contrast) : Option Rat := do
  return f.intake c.control.late.hungerMm c.control.buffetKcal (← c.signals .minute180)

def bounds (predictions : List Rat) (center : Rat) : Rat × Rat :=
  (predictions.foldl min center, predictions.foldl max center)

def hungerRows (center : Fit) (scenarios : List Fit) (contrasts : List Contrast) : Option (List Row) :=
  List.flatten <$> contrasts.mapM fun c => times.mapM fun t => do
    let prediction ← hungerPrediction center c t
    let (lo,hi) := bounds (← scenarios.mapM (hungerPrediction · c t)) prediction
    return ⟨c.study, s!"{c.label}, {t.minutes} min", c.hungerSuppression t, 0, prediction, lo, hi⟩

def intakeRows (center : Fit) (scenarios : List Fit) (contrasts : List Contrast) : Option (List Row) :=
  contrasts.mapM fun c => do
    let prediction ← intakePrediction center c
    let (lo,hi) := bounds (← scenarios.mapM (intakePrediction · c)) prediction
    return ⟨c.study, c.label, c.intakeSuppression, 0, prediction, lo, hi⟩

/-- Leave one dose-by-sex contrast out of calibration at a time, keeping
both times together. The resulting range is a sensitivity scenario. -/
def calibrationScenarios (inputs : Inputs) : Option (List Fit) :=
  calibration.zipIdx.mapM fun (_,i) => fit inputs (calibration.eraseIdx i)

def suites : Option (List Suite) := do
  let center ← fit .joint calibration
  let scenarios ← calibrationScenarios .joint
  return [
    ⟨"Integrated appetite: hunger", "Within-group suppression of hunger by preload", "VAS mm",
      "No hunger change", "Gastric retention and three-hormone index",
      ← hungerRows center scenarios calibration, ← hungerRows center scenarios holdout,
      "Two time points per arm. Group means. Scenario bounds omit one calibration arm contrast."⟩,
    ⟨"Integrated appetite: buffet intake", "Within-group suppression of next-meal energy", "kcal",
      "No intake change", "Intake predicted via inferred hunger",
      ← intakeRows center scenarios calibration, ← intakeRows center scenarios holdout,
      "Pre-buffet predictors from the held-out study. Scenario bounds omit one calibration arm contrast."⟩]

/-- Ablate an input channel without reusing any held-out outcomes in training. -/
def ablation (inputs : Inputs) : Option (Scores × Scores) := do
  let f ← fit inputs calibration
  return (← score (← hungerRows f [] holdout), ← score (← intakeRows f [] holdout))

/-- Useful comparisons with measured post-preload hunger and with the change
in preload energy as the sole predictor. The same training study fits both. -/
def intakeComparators : Option (Scores × Scores) := do
  let f ← fit .joint calibration
  let rows ← intakeRows f [] holdout
  let compare := fun (predict : Contrast → Rat) => score (List.zipWith (fun c row =>
    let y := min c.control.buffetKcal (predict c)
    { row with predicted := y, low := y, high := y }) holdout rows)
  return (← compare (fun c => f.kcalPerMm * c.hungerSuppression .minute180),
    ← compare (fun c => f.kcalPerPreloadKcal * c.extraKcal))

#guard (suites.map fun ss => ss.length) == some 2
#guard suites.any (·.all Suite.valid)
#guard (suites.bind fun ss => ss.mapM (fun s => (·.2.nRows) <$> assess s)) == some [12,6]
#guard (⟨0,0,1,1⟩ : Signals).contrast ⟨0,1,1,1⟩ |>.isNone

#guard (do
  let f ← fit .joint calibration
  let c ← holdout.head?
  let edited := { c with treatment := { c.treatment with
    late := { c.treatment.late with hungerMm := 0 }, buffetKcal := 0 } }
  return intakePrediction f c == intakePrediction f edited) == some true

end NutriForm.Validation.IntegratedAppetite
