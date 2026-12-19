module

public import Std

@[expose] public section
namespace NutriForm.Insulin.Ketones

/-- Fraction of energy attributed to dietary carbohydrate by the caller, using 4 kcal/g.
For invalid energy, use the high-carbohydrate (no restriction signal) endpoint. -/
def carbEnergyFraction (carbohydrateG energyKcal : Rat) : Rat :=
  if energyKcal > 0 then min 1 (max 0 (4 * carbohydrateG / energyKcal)) else 1

/-- Saturating interpolation between an observed low-carbohydrate anchor and a
chosen no-restriction cutoff. The shape and cutoff are scenario assumptions. -/
def restriction (low cutoff carbFraction : Rat) : Rat :=
  min 1 (max 0 ((cutoff - carbFraction) / (cutoff - low)))

/-- Hall 2016, Table 2, actual intake during the ketogenic period. -/
def hallLowCarbFraction : Rat := 4 * (358 / 10) / 2738

def hallHighCarbFraction : Rat := 4 * 338 / 2739

def bhbAt (cutoff carbFraction : Rat) : Rat :=
  103 / 1000 + (655 / 1000) * restriction hallLowCarbFraction cutoff carbFraction

def glucagonAt (carbFraction : Rat) : Rat :=
  936 / 10 + (324 / 10) * restriction hallLowCarbFraction (15 / 100) carbFraction

def gluconeogenesisAt (carbFraction : Rat) : Rat :=
  55 / 10 + (8 / 10) * restriction (2 / 100) (15 / 100) carbFraction

structure Forecast where
  bhbMmolL : Rat
  bhbLowMmolL : Rat
  bhbHighMmolL : Rat
  glucagonPgMl : Rat
  gluconeogenesisUmolKgMin : Rat
  deriving Repr

/-- Fasting endpoint scenarios after sustained feeding, based on macronutrient
composition. BHB bounds vary the cutoff and describe structural sensitivity.
The glucagon estimate is conditional on the Hall 2016 assay/cohort. The glucose
production readout is the postabsorptive gluconeogenic rate in Bisschop's setting. -/
def forecast (carbohydrateG energyKcal : Rat) : Forecast :=
  let c := carbEnergyFraction carbohydrateG energyKcal
  let central := bhbAt (15 / 100) c
  let narrow := bhbAt (12 / 100) c
  let broad := bhbAt (18 / 100) c
  ⟨central, min central (min narrow broad), max central (max narrow broad),
    glucagonAt c, gluconeogenesisAt c⟩

/-- Chemical energy in kcal. The caller debits its upstream stores when routing
energy into these pools. The precursor pool represents glucogenic substrate
such as glycerol or amino acids, distinct from ketogenic fatty acids. -/
structure Pools where
  fattyAcidKcal : Rat
  precursorsKcal : Rat
  ketonesKcal : Rat
  glucoseKcal : Rat
  deriving Repr

def Pools.total (p : Pools) : Rat :=
  p.fattyAcidKcal + p.precursorsKcal + p.ketonesKcal + p.glucoseKcal

def Pools.valid (p : Pools) : Prop :=
  0 ≤ p.fattyAcidKcal ∧ 0 ≤ p.precursorsKcal ∧ 0 ≤ p.ketonesKcal ∧ 0 ≤ p.glucoseKcal

/-- Caller-supplied amounts per step, in kcal, with dimensionless transfer yields.
A rate-based caller multiplies its rates by the duration before taking the step. -/
structure Requests where
  fattyAcidToKetonesKcal : Rat
  precursorToGlucoseKcal : Rat
  ketoneYield : Rat
  glucoseYield : Rat
  ketoneOxidationKcal : Rat
  ketoneExcretionKcal : Rat
  deriving Repr

structure Step where
  pools : Pools
  ketoneOxidationKcal : Rat
  ketoneExcretionKcal : Rat
  conversionLossKcal : Rat
  deriving Repr

def bound (limit request : Rat) : Rat :=
  min limit (max 0 request)

/-- Downstream utilization shares the same ketone pool as excretion. In the
event of oversubscription, this discrete step debits oxidation first. The
conversion term accounts for the difference between debited and credited
chemical energy. Concentrations and flux inputs are independent. -/
def step (p : Pools) (r : Requests) : Step :=
  let lipidDebit := bound p.fattyAcidKcal r.fattyAcidToKetonesKcal
  let precursorDebit := bound p.precursorsKcal r.precursorToGlucoseKcal
  let ketoneCredit := lipidDebit * bound 1 r.ketoneYield
  let glucoseCredit := precursorDebit * bound 1 r.glucoseYield
  let availableKetones := p.ketonesKcal + ketoneCredit
  let usedKetones := bound availableKetones r.ketoneOxidationKcal
  let excretedKetones := bound (availableKetones - usedKetones) r.ketoneExcretionKcal
  ⟨⟨p.fattyAcidKcal - lipidDebit, p.precursorsKcal - precursorDebit,
      availableKetones - usedKetones - excretedKetones, p.glucoseKcal + glucoseCredit⟩,
    usedKetones, excretedKetones, (lipidDebit - ketoneCredit) + (precursorDebit - glucoseCredit)⟩

end NutriForm.Insulin.Ketones
