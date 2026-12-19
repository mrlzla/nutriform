module
public import NutriForm.Food.Processing
public import NutriForm.Validation.Benchmark

/-! Carrageenan contrasts: fecal calprotectin in UC and a separate, approximate
    urinary test in healthy adults. The two endpoints are never pooled. -/
@[expose] public section
namespace NutriForm.Validation.ProcessingGut
open Food.Processing Benchmark

structure Exposure where
  agent : Agent
  mgPerDay : Rat
  days : Nat
  deriving Repr

def cumulative (e : Exposure) : Option Rat := do
  guard (e.mgPerDay ≥ 0 && e.days > 0)
  return e.mgPerDay*e.days

/-- A single positive-dose contrast identifies the response at that dose,
    but leaves a whole family of saturating curves. K=0 transfers a constant
    to positive doses. None is the proportional limit. -/
def extrapolate (anchorDose contrast dose : Rat) (k : Option Rat) : Option Rat := do
  guard (anchorDose > 0 && dose ≥ 0 && k.all (· ≥ 0))
  if dose == 0 then return 0
  match k with
  | none => return contrast*dose/anchorDose
  | some h => return contrast*dose*(h+anchorDose)/(anchorDose*(h+dose))

structure UCTrial where
  id : String
  activeDose : Rat
  activeEndpoint : Rat
  controlEndpoint : Rat
  deriving Repr

def UCTrial.observed (s : UCTrial) := s.activeEndpoint-s.controlEndpoint

/-- End-of-participation means, not paired changes. The first protocol
    titrated 100 to 200 mg/day. Sampling also occurred at relapse. -/
def capsules : UCTrial := ⟨"Bhattacharyya 2017",200,171,111⟩
def shake : UCTrial := ⟨"Laatikainen 2023",2000,287,241⟩

def row (train test : UCTrial) (nominalDose : Rat) (linear : Bool) : Option Row := do
  let k := if linear then none else some (0 : Rat)
  let y ← extrapolate nominalDose train.observed test.activeDose k
  let z ← extrapolate nominalDose train.observed test.activeDose none
  let b := train.observed
  return ⟨test.id,"carrageenan minus comparator",test.observed,0,y,min b z,max b z⟩

def calprotectin (train test : UCTrial) (linear : Bool) : Option Suite := do
  guard (train.id != test.id)
  let rule := if linear then "Proportional dose" else "Constant contrast"
  return ⟨"UC " ++ rule ++ " from " ++ train.id,"Terminal fecal calprotectin difference",
    "ug/g","No difference",rule,[← row train train train.activeDose linear],
    [← row train test train.activeDose linear],
    "Tiny UC studies. Dose, formulation, controls, follow-up and timing differ. Bounds span saturation models, not sampling error."⟩

/-- Wagner Supplement S2 exact means and Wellens Fig 4C approximate week-6
    medians after a two-week run-in. These are assay-specific readouts. -/
def wagner : Exposure := ⟨.carrageenan,500,14⟩
def wellens : Exposure := ⟨.carrageenan,375,28⟩
def wagnerControl : Rat := 147/10000
def wagnerActive : Rat := 196/10000
def foamControl : Rat := 41/10000
def foamActive : Rat := 55/10000
def readingError : Rat := 3/10000

inductive ScaleRule where
  | fixed | daily | cumulative
  deriving Repr, DecidableEq

def markerMultiplier (target : Exposure) (rule : ScaleRule) : Option Rat := do
  let source := wagner
  guard (target.agent == source.agent && target.mgPerDay ≥ 0 && target.days > 0)
  if target.mgPerDay == 0 then return 1
  let effect := wagnerActive/wagnerControl-1
  let scale ← match rule with
    | .fixed => some 1
    | .daily => some (target.mgPerDay/source.mgPerDay)
    | .cumulative => do pure ((← cumulative target)/(← cumulative source))
  return 1+effect*scale

def ratioBounds : Rat × Rat :=
  ((foamActive-readingError)/(foamControl+readingError),
   (foamActive+readingError)/(foamControl-readingError))

def urine (rule : ScaleRule) : Option Suite := do
  let y ← markerMultiplier wellens rule
  let x := wagnerActive/wagnerControl
  let name := match rule with
    | .fixed => "Fixed contrast"
    | .daily => "Daily dose"
    | .cumulative => "Cumulative dose"
  return ⟨"Urine " ++ name,"Active/control lactulose-mannitol readout","ratio",
    "No difference",name,[⟨"Wagner","healthy men",x,1,x,x,x⟩],
    [⟨"Wellens FOAM","healthy adults",foamActive/foamControl,1,y,y,y⟩],
    "Descriptive only. Means vs digitized medians, different collection protocols. Reading range reported separately."⟩

def suites : Option (List Suite) := do
  return [← calprotectin capsules shake false,← calprotectin capsules shake true,
    ← calprotectin shake capsules false,← calprotectin shake capsules true,
    ← urine .fixed,← urine .daily,← urine .cumulative]

end NutriForm.Validation.ProcessingGut
