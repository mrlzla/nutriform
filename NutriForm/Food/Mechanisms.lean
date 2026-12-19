module
public import NutriForm.Food.Composition

/-! Separate endpoints. Only an explicit uptake scenario enters the insulin model. -/
@[expose] public section
namespace NutriForm.Food

/-- Vitamin A activity in µg RAE for carotenoids in food. -/
def retinolActivity (retinol betaCarotene alphaCarotene betaCryptoxanthin : Rat) :=
  retinol + betaCarotene/12 + (alphaCarotene + betaCryptoxanthin)/24

/-- Dietary folate equivalents in µg when folic acid is taken with food. -/
def folateEquivalent (natural folicAcid : Rat) := natural + folicAcid / (6/10)

/-- Scenario for reduced ascorbate in opened juice, not total vitamin C.
Johnston & Bowling (2002), PMID 11985409. -/
def reducedAscorbate (initialMg : Rat) (daysOpen : Nat) := initialMg * (98/100)^daysOpen

/-- One-parameter saturating response, fit only to the 500 mg oral ascorbate
study dose (Levine et al., 1996, Table 2). -/
def vitaminCFraction (mg : Rat) : Rat := 36500 / (36500 + 27 * mg)

/-- Inulin only. Boets et al. (2015), PMID 26516911. Scaling the 15 g
anchor to another dose is a scenario, not an observed dose-response. -/
structure Acids where
  acetate : Rat
  propionate : Rat
  butyrate : Rat
  deriving Repr, DecidableEq

def colonic (inulinGrams : Rat) : Acids :=
  ⟨137 * inulinGrams/15, 11 * inulinGrams/15, 20 * inulinGrams/15⟩

def systemic (a : Acids) : Acids :=
  ⟨a.acetate*4/10, a.propionate/10, a.butyrate/20⟩

/-- Apparent disappearance, high-fiber diet in PMID 6269418. -/
def fiberFractions (hemicellulose cellulose lignin : Rat) :=
  digestFiber [⟨hemicellulose,88/100⟩,⟨cellulose,42/100⟩,⟨lignin,18/100⟩]

/-- A single proportional exposure readout, calibrated to 222 mg hesperidin
in 500 mL commercial juice. Output in µmol/L peak hesperetin metabolites. -/
def hesperetinPeak (hesperidinMg : Rat) := (46/100) * hesperidinMg / 222

/-- A vitamin is a nutrient family. Native measures are deliberately distinct. -/
def vitaminKeys : List String :=
  ["a-rae","a-re","b1","b2","b3","b5","b6","b7","b9","b9-dfe","b12","c","d","d2","d3",
   "a103","e-alpha","e-total","k1","k2-mk4","k-total"]

def keyLabel : String → String
  | "a-rae" => "A (RAE)" | "a-re" => "A (RE)"
  | "b1" => "B1 thiamin" | "b2" => "B2 riboflavin" | "b3" => "B3 niacin"
  | "b5" => "B5 pantothenate" | "b6" => "B6" | "b7" => "B7 biotin"
  | "b9" => "B9 folate" | "b9-dfe" => "B9 (DFE)" | "b12" => "B12"
  | "c" => "C" | "d" => "D" | "d2" => "D2" | "d3" => "D3"
  | "a103" => "D3 equivalents" | "e-alpha" => "E alpha-tocopherol"
  | "e-total" => "E total" | "k1" => "K1" | "k2-mk4" => "K2 MK-4" | "k-total" => "K total"
  | k => k

/-- Sum only compatible amounts. Missing components leave a known subtotal,
not an assertion about the full meal. -/
structure Tally where
  subtotal : Rat := 0
  unknown : Nat := 0
  estimated : Bool := false
  deriving Repr, DecidableEq

def tally (ps : List Profile) (k : String) (u : Measure) : Tally :=
  ps.foldl (fun t p =>
    match p.read k u with
    | .value x => {t with subtotal := t.subtotal + x}
    | .estimate x => {t with subtotal := t.subtotal + x, estimated := true}
    | _ => {t with unknown := t.unknown + 1}) {}

open Insulin

/-- Sugar-only bridge. Never substitute total carbohydrate for available sugar
when the component analysis is absent. Use the same denominator for rounding-
sensitive glucose, fructose and sucrose proportions. -/
def sugarDose (p : Profile) : Option (Rat × Rat) := do
  let g ← (p.read "glucose" .g).numeric
  let f ← (p.read "fructose" .g).numeric
  let s ← (p.read "sucrose" .g).numeric
  let total := g + f + s
  guard (0 < total)
  return (total, (f+s/2) / total)

/-- Timing uses the ingested form and serving-specific amounts. Additional
absorption coefficients can change the curve, never the dose. -/
def curve (p : Profile) (form : Matrix.Form) (dose : Rat) (terms : List Term) :
    Option Matrix.Absorption := do
  let fraction ← uptake p 1 terms
  let h := Matrix.halfEmptyingMinutes form
  let deliveries := [0,1,2,3].map fun bin =>
    let start : Rat := (bin : Nat) * Matrix.binMinutes
    dose * (Matrix.gastricDelivered h (start+Matrix.binMinutes) -
      Matrix.gastricDelivered h start)
  return Matrix.run fraction ⟨dose,0⟩ deliveries

def Profile.toFood (p : Profile) (form : Matrix.Form) (terms : List Term) :
    Option (Integration.Food × Rat) := do
  let (dose,share) ← sugarDose p
  let a ← curve p form dose terms
  return (⟨p.id,share,a.bins.sum / dose⟩,dose)

/-- Match *reported total sugars* for nutritional comparisons even where
individual sugar concentrations are missing. -/
def Profile.atSugars (p : Profile) (grams : Rat) : Option Profile := do
  let value ← (p.read "sugars" .g).numeric
  guard (0 < value ∧ 0 < grams)
  p.portion (p.basis * grams / value)

/-- Vitamin C, mg estimated from a single dose. -/
def availableC (dose : Rat) := dose * vitaminCFraction dose

namespace Challenge
/-- Hypotheses calibrated to one whole-juice Cmax contrast. The coefficients
encode an attribution assumption, not isolated bioactive effects. -/
def slope := Matrix.peakSlope * Matrix.firstDelivery Matrix.highPressureOrangeJuice
def fullDrop := -Matrix.hppHoldout.observed
def trainingDose : Rat := 25
def testDose : Rat := 246/10
def observedDrop : Rat := (1216-1193)/10

def coefficient (dose : Rat) : Option Rat :=
  if dose > 0 then some (fullDrop / (trainingDose * slope * dose)) else none

def prediction (trainAmount testAmount : Rat) : Option Rat := do
  let k ← coefficient trainAmount
  guard (0 ≤ testAmount)
  return testDose * slope * Matrix.clipUnit (k * testAmount)

end Challenge
end NutriForm.Food
