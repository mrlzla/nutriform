module
public import NutriForm.Validation.Benchmark
meta import NutriForm.Validation.Benchmark

/-! Cohort-level exercise adaptation with distinct assay readouts. -/
namespace NutriForm.Validation.MitoAdaptation
open Benchmark

/-- Fraction of the asymptotic response reached in an uninterrupted training block. -/
public def trainingFraction (days halfResponseDays : Nat) : Option Rat := do
  guard (halfResponseDays > 0)
  return (days : Rat) / ((days : Rat) + halfResponseDays)

/-- Calibrate an assay change at `anchorDays` and project it over `days`. -/
public def trainingChange (anchorChange : Rat) (anchorDays days halfResponseDays : Nat) : Option Rat := do
  guard (anchorDays > 0)
  let anchor ← trainingFraction anchorDays halfResponseDays
  let target ← trainingFraction days halfResponseDays
  return anchorChange * target / anchor

/-- Remaining fraction of an acquired response after a break. `dailyRetention` is in [0,1]. -/
public def retainedChange (change dailyRetention : Rat) (days : Nat) : Option Rat := do
  guard (0 ≤ dailyRetention && dailyRetention ≤ 1)
  return change * dailyRetention ^ days

/-- ATP flux when oxygen flux is in O₂ molecules or moles of O₂ and P/O is per oxygen atom.
Use values from the same substrate, respiratory state, and preparation. -/
public def atpFlux (oxygenFlux phosphatePerOxygenAtom : Rat) : Option Rat := do
  guard (0 ≤ oxygenFlux && 0 ≤ phosphatePerOxygenAtom)
  return 2 * oxygenFlux * phosphatePerOxygenAtom

/-- Respiratory coupling index from measured OXPHOS and LEAK oxygen flux. -/
public def couplingIndex (oxphos leak : Rat) : Option Rat := do
  guard (0 < oxphos && 0 ≤ leak && leak ≤ oxphos)
  return 1 - leak / oxphos

private structure Point where
  study : String
  arm : String
  days : Nat
  change : Rat

private def pct (before after : Rat) : Rat := 100 * (after / before - 1)

private def trainingRow (anchor target : Point) : Option Row := do
  let center ← trainingChange anchor.change anchor.days target.days 28
  let faster ← trainingChange anchor.change anchor.days target.days 14
  let slower ← trainingChange anchor.change anchor.days target.days 56
  return ⟨target.study, target.arm, target.change, 0, center, min faster slower, max faster slower⟩

private def linearBaseline (anchor target : Point) : Rat :=
  anchor.change * target.days / anchor.days

private def hoffmann : Point :=
  ⟨"Hoffmann 2020", "Supervised endurance training", 56, 45⟩

private def respirationTargets : List Point := [
  ⟨"Marchant 2022", "Single-leg interval training", 42, 29.5⟩,
  ⟨"Pesta 2011", "Endurance training in normoxia", 70, pct 14.9 33.0⟩]

private def respiration : Option Suite := do
  return {
    name := "Training and lipid-supported respiratory capacity"
    endpoint := "Vastus lateralis ADP-stimulated octanoylcarnitine/malate oxygen flux"
    unit := "% from pre-training"
    baselineName := "No change"
    mechanismName := "Saturating duration transfer"
    train := [← trainingRow hoffmann hoffmann]
    test := ← respirationTargets.mapM (trainingRow hoffmann)
    assumptions := "Tissue-mass flux relative to baseline. Same substrates, different populations and workloads. Half-response scenarios of 14 to 56 days."
  }

-- Hunter Table 1 gives group-mean RCR (P/L), so the inverse is a group-mean proxy.
private def hunter : Point :=
  ⟨"Hunter 2019", "Aerobic cycling; midpoint of the 8–16 week window", 84,
    100 * (1 / (2.7 : Rat) - 1 / 2.6)⟩

private def couplingTargets : List Point := [
  ⟨"Pesta 2011", "Endurance training in normoxia, octanoylcarnitine/malate", 70,
    100 * (0.52 - 0.37)⟩,
  ⟨"van Schaardenburgh 2017", "Pooled calf raise and walking, octanoylcarnitine/malate", 56,
    100 * (0.40 - 0.48)⟩]

private def coupling : Option Suite := do
  return {
    name := "Training and respiratory coupling control"
    endpoint := "Change in lipid-supported 1 − LEAK/OXPHOS"
    unit := "percentage points"
    baselineName := "Stable coupling"
    mechanismName := "Assay-specific coupling duration transfer"
    train := [← trainingRow hunter hunter]
    test := ← couplingTargets.mapM (trainingRow hunter)
    assumptions := "Lipid substrates differ by acyl chain and calf muscle is included. Hunter uses inverse mean RCR. Calf values are approximate figure reads. This is a respiratory control index."
  }

private def wibomMixed : Point :=
  ⟨"Wibom 1992", "Mixed-substrate ATP production", 42, pct 7.5 12.4⟩

private def wibomLipid : Point :=
  ⟨"Wibom 1992", "Palmitoylcarnitine/malate ATP production", 42, pct 2.43 4.27⟩

private def atpTargets : List (Point × Point) := [
  (wibomMixed, ⟨"Starritt 1999", "Mixed substrates, 5 days", 5, pct 3.26 5.03⟩),
  (wibomMixed, ⟨"Starritt 1999", "Mixed substrates, 10 days", 10, pct 3.26 7.70⟩),
  (wibomLipid, ⟨"Starritt 1999", "Palmitoylcarnitine/malate, 5 days", 5, pct 1.62 2.50⟩),
  (wibomLipid, ⟨"Starritt 1999", "Palmitoylcarnitine/malate, 10 days", 10, pct 1.62 4.24⟩)]

