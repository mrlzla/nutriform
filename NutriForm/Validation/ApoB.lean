module
public import NutriForm.Insulin.ApoB
public import NutriForm.Validation.Benchmark

/-! Different questions: observed young-adult burden in CARDIA, prediction
of a treatment contrast in coronary imaging, and transport of aggregate
coronary hazard ratios. No personal event probability is inferred. -/
@[expose] public section
namespace NutriForm.Validation.ApoB
open Insulin.ApoB Benchmark

structure Quartile where
  medianArea : Rat
  events : Nat
  personYears : Rat
  deriving Repr

def Quartile.rate (q : Quartile) : Rat := 1000*q.events/q.personYears

/-- CARDIA, Tables 1–2. Spline-based exposure over the same 22 years for
all groups. Counts and person-time are observed after age 40. -/
def cardia : List Quartile :=
  [⟨15196/10,36,216328/10⟩,⟨17364/10,39,212367/10⟩,
   ⟨19167/10,64,207043/10⟩,⟨21664/10,102,205291/10⟩]

def exposureYears : Rat := 22
def exposureSD : Rat := 2875/10
def adjustedHR : Rat := 130/100

/-- One-year ApoB and CHD composite hazard ratios from Thanassoulis et al.
Table 1. Follow-up durations from Khan et al. Table 1. -/
structure Trial where
  id : String
  control : Rat
  treated : Rat
  years : Rat
  hr : Rat
  deriving Repr

def earlier : List Trial :=
  [⟨"4S",117,81,54/10,66/100⟩,⟨"LIPID",134,104,61/10,76/100⟩,
   ⟨"AFCAPS/TexCAPS",123,96,52/10,63/100⟩,⟨"HPS",120,84,5,76/100⟩]

def later : List Trial :=
  [⟨"CARDS",111,80,39/10,63/100⟩,⟨"SPARCL",130,81,49/10,80/100⟩,
   ⟨"JUPITER",105,71,19/10,56/100⟩]

structure Exposure where
  gap : Rat
  years : Rat
  deriving Repr

def Trial.x (t : Trial) : Exposure := ⟨t.control-t.treated,t.years⟩

/-- none uses concentration difference only. some onset includes duration. -/
def feature (onset : Option Rat) (x : Exposure) : Option Rat := do
  guard (x.gap ≥ 0 ∧ x.years > 0)
  match onset with
  | none => return x.gap
  | some ramp => gapArea x.gap x.years ramp

/-- Fit HR = 1 - slope × exposure by equal-trial least squares over the
observed range. No treatment difference anchors the HR at 1. -/
def fit (onset : Option Rat) (ts : List Trial) : Option (Exposure → Option Rat) := do
  let xs ← ts.mapM fun t => feature onset t.x
  let den := (xs.map (· ^ 2)).sum
  guard (0 < den)
  let k := (List.zipWith (fun x t => x*(1-t.hr)) xs ts).sum / den
  return fun x => do
    let pred := 1-k*(← feature onset x)
    guard (0 < pred)
    return pred

/-- Refit both rules on identical source trials. The early and slow
onset scenarios are also refitted before the test inputs are seen. -/
def fitted (train : List Trial) : Option (Trial → Option Row) := do
  let baseline ← fit none train
  let primary ← fit (some 0) train
  let gradual ← fit (some 1) train
  return fun t => do
    let a ← baseline t.x
    let b ← primary t.x
    let c ← gradual t.x
    return ⟨t.id,"statin vs control",t.hr,a,b,min b c,max b c⟩

def trialSuite : Option Suite := do
  let predict ← fitted earlier
  return ⟨"ApoB duration","Trial-level CHD hazard ratio","HR",
    "One-year ApoB difference","ApoB difference × follow-up",
    ← earlier.mapM predict,← later.mapM predict,
    "Aggregate comparison, variable CHD composites. Approximate exposure using a sustained gap. Alternative refits a one-year linear onset."⟩

def rotation : Option Scores := do
  let all := earlier ++ later
  let rows ← all.mapM fun t => do
    let predict ← fitted (all.filter (·.id != t.id))
    predict t
  score rows

namespace Imaging
/-- GLAGOV Table 2, on-treatment ApoB and 76 treatment weeks. The PAV
contrast is measured at follow-up. PACMAN-AMI Tables 2 and 3 supply the
independent one-year test. Positive gap means less exposure in treatment. -/
def glagov : Exposure := ⟨(835-424)/10,76/52⟩
def pacman : Exposure := ⟨(726-323)/10,1⟩
def glagovPav : Rat := -1
def pacmanPav : Rat := -121/100

def predict (x : Exposure) (onset : Option Rat) : Option Rat := do
  let anchor ← feature onset glagov
  guard (0 < anchor)
  return glagovPav*(← feature onset x)/anchor

def row (id : String) (x : Exposure) (y : Rat) : Option Row := do
  let a ← predict x none
  let b ← predict x (some 0)
  let c ← predict x (some (1/4))
  return ⟨id,"add-on vs statin control",y,a,b,min b c,max b c⟩

def suite : Option Suite := do
  let training ← row "GLAGOV" glagov glagovPav
  let test ← row "PACMAN-AMI" pacman pacmanPav
  return ⟨"ApoB plaque contrast","Change in coronary percent atheroma volume","percentage points",
    "Achieved ApoB gap","Achieved ApoB gap × treatment years",[training],[test],
    "Same trials as two of the LDL-C imaging rows. On-treatment concentrations approximate time averages. Bounds vary onset from immediate to three months."⟩
end Imaging

def suites : Option (List Suite) := do
  return [← trialSuite, ← Imaging.suite]

end NutriForm.Validation.ApoB
