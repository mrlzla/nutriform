module

public import NutriForm.Insulin.Protein
public import NutriForm.Validation.Benchmark

@[expose] public section

namespace NutriForm.Validation.Protein

open NutriForm.Protein

def trainingStudy : String := "Witard-2014-whey-unilateral"
def testStudy : String := "Macnaughton-2016-whey-whole-body"

def flatFSR : Rat := (calibrationZero + calibrationTwenty + calibrationForty) / 3

def arm (study label : String) (grams observed : Rat) : Benchmark.Row :=
  let center := saturatingFSR grams
  ⟨study, label, observed, flatFSR, center, center, center⟩

/-- Macnaughton et al. (2016), abstract, pooled means over 300 min. -/
def holdoutTwenty : Rat := 49/1000
def holdoutForty : Rat := 59/1000

def suite : Benchmark.Suite :=
  ⟨"protein-acute-fsr", "Acute myofibrillar fractional synthesis rate", "%/h",
   "Dose-independent training mean", "Saturating whey dose response",
   [arm trainingStudy "0 g" 0 calibrationZero,
    arm trainingStudy "20 g" 20 calibrationTwenty,
    arm trainingStudy "40 g" 40 calibrationForty],
   [arm testStudy "20 g" 20 holdoutTwenty, arm testStudy "40 g" 40 holdoutForty],
   "Witard abstract means from rounded percent changes; excluded whole-body protocol differs in exercise, feeding and sampling window. Point endpoints only."⟩

def contrast (study : String) (observed : Rat) : Benchmark.Row :=
  let center := saturatingFSR 40 - saturatingFSR 20
  ⟨study, "40 g minus 20 g", observed, 0, center, center, center⟩

def contrastSuite : Benchmark.Suite :=
  ⟨"protein-acute-fsr-contrast", "Within-study 40 minus 20 g myofibrillar FSR",
   "percentage points/h", "Zero dose response", "Saturating whey dose response",
   [contrast trainingStudy (calibrationForty - calibrationTwenty)],
   [contrast testStudy (holdoutForty - holdoutTwenty)],
   "Same cohorts as the absolute-rate suite. The contrast is computed from group means. Point endpoints only."⟩

def nitrogenBalanceRow (study : String) (row : NitrogenBalance.Observation) : Benchmark.Row :=
  let center := NitrogenBalance.fitted row.intake
  ⟨study, row.arm, row.balance, 0, center, center, center⟩

def nitrogenHoldouts : List (String × NitrogenBalance.Observation) :=
  [-- Campbell et al. (1994), Table 5. Harmonize miscellaneous losses from 8 to 5.
   ("Campbell-1994-balance", ⟨"lower-protein group", 127, -46/10 + 3⟩),
   -- Gersovitz et al. (1982), final period. Munro (1981), Table 4.
   ("Gersovitz-1982-balance", ⟨"older men, final period", 1297/10, 4/10⟩),
   ("Gersovitz-1982-balance", ⟨"older women, final period", 1288/10, -23/10⟩)]

def nitrogenBalanceSuite : Benchmark.Suite :=
  ⟨"protein-daily-nitrogen-balance", "Apparent daily whole-body nitrogen balance", "mg N/kg/day",
   "Zero net balance", "Linear dose response including intake-dependent losses",
   NitrogenBalance.calibration.map (nitrogenBalanceRow "Campbell-2008-balance"),
   nitrogenHoldouts.map (fun (id,r) => nitrogenBalanceRow id r),
   "Controlled-feeding group means. Excluded cohorts measured after different adaptation periods. Miscellaneous losses harmonized to 5 mg N/kg/day. Point endpoints only."⟩

def suites : List Benchmark.Suite := [suite, contrastSuite, nitrogenBalanceSuite]

def summary : String :=
  "In the excluded Macnaughton study the whey model has higher absolute FSR error and lower 40-minus-20 g contrast error than the dose-independent baseline. Both results use the same cohort. Daily apparent nitrogen balance transfers worse than zero balance in two excluded studies."

end NutriForm.Validation.Protein
