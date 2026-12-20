module
public import NutriForm.Validation.TracerKinetics
public import NutriForm.Validation.Sensitivity
public import NutriForm.Validation.Sigmoid

/-! Sensitivity for aggregate endpoints with insufficient calibration units
    for participant prediction intervals. -/
@[expose] public section
namespace NutriForm.Validation.TurnoverUncertainty
open TracerKinetics

open Sensitivity (binary64)
open Logistic (expBracket)

def remainingTolerance : Rat := 1/100000000

/-- Propose a decay range from the numerical logarithm. Verify its
    endpoints by comparing enclosures of exp(-decay) with the exact base. -/
def decayBounds (base proposal : Rat) : Option (Rat × Rat) := do
  let slack := max 1 proposal / 1000000000000
  let lo := max 0 (proposal-slack)
  let hi := proposal+slack
  guard (0 ≤ hi && base ≤ (expBracket lo).1 && (expBracket hi).2 ≤ base)
  return (lo,hi)

/-- Compare the binary64 result with a rational enclosure of the model on
    the exact binary64 inputs. -/
def checkRemaining (fraction floorShare elapsed proposal actual : Float) : Option Unit := do
  let f ← binary64 fraction
  let s ← binary64 floorShare
  let t ← binary64 elapsed
  let p ← binary64 proposal
  let y ← binary64 actual
  let a := f*s
  let base := (f-a)/(1-a)
  guard (0 ≤ a && a < 1 && 0 < base && 0 ≤ t)
  let (lo,hi) ← decayBounds base p
  let lower := a + (1-a)*(expBracket (hi*t)).1
  let upper := a + (1-a)*(expBracket (lo*t)).2
  guard (y-remainingTolerance ≤ lower && upper ≤ y+remainingTolerance)

/-- A nonzero limiting fraction represents a compatible constant source.
    All curves pass through the same training baseline and observed follow-up.
    floorShare is a fraction of the material remaining at that follow-up. -/
def remaining (fraction floorShare elapsed : Float) : Option Float := do
  guard (fraction > 0 && fraction ≤ 1 && floorShare ≥ 0 && floorShare < 1 &&
    elapsed ≥ 0 && elapsed.isFinite)
  let a := fraction * floorShare
  let base := (fraction-a)/(1-a)
  let candidate := a + (1-a) * Float.pow base elapsed
  let _ ← checkRemaining fraction floorShare elapsed (-Float.log base) candidate
  return candidate

def scenarios (fraction elapsed : Float) : Option (List Float) :=
  [0.0,0.25,0.5,0.75,0.9].mapM fun f => remaining fraction f elapsed

def comparison (name : String) (observed fixed : Float) (values : List Float) : Option String := do
  let first ← values.head?
  guard (values.all Float.isFinite && observed.isFinite && fixed.isFinite)
  let avg := values.sum / Float.ofNat values.length
  let lo := values.foldl min first
  let hi := values.foldl max first
  let signed := avg - observed
  let verdict := if observed < lo then "all-high" else if observed > hi then "all-low" else "inside"
  return s!"{name} observed={observed} fixed={fixed} simple={first} average={avg} " ++
    s!"range={lo}..{hi} {verdict} signed={signed} fixedAE={(fixed-observed).abs} " ++
    s!"simpleAE={(first-observed).abs} averageAE={signed.abs}"

def report : Option (List String) := do
  let mut out := ["Sensitivity only. Ranges span alternative assumptions and have no probability level."]
  let mut flatInputs := []
  for t in [elevated,flat] do
    let (a,b,c) ← recovery t.entry t.disappearance 3
    flatInputs := b :: flatInputs
    out := out ++ [s!"Shaikh {t.tissue} -> Nielsen (same external mean) observed=0.405 empirical={shortWindow t} flatInput={b} inputRange={a}..{c}"]
  let mix := flatInputs.sum/2
  out := out ++ [s!"Equal tissue weights conditional on flat input mean={mix} signed={mix-0.405}"]
  let repaired := (← scenarios 0.5 (12/22)).map (1-·)
  out := out ++ [← comparison "Hong" (4/14) 0.5 repaired,
    ← comparison "Kakizaki" (21/41) 0.5 repaired]
  for t in clotChecks do
    let (a,b) := matched t.useMean
    let volumes := (← scenarios (b/a) (t.days*12/365)).map (· * t.before)
    out := out ++ [← comparison t.name t.after (t.before*b/a) volumes]
  return out
end NutriForm.Validation.TurnoverUncertainty
