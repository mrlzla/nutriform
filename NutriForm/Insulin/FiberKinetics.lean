module
public import NutriForm.Insulin.Products

/-! A gastric delivery curve followed by an apparent intestinal uptake fraction
per 30-minute bin. Both stages carry undelivered carbohydrate forward. -/
@[expose] public section
namespace NutriForm.Insulin.FiberKinetics

/-- Wolever et al. (2020), Tables 1 and 4, NCT03490851.
Matched 4 g oat β-glucan meals, low-molecular-weight and intact respectively.
Viscosity in cP after in vitro amylase/protease treatment of cereal. -/
def oatLowViscosity : Rat := 135
def oatHighViscosity : Rat := 5060
def oatLowHalfTime : Rat := 107
def oatHighHalfTime : Rat := 285

def oatSquaredGain : Rat := (oatHighHalfTime / oatLowHalfTime)^2 - 1

/-- Within-assay interpolation. A negative excess is treated as zero.
Applying this scale to a different ingredient or viscosity assay requires
an explicit transfer assumption. -/
def viscosityIndex (cP : Rat) : Rat :=
  Matrix.clipUnit ((cP - oatLowViscosity) / (oatHighViscosity - oatLowViscosity))

def halfTimeSquared (baseMinutes index : Rat) : Rat :=
  (max 1 baseMinutes)^2 * (1 + max 0 index * oatSquaredGain)

def releasedBy (halfMinutesSquared minutes : Rat) : Rat :=
  minutes^2 / (minutes^2 + halfMinutesSquared)

structure KineticParameters where
  gastricHalfMinutesSquared : Rat
  intestinalPerBin : Rat
  deriving Repr, DecidableEq

structure Settings where
  /-- Share of the first-bin deficit attributed to gastric delivery. -/
  gastricShare : Rat := 1/2
  /-- Dimensionless viscosity contrast against the form baseline, on the oat
  assay scale as an explicit scenario. When absent, infer a latent value
  only for the calibrated enzyme-treated orange pomace formulation. -/
  viscosityOverride : Option Rat := none
  deriving Repr, DecidableEq

def firstBinSquared : Rat := (Matrix.binMinutes : Rat)^2

/-- Early delivery fraction lost in the Guzman Study 1 pomace arm under the
peak readout. Applies to a serving with the study dose of treated pomace. -/
def anchorDeficit : Rat :=
  Matrix.firstDelivery Matrix.calibrationOrangeJuice * (1 - Matrix.pomaceUptakeFraction)

def pomaceDose (p : Matrix.Processing) : Rat :=
  if p.form = .juice ∧ p.enzymeTreatedPomace = some true then
    max 0 (p.pomaceFiberGrams.getD 0) / 5
  else 0

def settingsFor (p : Matrix.Processing) (s : Settings) : KineticParameters :=
  let base := Matrix.halfEmptyingMinutes p.form
  let baseFraction := releasedBy (base^2) Matrix.binMinutes
  let deficit := min (3/4 * baseFraction) (pomaceDose p * anchorDeficit)
  let gastricFraction := baseFraction - Matrix.clipUnit s.gastricShare * deficit
  let inferredIndex := (firstBinSquared * (1 / gastricFraction - 1) / base^2 - 1) / oatSquaredGain
  let halfSquared := halfTimeSquared base (s.viscosityOverride.getD inferredIndex)
  let uptake := Matrix.clipUnit ((baseFraction - deficit) / gastricFraction)
  ⟨halfSquared, uptake⟩

/-- Use the existing mass ledger with four consecutive 30-minute bins. -/
def absorbWith (params : KineticParameters) (grams : Rat) : Matrix.Absorption :=
  let dose := max 0 grams
  let fraction := releasedBy (max 1 params.gastricHalfMinutesSquared)
  let deliveries := [0, 1, 2, 3].map fun bin =>
    let start : Rat := bin * Matrix.binMinutes
    dose * (fraction (start + Matrix.binMinutes) - fraction start)
  Matrix.run params.intestinalPerBin ⟨dose, 0⟩ deliveries

def absorb (s : Settings) (p : Matrix.Processing) (grams : Rat) : Matrix.Absorption :=
  absorbWith (settingsFor p s) grams

/-- At the existing simulation boundary, all remaining substrate carries
to the next block via the existing simulator's gut pools. -/
def food (s : Settings) (p : Integration.Product) : Integration.Food :=
  ⟨p.id, p.drink.fructoseShare, (absorb s p.processing 1).bins.sum⟩

end NutriForm.Insulin.FiberKinetics
