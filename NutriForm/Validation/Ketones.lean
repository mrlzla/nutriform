module

public import NutriForm.Insulin.Ketones
public import NutriForm.Validation.Benchmark
public import NutriForm.Numbers

@[expose] public section
namespace NutriForm.Validation.Ketones

open NutriForm.Insulin.Ketones

def hall2016 := "Hall2016:NCT01967563"
def hall2021 := "Hall2021:NCT03878108"
def sjodin2020 := "UmeaLCHF:Dnr2014-361-31M"
def bisschop2000 := "Bisschop2000:PMID10843182"
def veldhorst2009 := "Veldhorst2009:PMID19640952"

def bhbRow (study arm : String) (observed carbFraction : Rat) : Benchmark.Row :=
  let p := forecast (250 * carbFraction) 1000
  ⟨study, arm, observed, 103 / 1000, p.bhbMmolL, p.bhbLowMmolL, p.bhbHighMmolL⟩

def suite : Benchmark.Suite where
  name := "Fasting ketone response"
  endpoint := "Blood beta-hydroxybutyrate"
  unit := "mmol/L"
  baselineName := "Calibrated high-carbohydrate level"
  mechanismName := "Saturating carbohydrate-restriction response"
  train := [bhbRow hall2016 "baseline diet" (103 / 1000) hallHighCarbFraction,
            bhbRow hall2016 "ketogenic diet" (758 / 1000) hallLowCarbFraction]
  test := [bhbRow hall2021 "plant-based low-fat diet" (125 / 1000) (755 / 1000),
           bhbRow hall2021 "animal-based ketogenic diet" (201 / 100) (99 / 1000),
           bhbRow sjodin2020 "Nordic control diet" (28 / 100) (44 / 100),
           bhbRow sjodin2020 "ketogenic LCHF diet" (132 / 100) (4 / 100)]
  assumptions := "Hall 2016 tables 2 and 4 fit two endpoints. Hall 2021 Fig. 2c and table 2 use an independent crossover cohort and consumed carbohydrate energy shares. Sjödin 2020 table 2 and section 3.1 contribute an independent controlled crossover using whole-blood BHB. Bounds vary the interpolation cutoff from 12 to 18 energy percent."

def changePercent (low control : Rat) : Rat := 100 * (low / control - 1)

def contrastRow (study arm : String) (observed predicted : Rat) : Benchmark.Row :=
  ⟨study, arm, observed, 0, predicted, predicted, predicted⟩

def glucagonSuite : Benchmark.Suite where
  name := "Fasting glucagon response"
  endpoint := "Glucagon change after carbohydrate restriction"
  unit := "percentage points"
  baselineName := "No change"
  mechanismName := "Hall carbohydrate-restriction response"
  train := [contrastRow hall2016 "ketogenic vs baseline"
    (changePercent 126 (936 / 10))
    (changePercent (glucagonAt hallLowCarbFraction) (glucagonAt hallHighCarbFraction))]
  test := [contrastRow bisschop2000 "very low carbohydrate vs control"
    (changePercent 65 57) (changePercent (glucagonAt (2 / 100)) (glucagonAt (44 / 100)))]
  assumptions := "Within-study contrasts reduce cross-assay scale differences. Bisschop table 1 glucagon difference was not significant. Point scenarios only."

def gluconeogenesisSuite : Benchmark.Suite where
  name := "Postabsorptive gluconeogenesis"
  endpoint := "Absolute gluconeogenic rate change after carbohydrate restriction"
  unit := "percentage points"
  baselineName := "No change"
  mechanismName := "Isotope-anchored carbohydrate-restriction response"
  train := [contrastRow bisschop2000 "very low carbohydrate vs control"
    (changePercent (63 / 10) (55 / 10))
    (changePercent (gluconeogenesisAt (2 / 100)) (gluconeogenesisAt (44 / 100))),
    contrastRow bisschop2000 "high-carbohydrate vs control" 0
    (changePercent (gluconeogenesisAt (85 / 100)) (gluconeogenesisAt (44 / 100)))]
  test := [contrastRow veldhorst2009 "carbohydrate-free high-protein vs normal-protein"
    (changePercent 171 145)
    (changePercent (gluconeogenesisAt 0) (gluconeogenesisAt (55 / 100)))]
  assumptions := "Relative rates avoid converting measurements per kg and outputs in g/day. Veldhorst changes protein as well as carbohydrate, tests after glycogen-lowering exercise, and observed P=0.06 for the absolute rate difference. Point scenarios only."

def suites : List Benchmark.Suite := [suite, glucagonSuite, gluconeogenesisSuite]

def summary : String :=
  String.intercalate "\n" (suites.map fun s =>
    match Benchmark.assess s with
    | none => s!"{s.name}: invalid benchmark"
    | some (_, holdout) =>
      s!"{s.name}: holdout MAE {CLI.IR.fmt holdout.model} vs {CLI.IR.fmt holdout.baseline} {s.unit}")

end NutriForm.Validation.Ketones
