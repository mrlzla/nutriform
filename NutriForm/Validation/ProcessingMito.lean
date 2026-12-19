module
public import NutriForm.Validation.Benchmark
meta import NutriForm.Validation.Benchmark

/-! A same-substrate skeletal muscle respirometry transfer between exercise studies.
    The feeding trials in the processing benchmark do not supply this endpoint. -/
namespace NutriForm.Validation.ProcessingMito
open Benchmark

private structure TrainingArm where
  study : String
  arm : String
  weeks : Nat
  percentChange : Rat

/-- PMID 32827042, Fig. 2 and accompanying results. -/
private def hoffmann : TrainingArm :=
  ⟨"Hoffmann 2020", "Supervised endurance training, 8 weeks", 8, 45⟩

/-- PMC9369322, section 2.5 and Fig. 7, exercise arm. -/
private def marchant : TrainingArm :=
  ⟨"Marchant 2022", "Single-leg interval training, 6 weeks", 6, 29.5⟩

private def transfer (anchor target : TrainingArm) : Option Row := do
  guard (anchor.weeks > 0 && target.weeks > 0)
  let fixed := anchor.percentChange
  let byWeeks := fixed * target.weeks / anchor.weeks
  return ⟨target.study, target.arm, target.percentChange, 0, byWeeks,
    min byWeeks fixed, max byWeeks fixed⟩

public def suites : Option (List Suite) := do
  let train ← transfer hoffmann hoffmann
  let test ← transfer hoffmann marchant
  return [{
    name := "Exercise and muscle mitochondrial respiration"
    endpoint := "Change in ADP-stimulated octanoylcarnitine/malate oxygen flux"
    unit := "% from baseline"
    baselineName := "No change"
    mechanismName := "Exercise duration transfer"
    train := [train]
    test := [test]
    assumptions := "Same assay substrates, different training and populations. Bounds span proportional and fixed response scenarios. No UPF assignment."
  }]

#guard suites.any (fun ss => ss.length == 1 && ss.all Suite.valid)

#guard (do
  let ss ← suites
  let s ← ss.head?
  let (_, heldOut) ← assess s
  pure (heldOut.nStudies, heldOut.baseline, heldOut.model, heldOut.lower, heldOut.upper)) ==
    some (1, 29.5, 4.25, 4.25, 15.5)

end NutriForm.Validation.ProcessingMito
