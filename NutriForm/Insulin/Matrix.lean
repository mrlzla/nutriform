module
public import Std

/-! A per-serving carbohydrate ledger. Gastric transit and apparent intestinal
uptake are separate from post-absorptive substrate routing. -/
@[expose] public section
namespace NutriForm.Insulin.Matrix

inductive Form where
  | wholeFruit | blendedFruit | juice | sugarSolution
  deriving Repr, DecidableEq

inductive Pulp where
  | absent | light | present
  deriving Repr, DecidableEq

/-- Composition values apply to the stated serving. A missing value means it
was not specified, whereas `some 0` means a stated zero. Processing steps are
recorded independently, since e.g. pasteurization does not imply concentration. -/
structure Processing where
  form : Form
  pulp : Option Pulp := none
  strained : Option Bool := none
  thermalPasteurized : Option Bool := none
  highPressureProcessed : Option Bool := none
  concentrated : Option Bool := none
  reconstituted : Option Bool := none
  servingGrams : Option Rat := none
  servingMl : Option Rat := none
  fiberGrams : Option Rat := none
  pomaceFiberGrams : Option Rat := none
  enzymeTreatedPomace : Option Bool := none
  hesperidinMg : Option Rat := none
  narirutinMg : Option Rat := none
  source : String := ""
  deriving Repr, DecidableEq

/-- Guzman et al. (2021), Methods and Table 1, navel orange edible portion. -/
def wholeOrange : Processing :=
  { form := .wholeFruit, servingGrams := some 227, fiberGrams := some 5,
    pomaceFiberGrams := some 0, source := "Guzman 2021 Table 1 (PMID 33704466)" }

/-- A whole edible orange blended without straining, an unmeasured preparation. -/
def blendedOrange : Processing :=
  { form := .blendedFruit, strained := some false, pomaceFiberGrams := some 0 }

def pulpOrangeJuice : Processing :=
  { form := .juice, pulp := some .present, servingMl := some 240,
    source := "Schutte 2022 Methods (PMID 36465215)" }

def pulpFreeOrangeJuice : Processing :=
  { form := .juice, pulp := some .absent, servingMl := some 240,
    source := "Schutte 2022 Methods (PMID 36465215)" }

def strainedOrangeJuice : Processing :=
  { form := .juice, pulp := some .absent, strained := some true, servingMl := some 450,
    source := "Nascimento 2019 Methods (PMID 30973182), fresh squeezed, tight mesh" }

/-- Bai et al. supplied a fresh-commercial juice subsequently pasteurized.
The other industrial operations are product-specific. -/
def industrialOrangeJuice : Processing :=
  { form := .juice, thermalPasteurized := some true,
    source := "Bai 2013 fresh-commercial pasteurized juice (PMID 23408388)" }

/-- Tropicana foodservice specification for its 10 fl oz from-concentrate SKU. -/
def reconstitutedOrangeJuice : Processing :=
  { form := .juice, concentrated := some true, reconstituted := some true, servingMl := some 296,
    source := "PepsiCo Foodservice Tropicana Orange Juice 10 fl oz ingredient specification" }

def pilotOrangeJuice : Processing :=
  { form := .juice, pulp := some .light,
    source := "Price 2021 §2.3 Tropicana Homestyle light pulp (PMID 33652807)" }

/-- Guzman et al. (2021), Table 1. Study 2 used 257 g for the pomace arm. -/
def pomaceOrangeJuice : Processing :=
  { form := .juice, servingGrams := some 249, fiberGrams := some 5,
    pomaceFiberGrams := some 5, enzymeTreatedPomace := some true,
    source := "Guzman 2021 Table 1 (PMID 33704466), Study 1" }

def calibrationOrangeJuice : Processing :=
  { form := .juice, servingGrams := some 250, fiberGrams := some 0, pomaceFiberGrams := some 0,
    source := "Guzman 2021 Table 1 (PMID 33704466)" }

def hfcsDrink : Processing := { form := .sugarSolution, source := "HFCS solution comparator" }
def glucoseDrink : Processing := { form := .sugarSolution, source := "Glucose solution comparator" }
def sucroseDrink : Processing :=
  { form := .sugarSolution, source := "Price 2021 §2.3 10% w/w cane sucrose (PMID 33652807)" }

/-- Direct-squeezed orange juice, HPP, 300 mL. García-Conesa et al. (2026),
Methods and Tables 1–2. -/
def highPressureOrangeJuice : Processing :=
  { form := .juice, highPressureProcessed := some true, concentrated := some false,
    reconstituted := some false, servingMl := some 300, fiberGrams := some (7/10),
    pomaceFiberGrams := some 0, hesperidinMg := some (1224/10), narirutinMg := some (2597/100),
    source := "García-Conesa 2026 Methods, Tables 1–2 (PMID 41685398)" }

