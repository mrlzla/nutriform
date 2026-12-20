module
public import NutriForm.Validation.InputTable
public import NutriForm.Paths
public import NutriForm.Numbers

public section
namespace NutriForm.Validation.PersonalProcessing

/-- The glucose response endpoint includes the sampling method, window, and unit. -/
inductive Endpoint where
  | signedCgmMean120 | capillaryGi120 | capillaryIAuc120 | capillaryIAuc180
  | cgmIAuc180 | plasmaMaximum120
  deriving BEq, Repr

def Endpoint.label : Endpoint → String
  | .signedCgmMean120 => "cgm_signed_mean_0_120_from_time_zero_mg_dl"
  | .capillaryGi120 => "capillary_gi_0_120"
  | .capillaryIAuc120 => "capillary_iauc_0_120_mmol_min_l"
  | .capillaryIAuc180 => "capillary_iauc_0_180_mmol_min_l"
  | .cgmIAuc180 => "cgm_iauc_0_180_mmol_min_l"
  | .plasmaMaximum120 => "plasma_maximum_0_120_mg_dl"

inductive Comparison where
  | wholeToBlendedMixedFruit
  deriving BEq, Repr

def Comparison.label : Comparison → String
  | .wholeToBlendedMixedFruit => "whole-to-blended-mixed-fruit"

structure Forecast where
  alternative : Float
  delta : Float
  low : Float
  high : Float
  deriving Repr

private structure PairedFit where
  referenceMean : Float
  alternativeMean : Float
  referenceMin : Float
  referenceMax : Float
  delta : Float
  errorLow : Float
  errorHigh : Float
  unchangedMae : Float
  modelMae : Float
  unchangedRmse : Float
  modelRmse : Float

private def hutchinsFit : PairedFit :=
  ⟨11.54499700, 14.05967450, -3.15273000, 34.90522500, 2.51467750,
    -5.62987500, 6.91670357, 4.24117250, 4.60041214, 5.75586718, 5.54731086⟩

private def scalar (value : String) : Option Float := do
  let ratio ← CLI.parseRat value
  let number := Float.ofInt ratio.num / Float.ofNat ratio.den
  guard number.isFinite
  return number

private def parsePair (line : String) : Option (Float × Float) := do
  let [reference, alternative] := line.trimAscii.toString.splitOn "\t" | none
  return (← scalar reference, ← scalar alternative)

private def mean (values : List Float) : Float :=
  values.sum / Float.ofNat values.length

private def mae (errors : List Float) : Float :=
  mean (errors.map Float.abs)

private def rmse (errors : List Float) : Float :=
  (mean (errors.map fun e => e * e)).sqrt

private def fitPairs (pairs : List (Float × Float)) : Option PairedFit := do
  let input := pairs.map Prod.fst
  let output := pairs.map Prod.snd
  let differences := pairs.map fun (x, y) => y - x
  let total := differences.sum
  let n := Float.ofNat pairs.length
  guard (pairs.length == 15)
  -- The held person's measured preparation difference is omitted from its training offset.
  let errors := differences.map fun d => d - (total - d) / (n - 1)
  let sorted := errors.mergeSort (· ≤ ·)
  let errorLow ← sorted[1]?
  let errorHigh ← sorted[13]?
  let minRef ← input.min?
  let maxRef ← input.max?
  return ⟨mean input, mean output, minRef, maxRef, mean differences, errorLow, errorHigh,
    mae differences, mae errors, rmse differences, rmse errors⟩

private def metrics (p : PairedFit) : List (String × Float) :=
  [("referenceMean", p.referenceMean), ("alternativeMean", p.alternativeMean),
   ("referenceMin", p.referenceMin), ("referenceMax", p.referenceMax), ("delta", p.delta),
   ("errorLow", p.errorLow), ("errorHigh", p.errorHigh), ("unchangedMae", p.unchangedMae),
   ("modelMae", p.modelMae), ("unchangedRmse", p.unchangedRmse), ("modelRmse", p.modelRmse)]

