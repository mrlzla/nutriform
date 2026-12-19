module
public import NutriForm.Validation.Benchmark
meta import NutriForm.Validation.Benchmark

/-! Conditional changes given observed weight change. Separate sensitivity and
resistance indices, clinical units and endpoint-specific calibration studies. -/
@[expose] public section
namespace NutriForm.Validation.ProcessingMarkers
open Benchmark

structure Change where
  id : String
  arm : String
  weight : Rat
  delta : Rat
  deriving Repr

/-- Least squares through zero. Inputs are kg except the Matsuda calibration
which uses signed percentage change in initial weight on both sides. -/
def slope (xs : List Change) : Option Rat := do
  let xx := (xs.map (·.weight ^ 2)).sum
  guard (xx > 0)
  return (xs.map fun x => x.weight*x.delta).sum / xx

def transfer (label units : String) (fit test : List Change) (limits : String) :
    Option Suite := do
  let b ← slope fit
  let row := fun (x : Change) =>
    let y := b*x.weight
    Row.mk x.id x.arm x.delta 0 y y y
  let s := Suite.mk label "Change conditional on achieved weight change" units
    "No change" "Weight slope" (fit.map row) (test.map row) limits
  guard s.valid
  return s

/-- Tay et al. 24-week intervention. The paper's own change column is
preferred over differencing rounded endpoints. ApoB is converted g/L to mg/dL. -/
structure Panel where
  study : String
  arm : String
  kg : Rat
  homa : Rat
  apo : Rat
  crp : Rat

def tay : List Panel := [
  ⟨"Tay 2008","low carbohydrate",-11.9,-0.81,-2,-1.11⟩,
  ⟨"Tay 2008","low fat",-10.1,-0.97,-5,-1.27⟩]

def nord : List Panel := [
  ⟨"NORDIET","control",0.03,0.22,16,0.33⟩,
  ⟨"NORDIET","Nordic",-3,-0.11,-9,0.10⟩]

def changes (xs : List Panel) (measure : Panel → Rat) : List Change :=
  xs.map fun x => ⟨x.study,x.arm,x.kg,measure x⟩

/-- Published UPF vs unprocessed diet-period changes in weight, with
period-end marker contrasts. A diagnostic across estimands and durations. -/
def hall (delta : Rat) : Change := ⟨"Hall 2019","UPF minus unprocessed",0.9-(-0.9),delta⟩

def matsudaFit : List Change := [
  ⟨"Kitabchi 2013","higher protein",-9.8,6.7-2.7⟩,
  ⟨"Kitabchi 2013","higher carbohydrate",-9.3,3.5-2.6⟩]

def limits := "Observed kg change, not a prospective weight forecast. Diets differ in composition and duration."
def diagnostic := "Two-week crossover endpoint gap vs difference of within-period weight changes. Hall is excluded from this marker fit only."

def suites : Option (List Suite) := do
  return [
    ← transfer "ApoB by weight" "mg/dL" (changes tay Panel.apo) (changes nord Panel.apo) limits,
    ← transfer "HOMA by weight" "HOMA-IR" (changes tay Panel.homa) (changes nord Panel.homa) limits,
    ← transfer "CRP by weight" "mg/L" (changes tay Panel.crp) (changes nord Panel.crp) limits,
    ← transfer "UPF HOMA check" "HOMA-IR" (changes tay Panel.homa) [hall (2.5-1.9)] diagnostic,
    ← transfer "UPF CRP check" "mg/L" (changes tay Panel.crp) [hall (2.5-1.5)] diagnostic,
    ← transfer "UPF Matsuda check" "Matsuda index" matsudaFit
      [{hall (3.9-4.5) with weight := 100*(hall 0).weight/78.2}]
      (diagnostic ++ " Percentage weight change. The observed insulin sensitivity difference was inconclusive.")]

#guard slope [] == none
#guard (suites.map List.length) == some 6
#guard (slope matsudaFit).any (· < 0)

end NutriForm.Validation.ProcessingMarkers
