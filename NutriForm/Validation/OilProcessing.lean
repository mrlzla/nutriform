module
public import NutriForm.Validation.MechanismResult

/-! Published batch chemistry contrasts for sunflower and canola oil.
The calibration and validation protocols are documented in `docs/OIL_PROCESSING.md`. -/
@[expose] public section
namespace NutriForm.Validation.OilProcessing

def relativeChange (ratio : Float) : Float := 100 * (ratio - 1)

/-- Brevedan et al. (2000), Tables I–II. Use the crude industrial press and
    hexane fractions in each sample set, summing alpha and beta tocopherol. -/
def extractionRatio : Float := ((688 + 33) / (669 + 27) + (634 + 37) / (585 + 34)) / 2

def extractionResults : List MechanismResult :=
  let row := fun study pressed solvent =>
    ⟨"oil-extraction", study, ["Brevedan et al. 2000"], "% of press-start tocopherols", .percentChange,
      relativeChange (solvent / pressed), 0, relativeChange extractionRatio⟩
  -- Aguirre et al., Table 2 (IASP-18 and HA-89). Ghazani et al., abstract (hot press vs solvent).
  [row "Aguirre et al. 2014" 875 803, row "Aguirre et al. 2014" 651 588,
   row "Ghazani et al. 2014" 388 493]

/-- Retention across broad refining intervals. Where a study measured two oils,
    average their within-oil ratios before averaging the two studies. -/
structure RefiningRetention where
  throughNeutralization : Float
  throughBleaching : Float
  throughDeodorization : Float
  deriving Repr

def refiningRetention : RefiningRetention :=
  -- Rhazi et al., Table 3. Ergönül and Köseoğlu, Table 1 (sunflower and rapeseed).
  ⟨(704.80 / 764.82 + (708.3 / 737.0 + 759.5 / 822.8) / 2) / 2,
   (674.16 / 704.80 + (666.8 / 708.3 + 690.5 / 759.5) / 2) / 2,
   (699.67 / 674.16 + (633.8 / 666.8 + 617.0 / 690.5) / 2) / 2⟩

def refiningResults : List MechanismResult :=
  let stages := refiningRetention
  let full := stages.throughNeutralization * stages.throughBleaching * stages.throughDeodorization
  let row := fun study crude final predicted =>
    ⟨"oil-refining", study, ["Rhazi et al. 2022", "Ergönül and Köseoğlu 2014"],
      "% of crude tocopherols", .percentChange, relativeChange (final / crude), 0, relativeChange predicted⟩
  -- Flakelar et al., Table 4 (BC, EC, CB). Rincón-Cervera et al., Table 3 (cold and hot pressed).
  [row "Flakelar et al. 2022" 749 736 full, row "Flakelar et al. 2022" 840 840 full,
   row "Flakelar et al. 2022" 663 604 stages.throughBleaching,
   row "Rincón-Cervera et al. 2024" (159.30 + 291.70) (22.17 + 41.67) full,
   row "Rincón-Cervera et al. 2024" (167.90 + 261.20) (17.50 + 33.83) full]

/-- Wroniak and Rękas (2016), Table 4. Dark, closed amber glass and PET,
    12 months. A log ratio per degree interpolates on a multiplicative scale. -/
def storageLogRatioPerDegree : Float := ((5.96 / 4.77 : Float).log + (7.57 / 5.96 : Float).log) / 32

/-- Matched illuminated to dark PV ratio for each closed 20 °C arm. -/
def storageLightRatio : Float :=
  (((5.72 / 5.96 : Float).log + (7.72 / 7.57 : Float).log) / 2).exp

def storageResults : List MechanismResult :=
  let row := fun exposed predicted =>
    ⟨"oil-storage", "Al Sawt et al. 2026", ["Wroniak and Rękas 2016"], "meq O2/kg", .difference,
      exposed - 4.2, 0, 4.2 * (predicted - 1)⟩
  -- Al Sawt et al., Table 1. Day 28 sunflower, comparison dark 25 °C in both contrasts.
  [row 9.8 storageLightRatio, row 13.5 (15 * storageLogRatioPerDegree).exp]

/-- Przybylski et al. (2013), Table 1, matched controls after eight hours
    without food at nominal 180 °C. Fit log retention through the fresh value. -/
def heatingLossRate : Float := -((98 / 698 : Float).log + (140 / 740 : Float).log) / 16

def heatingResults : List MechanismResult :=
  let row := fun study hours measuredRetention =>
    ⟨"oil-heating", study, ["Przybylski et al. 2013"], "% of fresh tocopherols", .percentChange,
      relativeChange measuredRetention, 0, relativeChange ((-heatingLossRate * hours).exp)⟩
  -- Corsini et al., Table 2. Řeblová et al., results text reports interpolated 50% retention times.
  [row "Corsini et al. 2009" 5 (58.63 / 76.01), row "Corsini et al. 2009" 10 (47.44 / 76.01),
   row "Corsini et al. 2009" 15 (43.86 / 76.01), row "Corsini et al. 2009" 20 (38.53 / 76.01),
   row "Corsini et al. 2009" 25 (36.41 / 76.01),
   row "Řeblová et al. 2009" 1.3 0.5, row "Řeblová et al. 2009" 1.6 0.5]

/-- Only excluded-study contrasts are returned. The baseline predicts zero change. -/
def results : Option (List MechanismResult) :=
  some (extractionResults ++ refiningResults ++ storageResults ++ heatingResults)

end NutriForm.Validation.OilProcessing