private def atp : Option Suite := do
  return {
    name := "Training and ex vivo mitochondrial ATP production"
    endpoint := "Bioluminescent ATP production by isolated vastus lateralis mitochondria per kg muscle"
    unit := "% from pre-training"
    baselineName := "No change"
    mechanismName := "Substrate-matched ATP duration transfer"
    train := [← trainingRow wibomMixed wibomMixed, ← trainingRow wibomLipid wibomLipid]
    test := ← atpTargets.mapM (fun (anchor, target) => trainingRow anchor target)
    assumptions := "Mixed substrates are pyruvate, palmitoylcarnitine, α-ketoglutarate and malate. ATP gains are independently calibrated."
  }

private def ryan : Point :=
  ⟨"Ryan 2013", "Forearm NIRS-derived fitted half-time; rounded to 8 days", 8, 50⟩

-- Wibom Table 2. Condition on the measured training gain to test retention only.
private def retentionTargets : List Point := [
  ⟨"Wibom 1992", "Mixed substrates", 21, 100 * (10.2 - 7.5) / (12.4 - 7.5)⟩,
  ⟨"Wibom 1992", "Palmitoylcarnitine/malate", 21, 100 * (3.74 - 2.43) / (4.27 - 2.43)⟩,
  ⟨"Wibom 1992", "Pyruvate/malate", 21, 100 * (2.40 - 2.24) / (3.20 - 2.24)⟩]

private def retentionRow (target : Point) : Option Row := do
  let center ← retainedChange 100 0.914 target.days
  let low ← retainedChange 100 0.90 target.days
  let high ← retainedChange 100 0.94 target.days
  return ⟨target.study, target.arm, target.change, 100, center, low, high⟩

private def retention : Option Suite := do
  return {
    name := "Detraining and retained muscle ATP capacity"
    endpoint := "Fraction of training gain remaining over pre-training"
    unit := "% of acquired gain"
    baselineName := "No loss of trained gain"
    mechanismName := "Exponential decay from forearm NIRS"
    train := [← retentionRow ryan]
    test := ← retentionTargets.mapM retentionRow
    assumptions := "Cross-assay stress test. Apply 0.914 daily retention from the fitted 7.7-day forearm half-time to trained leg ATP capacity. Bounds vary daily retention from 0.90 to 0.94."
  }

private def meex : Point :=
  ⟨"Meex 2010", "Normoglycemic cohort, combined endurance and resistance exercise", 84, 7⟩

private def flexibilityTargets : List Point := [
  ⟨"Mancilla Fuentes 2022", "HIIT with water", 84, 24⟩,
  ⟨"Mancilla Fuentes 2022", "HIIT with carbohydrate and protein drink", 84, 15⟩]

private def flexibility : Option Suite := do
  return {
    name := "Training and insulin-stimulated metabolic flexibility"
    endpoint := "Whole-body clamp-minus-fasting respiratory exchange ratio (ΔRER)"
    unit := "% from pre-training ΔRER"
    baselineName := "No change"
    mechanismName := "Duration transfer of whole-body substrate switching"
    train := [← trainingRow meex meex]
    test := ← flexibilityTargets.mapM (trainingRow meex)
    assumptions := "Both cohorts are overweight or obese and did not have diagnosed diabetes. Clamp protocols and exercises differ. The endpoint integrates fuel use across tissues."
  }

public def suites : Option (List Suite) := do
  return [← respiration, ← coupling, ← atp, ← retention, ← flexibility]

/-- Held-out, study-weighted error for simpler competing predictions, in suite order. -/
public def competitorScores : Option (List (String × Scores)) := do
  let respiratory ← respiration
  let coupled ← coupling
  let produced ← atp
  let retained ← retention
  let flexible ← flexibility
  let fixedCapacity ← score (respiratory.test.map fun r => { r with baseline := hoffmann.change })
  let linearCapacity ← score (respiratory.test.zipWith
    (fun r target => { r with baseline := linearBaseline hoffmann target }) respirationTargets)
  let fixedCoupling ← score (coupled.test.map fun r => { r with baseline := hunter.change })
  let fixedATP ← score (produced.test.zipWith
    (fun r (anchor, _) => { r with baseline := anchor.change }) atpTargets)
  let linearATP ← score (produced.test.zipWith
    (fun r (anchor, target) => { r with baseline := linearBaseline anchor target }) atpTargets)
  let reset ← score (retained.test.map fun r => { r with baseline := 0 })
  -- Equal-weight pooling of Meex's two cohorts (+7% and +63%).
  let pooled ← score (flexible.test.map fun r => { r with baseline := 35 })
  return [("Fixed capacity", fixedCapacity), ("Linear capacity", linearCapacity),
    ("Fixed coupling", fixedCoupling), ("Fixed ATP", fixedATP), ("Linear ATP", linearATP),
    ("Reset retained gain", reset), ("Pooled flexibility", pooled)]

#guard trainingChange 45 56 56 28 == some 45
#guard trainingChange 45 56 0 28 == some 0
#guard trainingChange 45 0 56 28 == none
#guard trainingFraction 56 0 == none
#guard retainedChange 45 0.9 0 == some 45
#guard retainedChange 45 1.1 3 == none
#guard atpFlux 10 2.5 == some 50
#guard couplingIndex 50 10 == some 0.8
#guard couplingIndex 10 50 == none
#guard suites.any (fun ss => ss.length == 5 && ss.all Suite.valid)
#guard (suites.bind (·.mapM assess)).any (fun ss => ss.map (·.2.nStudies) == [2,2,1,1,1])
#guard competitorScores.any (fun scores => scores.length == 7)

end NutriForm.Validation.MitoAdaptation