/-- Independently fit and score the packaged crossover recipe from the local data export. -/
def calibrate : IO UInt32 := do
  let path : System.FilePath := (← NutriForm.Paths.data "build/personal-processing/hutchins-pairs.tsv")
  if !(← path.pathExists) then
    IO.eprintln "Run python3 scripts/prepare_personal_processing.py --export-pairs first."
    return 2
  let some pairs ← InputTable.read path "whole_mg_dl\tblend_mg_dl" parsePair
      "expected two finite meal glucose measurements" | return 2
  let some fitted := fitPairs pairs.toList | do
    IO.eprintln s!"{path}: expected 15 paired whole and blended glucose measurements, found {pairs.size}"
    return 2
  let actual := metrics fitted
  let expected := metrics hutchinsFit
  let errors := (actual.zip expected).map fun ((_, x), (_, y)) => (x - y).abs
  if !errors.all (fun e => e ≤ 0.00000001) then
    IO.eprintln "Paired glucose replay differs from the frozen fit."
    return 1
  IO.println "metric,value"
  for (label, value) in actual do IO.println s!"{label},{value}"
  return 0

/-- Frozen aggregate replay of the whole versus recipe-matched blend crossover.
    The input is the person's signed CGM mean above their time-zero reading,
    in mg/dL over 120 minutes. This uses a population preparation offset.
    The residual range is empirical and conditions on the supplied reference. -/
def forecast (_ : Comparison) (reference : Float) : Option Forecast := do
  let fit := hutchinsFit
  guard (reference.isFinite && reference ≥ fit.referenceMin && reference ≤ fit.referenceMax)
  let alternative := reference + fit.delta
  return ⟨alternative, fit.delta, alternative + fit.errorLow, alternative + fit.errorHigh⟩

/-- Published cohort means, or cohort means replayed from an open crossover.
    A ratio of cohort means provides a scenario conditional on the supplied response. -/
structure CohortContrast where
  id : String
  study : String
  people : Nat
  endpoint : Endpoint
  reference : Float
  alternative : Float
  deriving Repr

def CohortContrast.factor (c : CohortContrast) : Float :=
  c.alternative / c.reference

def CohortContrast.project (c : CohortContrast) (reference : Float) : Option Float := do
  guard (reference ≥ 0 && reference.isFinite && c.reference > 0 && c.alternative ≥ 0)
  let alternative := reference * c.factor
  guard alternative.isFinite
  return alternative

def hutchinsGi : CohortContrast :=
  ⟨"whole-to-blended-mixed-fruit-gi", "Hutchins 2025", 15, .capillaryGi120,
    56.52266440, 54.69832805⟩

def redfernGi : CohortContrast :=
  ⟨"whole-to-blended-mixed-fruit-gi", "Redfern 2017", 19, .capillaryGi120, 66.2, 32.7⟩

def soniaRice : CohortContrast :=
  ⟨"fresh-to-reheated-white-rice", "Sonia 2015", 15, .capillaryIAuc120, 152, 125⟩

def luRice : CohortContrast :=
  ⟨"fresh-to-reheated-parboiled-rice", "Lu 2017", 28, .capillaryIAuc120, 94.9, 83.5⟩

def elbalshyMilling : CohortContrast :=
  ⟨"coarse-to-fine-cooked-wheat-porridge", "Elbalshy 2021", 18, .capillaryIAuc180, 369, 535⟩

def elbalshyCooking : CohortContrast :=
  ⟨"uncooked-to-cooked-coarse-wheat-porridge", "Elbalshy 2021", 18, .capillaryIAuc180, 94, 369⟩

def meteMilling : CohortContrast :=
  ⟨"coarse-stoneground-to-fine-roller-milled-bread", "Mete 2021", 23,
    .capillaryIAuc180, 259, 282⟩

def abergMilling : CohortContrast :=
  ⟨"less-processed-to-finely-milled-wholegrains", "Aberg 2020", 28,
    .cgmIAuc180, 423, 466⟩

def guzmanJuice : CohortContrast :=
  ⟨"whole-to-juiced-apple-peak", "Guzman 2020", 58, .plasmaMaximum120, 121.3, 121.2⟩