def sugarMatchedOrangeControl : Processing :=
  { form := .sugarSolution, servingMl := some 300, pomaceFiberGrams := some 0,
    source := "García-Conesa 2026 0% juice (PMID 41685398)" }

def binMinutes : Nat := 30

/-- Human MRI half-emptying times in minutes, transferred from whole apple,
purée and juice (Krishnasamy et al., 2020, Figure 4A). Liquid controls share
the juice timing assumption. -/
def halfEmptyingMinutes : Form → Rat
  | .wholeFruit => 65
  | .blendedFruit => 41
  | .juice | .sugarSolution => 38

/-- Cumulative gastric delivery fraction, with the half-time reached exactly.
The curve shape is a modeling assumption. -/
def gastricDelivered (halfTime time : Rat) : Rat :=
  time^2 / (time^2 + halfTime^2)

def clipUnit (x : Rat) : Rat := min 1 (max 0 x)

/-- A signed Cmax contrast in mg/dL (arm minus matched juice). -/
structure PeakContrast where
  processing : Processing
  control : Processing
  grams : Rat
  armMgDl : Rat
  controlMgDl : Rat
  deriving Repr, DecidableEq

def PeakContrast.observed (row : PeakContrast) : Rat := row.armMgDl - row.controlMgDl

/-- Table 3, Guzman et al., Study 1 (17 subjects), serum peak means. Table 1
reports 19.3 g sugar per arm as the estimate of available carbohydrate. -/
def trainWhole : PeakContrast := ⟨wholeOrange, calibrationOrangeJuice, 193/10, 114, 124⟩
def trainPomace : PeakContrast := ⟨pomaceOrangeJuice, calibrationOrangeJuice, 193/10, 115, 124⟩

def firstDelivery (p : Processing) : Rat :=
  gastricDelivered (halfEmptyingMinutes p.form) binMinutes

/-- Fit a Cmax contrast readout against the whole-vs-juice first-bin difference.
Units are (mg/dL)/g. This fit cannot identify gastric and intestinal effects
separately. -/
def peakSlope : Rat :=
  trainWhole.observed /
    (trainWhole.grams * (firstDelivery wholeOrange - firstDelivery calibrationOrangeJuice))

/-- First-bin reduction fitted to the 5 g enzyme-treated formulation.
In this model the reduction is represented as delayed post-gastric uptake.
This compartment choice is an assumption. -/
def pomaceUptakeFraction : Rat :=
  clipUnit (1 + trainPomace.observed /
    (peakSlope * trainPomace.grams * firstDelivery calibrationOrangeJuice))

def standardUptakeFraction (p : Processing) : Rat :=
  if p.form = .juice ∧ p.enzymeTreatedPomace = some true ∧ p.pomaceFiberGrams = some 5 then
    pomaceUptakeFraction
  else 1

/-- Optional sensitivity parameters. Zero leaves the default curve intact.
Specify a half-time only where an alternative gastric curve is wanted.
Fiber and hesperidin coefficients reduce uptake as fractions per g and per
100 mg, respectively. Their values must be supplied by the caller. -/
structure Sensitivity where
  gastricHalfTime : Option Rat := none
  fiberPerGram : Rat := 0
  hesperidinPer100Mg : Rat := 0
  deriving Repr, DecidableEq

def uptakeFraction (p : Processing) (s : Sensitivity) : Rat :=
  clipUnit (standardUptakeFraction p - s.fiberPerGram * p.fiberGrams.getD 0 -
    s.hesperidinPer100Mg * p.hesperidinMg.getD 0 / 100)

structure Compartments where
  stomach : Rat
  intestine : Rat
  deriving Repr, DecidableEq

def Compartments.total (s : Compartments) : Rat := s.stomach + s.intestine

structure Absorption where
  bins : List Rat
  remaining : Compartments
  deriving Repr, DecidableEq

def Absorption.residual (a : Absorption) : Rat := a.remaining.total

/-- Debit gastric delivery before crediting the intestine, then debit and
report uptake. Each transfer is bounded by the mass available to it. -/
def transfer (s : Compartments) (delivery uptake : Rat) : Rat × Compartments :=
  let released := min s.stomach (max 0 delivery)
  let available := s.intestine + released
  let absorbed := available * clipUnit uptake
  (absorbed, ⟨s.stomach - released, available - absorbed⟩)

def run (uptake : Rat) (s : Compartments) : List Rat → Absorption
  | [] => ⟨[], s⟩
  | delivery :: rest =>
    let (absorbed, next) := transfer s delivery uptake
    let tail := run uptake next rest
    ⟨absorbed :: tail.bins, tail.remaining⟩

