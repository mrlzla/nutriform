module
public import NutriForm.Insulin.Plaque
public import NutriForm.Validation.Benchmark

@[expose] public section
namespace NutriForm.Validation.Plaque

abbrev Step := NutriForm.Insulin.Plaque.Step
abbrev State := NutriForm.Insulin.Plaque.State

structure Trial where
  study : String
  comparison : String
  years : Rat
  comparatorLdl : Rat
  activeLdl : Rat
  observed : Rat
  deriving Repr

def Trial.ldlExposureDifference (t : Trial) : Rat :=
  t.years * (t.activeLdl - t.comparatorLdl)

/-- One IVUS PAV contrast per independently randomized study. For SATURN and
REVERSAL the contrast subtracts reported arm summaries. -/
def training : List Trial :=
  [⟨"REVERSAL", "atorvastatin vs pravastatin", 3/2, 110, 79, -13/10⟩,
   ⟨"SATURN", "rosuvastatin vs atorvastatin", 2, 702/10, 626/10, -23/100⟩,
   ⟨"GLAGOV", "evolocumab vs placebo on statins", 78/52, 93, 366/10, -1⟩]

/-- Whole trials in acute MI, excluded from fitting and slope sensitivity. -/
def holdout : List Trial :=
  [⟨"PACMAN-AMI", "alirocumab vs placebo on high-intensity statins", 1, 744/10, 236/10, -121/100⟩,
   ⟨"HUYGENS", "evolocumab vs placebo on statins", 50/52, 872/10, 281/10, -168/100⟩]

/-- Least squares through zero, one observation per trial. A common residual
background drift cancels in the contrast. -/
def fitSlope (trials : List Trial) : Rat :=
  let cross := trials.map fun t => t.ldlExposureDifference * t.observed
  let squares := trials.map fun t => t.ldlExposureDifference * t.ldlExposureDifference
  cross.sum / squares.sum

def slope : Rat := fitSlope training

/-- Training median of the observed contrasts, which minimizes training MAE for
a constant prediction. -/
def baseline : Rat :=
  let observations := (training.map Trial.observed).mergeSort (· ≤ ·)
  observations[observations.length / 2]?.getD 0

def contrast (years comparatorLdl activeLdl : Rat) : Rat :=
  Insulin.Plaque.contrast slope years comparatorLdl activeLdl

def forecast (initialPav backgroundLossPpPerYear : Rat) (steps : List Step) : Option State :=
  Insulin.Plaque.simulate ⟨slope, backgroundLossPpPerYear⟩ initialPav steps

/-- A sensitivity envelope of center and leave-one-training-study-out slopes.
This interval reflects leverage among the training trials. -/
def sensitivitySlopes : List Rat :=
  slope :: training.map fun omitted =>
    fitSlope (training.filter fun trial => trial.study != omitted.study)

def row (t : Trial) : Benchmark.Row :=
  let predicted := contrast t.years t.comparatorLdl t.activeLdl
  let alternatives := sensitivitySlopes.map (· * t.ldlExposureDifference)
  ⟨t.study, t.comparison, t.observed, baseline, predicted,
    alternatives.foldl min predicted, alternatives.foldl max predicted⟩

def suite : Benchmark.Suite :=
  { name := "coronary-ivus-pav"
    endpoint := "Active minus comparator change from baseline in segment PAV"
    unit := "percentage points"
    baselineName := "Training median PAV contrast"
    mechanismName := "Linear time-integrated achieved LDL-C contrast"
    train := training.map row
    test := holdout.map row
    assumptions := "Trial-level randomized treatment contrasts with achieved LDL-C as an arm-level predictor. Final LDL-C proxies time-weighted LDL-C when needed. Sensitivity omits one training study at a time." }

def suites : List Benchmark.Suite := [suite]

def summary : String :=
  match Benchmark.score suite.test with
  | none => "Coronary IVUS PAV holdout: unavailable"
  | some score =>
    s!"Coronary IVUS PAV holdout ({score.nStudies} studies): " ++
    s!"mechanism MAE {score.model} pp, training-median baseline MAE {score.baseline} pp " ++
    s!"({score.conclusion})."

end NutriForm.Validation.Plaque
