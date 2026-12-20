module
public import NutriForm.Paths
public import NutriForm.Validation.CausalLipids
public import NutriForm.Validation.DietTransport

/-! Independent arm summaries can test a mean contrast. They never enter a
    participant regression. Restrict the Wang comparisons to audited rows. -/
@[expose] public section
namespace NutriForm.Validation.CausalExternal
open TrialEffects DietTransport
open MealHistory (scalar mean)

structure External where
  trial : String
  marker : String
  observed : Float

def keto (lines : List String) : Option (List External) := do
  let h :: rest := lines | none
  guard (h == "arm\tvisit\tmeasure\tn\tmean_umol_l\tsd_umol_l" && rest.length == 16)
  ["bcaa","leucine","isoleucine","valine"].mapM fun e => do
    let atVisit : String → String → Option Float := fun a t => do
      let [row] := rest.filter (·.startsWith s!"{a}\t{t}\t{e}\t") | none
      let [_,_,_,count,m,sd] := row.splitOn "\t" | none
      let n ← count.toNat?
      guard (n ≥ 2 && (← scalar sd) > 0)
      scalar m
    let low := (← atVisit "keto" "T2") - (← atVisit "keto" "T0")
    let ref := (← atVisit "standard" "T2") - (← atVisit "standard" "T0")
    return External.mk "KETO-MINOX" e (low-ref)

def wang (scores audit : List String) : Option (List External) := do
  let fields : List (String × String × Float) := [
    ("hepatic_triglycerides","liver",1),("body_weight","weight",1),
    ("fat_mass","fat",1),("fasting_glucose","glucose",18)]
  fields.mapM fun (key,e,factor) => do
    let [checked] := audit.filter (·.startsWith (key++",")) | none
    guard (checked.endsWith ",compatible,compatible")
    let [line] := scores.filter (·.startsWith (key++",")) | none
    let [_,_,_,_,_,_,_,_,_,_,value,_] := line.splitOn "," | none
    return External.mk "Wang" e (factor*(← scalar value))

def header := "test,outcome,unit,training_trials,observed_mean_shift,source_mean_shift,prediction_abs_error,zero_abs_error,gain_vs_zero"

def report (data : Array Row) (targets : List External) : Option (List String) := do
  targets.mapM fun t => do
    let src := sourcesFor data t.marker t.trial
    guard (!src.isEmpty && src.all (·.study != t.trial))
    let forecasts := src.map fun s => delta (arm s.obs true) - delta (arm s.obs false)
    let names := String.intercalate "+" (src.map Source.study).toList
    let predicted := mean forecasts
    let error := (t.observed-predicted).abs
    let k := s!"{t.trial},{t.marker},{unit t.marker},{names},{t.observed},{predicted}"
    return s!"{k},{error},{t.observed.abs},{t.observed.abs-error}"

def run : IO UInt32 := do
  let some data ← load | return 2
  let file ← NutriForm.Paths.data "build/causal-diet/keto-means.tsv"
  let some a := keto (← IO.FS.lines file).toList | do
    IO.eprintln s!"{file}: invalid Keto study arm means or endpoint coverage"
    return 2
  let (contrasts,audit) ← CausalLipids.tables
  let some b := wang contrasts audit | do IO.eprintln "Invalid Wang contrasts or audit."; return 2
  let some lines := report data (a++b) | do
    IO.eprintln "Cannot predict the external diet contrasts. Check matching source endpoints and audited arm means."
    return 1
  IO.println header
  for s in lines do IO.println s
  return 0
end NutriForm.Validation.CausalExternal