def absorbWith (s : Sensitivity) (p : Processing) (availableCarbGrams : Rat) : Absorption :=
  let grams := max 0 availableCarbGrams
  let halfTime := max 1 (s.gastricHalfTime.getD (halfEmptyingMinutes p.form))
  let deliveries := [0, 1, 2, 3].map fun bin =>
    let start : Rat := bin * binMinutes
    let finish := start + binMinutes
    grams * (gastricDelivered halfTime finish - gastricDelivered halfTime start)
  run (uptakeFraction p s) ⟨grams, 0⟩ deliveries

/-- Four successive 30-minute bins from ingestion, and the stomach and
intestine remainder at 120 minutes. Grams below zero are clamped to zero. -/
def absorb (p : Processing) (availableCarbGrams : Rat) : Absorption :=
  absorbWith {} p availableCarbGrams

/-- The processing-blind dose model gives all servings the same liquid curve. -/
def noMatrix (availableCarbGrams : Rat) : Absorption := absorb glucoseDrink availableCarbGrams

def PeakContrast.predict (row : PeakContrast) (model : Processing → Rat → Absorption) : Rat :=
  let early p := (model p row.grams).bins.headD 0
  peakSlope * (early row.processing - early row.control)

def mae (rows : List PeakContrast) (model : Processing → Rat → Absorption) : Rat :=
  (rows.map fun row =>
    let error := row.predict model - row.observed
    max error (-error)).sum / rows.length

/-- Guzman et al., Study 2 (45 separate participants), Tables 1 and 3.
Only the pomace preparation's serving weight differs from Study 1. -/
def guzmanHoldout : List PeakContrast :=
  [⟨wholeOrange, calibrationOrangeJuice, 193/10, 125, 136⟩,
   ⟨{ pomaceOrangeJuice with
      servingGrams := some 257
      source := "Guzman 2021 Tables 1 and 3 (PMID 33704466), Study 2" },
    calibrationOrangeJuice, 193/10, 128, 136⟩]

/-- Huang et al. (2019), Table 1 and Results, NCT02962375. The source reports
mmol/L; multiply by 18.0156 (glucose molecular mass conversion) for mg/dL. -/
def huangHoldout : PeakContrast :=
  let opf := { pomaceOrangeJuice with
                servingGrams := some 250, fiberGrams := some (55/10)
                source := "Huang 2019 Table 1 (PMID 31462629)" }
  let oj := { calibrationOrangeJuice with
               pulp := some .absent, servingGrams := some 252
               fiberGrams := some (8/10), source := "Huang 2019 Table 1 (PMID 31462629)" }
  ⟨opf, oj, 242/10, 65/10 * (180156/10000), 72/10 * (180156/10000)⟩

/-- 100% and 0% treatments had 25.0 g total sugars, our matched dose proxy.
The study measured other carbohydrates in the juice as well. -/
def hppHoldout : PeakContrast :=
  ⟨highPressureOrangeJuice, sugarMatchedOrangeControl, 25, 1138/10, 1216/10⟩

def reportNumber (x : Rat) : String :=
  let magnitude := (100 * max x (-x) + 1/2).floor.toNat
  let fraction := magnitude % 100
  (if x < 0 ∧ magnitude > 0 then "-" else "") ++ toString (magnitude / 100) ++ "." ++
    (if fraction < 10 then "0" else "") ++ toString fraction

def comparePeaks (rows : List PeakContrast) : String :=
  let predictions := String.intercalate ", " (rows.map fun row =>
    s!"{reportNumber (row.predict absorb)} vs {reportNumber row.observed}")
  s!"{predictions} (predicted vs. observed mg/dL); MAE {reportNumber (mae rows absorb)} " ++
    s!"vs {reportNumber (mae rows (fun _ => noMatrix))} processing-blind"

def summary : String :=
  s!"Orange matrix Cmax contrasts, relative to sugar-matched juice/control\n" ++
    s!"Fit (Guzman Study 1): {comparePeaks [trainWhole, trainPomace]}; " ++
    s!"readout slope {reportNumber peakSlope} (mg/dL)/g; " ++
    s!"pomace uptake fraction {reportNumber pomaceUptakeFraction}\n" ++
    s!"Guzman Study 2 holdout (whole, pomace): {comparePeaks guzmanHoldout}\n" ++
    s!"Huang 2019 corroboration (pomace, informed the Guzman trial design): " ++
    s!"{comparePeaks [huangHoldout]}\n" ++
    s!"García-Conesa 2026 HPP vs sugar blend stress test: {comparePeaks [hppHoldout]}"

end NutriForm.Insulin.Matrix
