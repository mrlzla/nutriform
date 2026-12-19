module
public import NutriForm.Insulin.Adipose
public import NutriForm.Validation.Benchmark

@[expose] public section
namespace NutriForm.Validation.Adipose
open Insulin.Adipose

/-- Rosqvist et al., 2019, Fig. 2 and Results, 56 days. -/
def observed : Oil → Gain
  | .palm => ⟨222/100,37/100,154/100⟩
  | .sunflower => ⟨177/100,26/100,-9/100⟩

def oils := [Oil.palm,.sunflower]
def calibrationID := "NCT01427140"
def holdoutID := "NCT02211612"

def rows (read : Gain → Rat) (held conditional : Bool) : List Benchmark.Row :=
  let doseRatio := (56 * (29/10 : Rat))/(49 * (31/10))
  let pooled := (read (anchor .palm) + read (anchor .sunflower))/2
  let fatMean := ((anchor .palm).totalL + (anchor .sunflower).totalL)/2
  oils.map fun oil =>
    let y := if held then observed oil else anchor oil
    let label := if oil == .palm then "palm" else "sunflower"
    let train := anchor oil
    let factor := if held then doseRatio else 1
    let b := if conditional then pooled*y.totalL/fatMean else pooled*factor
    let pred := if conditional then read train*y.totalL/train.totalL else read train*factor
    -- Stress transfer of the training rate by +/-20%, with all observations fixed.
    let width := pred.abs/5
    ⟨if held then holdoutID else calibrationID,label,read y,b,pred,pred-width,pred+width⟩

def suite (name unit : String) (read : Gain → Rat) (conditional := false) : Benchmark.Suite :=
  ⟨"Adipose",name,unit,"Pooled oils","Oil-specific rates",
   rows read false conditional,rows read true conditional,
   (if conditional then "Conditional on measured total fat gain. " else
    "Scale by mean muffins per day times days. ") ++
   "Same two LIPOGAIN trials in all MRI rows. Rate bounds are +/-20% sensitivity scenarios."⟩

/-- An independent prospective association check. No conversion of a diet,
a modeled visceral pool or short-term MRI change into a personal event risk. -/
def longitudinal : Benchmark.Suite :=
  let row := fun (study : String) (odds : Rat) =>
    Benchmark.Row.mk study "baseline VAT per cohort SD" odds 1 (16/10) (11/10) (23/10)
  ⟨"Visceral adiposity cohort","Incident diabetes odds per SD of baseline visceral fat","OR",
    "Null association","Japanese American Nisei adjusted OR",
    [row "JACDS-Nisei" (16/10)],
    [row "IRAS-Family" (168/100),row "Dallas-Heart" (242/100)],
    "Study estimates only. Different imaging scales, populations and adjustments. Bounds use the Nisei 95% CI."⟩

def suites : List Benchmark.Suite :=
  [suite "Total fat gain" "L" Gain.totalL,
   suite "Visceral fat gain" "L" Gain.visceralL,
   suite "Visceral gain given total gain" "L" Gain.visceralL true,
   suite "Liver fat change" "percentage points" Gain.liverPP,
   longitudinal]

end NutriForm.Validation.Adipose