def aggregateScenarios : List CohortContrast :=
  [hutchinsGi, soniaRice, luRice, elbalshyMilling, elbalshyCooking, meteMilling,
   abergMilling, guzmanJuice]

/-- Transfer a relative cohort response to a different study in the same endpoint.
    Recipes and cohorts can differ. The target's reference arm is provided. -/
def excludedStudy (source target : CohortContrast) : Option Float := do
  guard (source.study != target.study && source.endpoint == target.endpoint)
  source.project target.reference

private def transfers : List (CohortContrast × CohortContrast) :=
  [(hutchinsGi, redfernGi), (soniaRice, luRice), (elbalshyMilling, meteMilling)]

private def reportHeader :=
  "evaluation,comparison,source,test,endpoint,n_source,n_test,reference,alternative," ++
  "predicted,factor,unchanged_mae,forecast_mae,unchanged_rmse,forecast_rmse"

private def aggregateRow (c : CohortContrast) : String :=
  s!"cohort_contrast,{c.id},{c.study},,{c.endpoint.label},{c.people},," ++
    s!"{c.reference},{c.alternative},,{c.factor},,,,"

private def transferRow (source target : CohortContrast) : Option String := do
  let predicted ← excludedStudy source target
  return s!"excluded_study_transfer,{source.id},{source.study},{target.study}," ++
    s!"{target.endpoint.label},{source.people},{target.people},{target.reference}," ++
    s!"{target.alternative},{predicted},{source.factor}," ++
    s!"{(target.reference - target.alternative).abs},{(predicted - target.alternative).abs},,"

def run : IO UInt32 := do
  let some transferRows := transfers.mapM fun (s, t) => transferRow s t | do
    IO.eprintln "Processing transfer failed. Source and target must be distinct studies with the same endpoint."
    return 1
  IO.println reportHeader
  let p := hutchinsFit
  IO.println (s!"leave_one_person_out,{Comparison.wholeToBlendedMixedFruit.label}," ++
    s!"Hutchins 2025,Hutchins 2025,{Endpoint.signedCgmMean120.label},14,15," ++
    s!"{p.referenceMean},{p.alternativeMean},,,{p.unchangedMae},{p.modelMae}," ++
    s!"{p.unchangedRmse},{p.modelRmse}")
  for c in aggregateScenarios do IO.println (aggregateRow c)
  for row in transferRows do IO.println row
  return 0

private def printScenario (id : String) (ref : Float) : IO Bool := do
  if id == Comparison.wholeToBlendedMixedFruit.label then
    let some estimate := forecast .wholeToBlendedMixedFruit ref | return false
    IO.println "comparison,source,endpoint,reference,prediction,delta,low,high,basis"
    IO.println (s!"{id},Hutchins 2025,{Endpoint.signedCgmMean120.label}," ++
      s!"{ref},{estimate.alternative},{estimate.delta},{estimate.low},{estimate.high},paired_cohort_offset")
    return true
  let some c := aggregateScenarios.find? (·.id == id) | return false
  let some estimate := c.project ref | return false
  IO.println "comparison,source,endpoint,reference,prediction,delta,low,high,basis"
  IO.println s!"{id},{c.study},{c.endpoint.label},{ref},{estimate},{estimate-ref},,,cohort_ratio"
  return true

def scenario (args : List String) : IO UInt32 := do
  if args == ["calibrate"] then return ← calibrate
  if let [id, value] := args then
    if let some ref := scalar value then
      if ← printScenario id ref then
        return 0
  IO.eprintln "Usage: nutriform personal processing COMPARISON REFERENCE"
  IO.eprintln (s!"  {Comparison.wholeToBlendedMixedFruit.label}  " ++
    s!"{Endpoint.signedCgmMean120.label} in [-3.152730, 34.905225]")
  for c in aggregateScenarios do
    IO.eprintln s!"  {c.id}  {c.endpoint.label}"
  return 2

end NutriForm.Validation.PersonalProcessing
