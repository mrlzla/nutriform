module
public import NutriForm.Validation.Artery

/-! Effective appearance and disappearance rates for binary OCT readings.
    A two-state observation model, independent of the continuous burden scale. -/
@[expose] public section
namespace NutriForm.Validation.LesionTransitions
open Artery (Lesion Target mean sq personMeans Point)

structure Pair where
  person : Nat
  initial : Bool
  later : Bool
  deriving Repr

structure Rates where
  onRate : Float
  offRate : Float
  deriving Repr

/-- Invert a homogeneous two-state transition matrix. Nonpositive second
    eigenvalue cannot arise from finite continuous-time transition rates. -/
def identify (onProb offProb years : Float) : Option Rates := do
  let sum := onProb+offProb
  guard (onProb ≥ 0 && offProb ≥ 0 && sum < 1 && years.isFinite && years > 0)
  if sum == 0 then return ⟨0,0⟩
  let rate := -Float.log (1-sum)/years
  guard rate.isFinite
  return ⟨rate*(onProb/sum),rate*(offProb/sum)⟩

def probability (r : Rates) (present : Bool) (years : Float) : Float :=
  let v := r.onRate+r.offRate
  let p := if present then 1.0 else 0.0
  if v == 0 then p else
    let a := Float.exp (-years*v)
    p*a+(1-a)*(r.onRate/v)

def pairs (t : Target) (rows : Array Lesion) : Option (Array Pair) :=
  rows.mapM fun r => do
    let (a,b) : Float × Float ← match t with
      | .immune => some (r.macrophage,r.macrophage1)
      | .rupture => some (r.rupture,r.rupture1)
      | .thrombus => some (r.thrombus,r.thrombus1)
      | _ => none
    guard ((a == 0 || a == 1) && (b == 0 || b == 1))
    return ⟨r.person,a == 1,b == 1⟩

def conditional (data : Array Pair) (present : Bool) : Option Float := do
  let rows := data.filter (·.initial == present)
  guard (!rows.isEmpty)
  return mean (personMeans (rows.map fun x => Point.mk x.person 0 (if x.later then 1 else 0)) (·.y))

def fit (data : Array Pair) : Option Rates := do
  let onset ← conditional data false
  let persistence ← conditional data true
  identify onset (1-persistence) 0.5

def span (xs : Array Float) : String :=
  match xs[0]? with
  | none => "undefined"
  | some a => s!"{xs.foldl min a}..{xs.foldl max a}"

def evaluate (t : Target) (data : Array Lesion) : Option (List String) := do
  let rows ← pairs t data
  let ids := (rows.toList.map (·.person)).eraseDups
  let full ← fit rows
  let mut valid := #[]
  let mut persistence := #[]
  let mut calibrated := #[]
  let mut prior := #[]
  for id in ids do
    let train := rows.filter (·.person != id)
    let test := rows.filter fun p => p.person == id && (t == .immune || !p.initial)
    let rates := fit train
    if let some r := rates then valid := valid.push r
    if test.isEmpty then continue
    let mut losses := #[]
    for x in test do
      -- A missing opposite stratum prevents estimating both rates. The
      -- observed half-year probability for the supported stratum still exists.
      let p ← conditional train x.initial
      let q := (rates.map fun r => probability r x.initial 0.5).getD p
      guard ((q-p).abs < 0.0000001)
      losses := losses.push (sq (q - if x.later then 1 else 0))
    calibrated := calibrated.push (mean losses)
    persistence := persistence.push (mean (test.map fun p => if p.initial == p.later then 0 else 1))
    let selected := data.filter fun l => l.person != id && l.usable t
    let avg := mean (personMeans (selected.map fun l => Point.mk l.person 0 (l.observed t)) (·.y))
    prior := prior.push (mean (test.map fun p => sq (avg - if p.later then 1 else 0)))
  let pos := rows.filter (·.initial)
  let neg := rows.filter (!·.initial)
  return [s!"{t.label} onset={(neg.filter (·.later)).size}/{neg.size} disappearance={(pos.filter (!·.later)).size}/{pos.size} onPerYear={full.onRate} offPerYear={full.offRate}",
    s!"  deletePersonFits={valid.size}/{ids.length} on={span (valid.map (·.onRate))} off={span (valid.map (·.offRate))}",
    s!"  heldOutPeople={calibrated.size} Brier mean={mean prior} unchanged={mean persistence} transition={mean calibrated}"]

def report (data : Array Lesion) : Option (List String) := do
  let lines ← [Target.immune,.rupture,.thrombus].mapM fun t => evaluate t data
  return lines.flatten

end NutriForm.Validation.LesionTransitions
