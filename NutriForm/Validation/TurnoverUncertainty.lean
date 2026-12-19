module
public import NutriForm.Validation.TracerKinetics

/-! Sensitivity for aggregate endpoints with insufficient calibration units
    for participant prediction intervals. -/
@[expose] public section
namespace NutriForm.Validation.TurnoverUncertainty
open TracerKinetics

/-- A nonzero limiting fraction represents a compatible constant source.
    All curves pass through the same training baseline and observed follow-up.
    floorShare is a fraction of the material remaining at that follow-up. -/
def remaining (fraction floorShare elapsed : Float) : Option Float := do
  guard (fraction > 0 && fraction ≤ 1 && floorShare ≥ 0 && floorShare < 1 &&
    elapsed ≥ 0 && elapsed.isFinite)
  let a := fraction * floorShare
  return a + (1-a) * Float.pow ((fraction-a)/(1-a)) elapsed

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
