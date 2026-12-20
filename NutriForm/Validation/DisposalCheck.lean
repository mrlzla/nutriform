module
public import NutriForm.Validation.ChallengeCheck

/-! Day-only insulin dose profiles. Compute activation on exact decoded
    concentrations, then verify both nonnegative gains and the grid choice. -/
@[expose] public section
namespace NutriForm.Validation.Disposal
open ChallengeNNLS

abbrev Day := List (Rat × Rat)
def grid := (List.range' 2 399).map fun i => (i * 5 : Nat)

def design (day : Day) (k : Rat) : List (Row Rat) :=
  day.map fun (i,y) => ⟨1, i*i/(i*i + k*k), y⟩

def objective (rows : List (Row Rat)) (b : Gains Rat) : Rat :=
  (rows.map fun r => (r.level*b.level + r.rate*b.rate - r.observed)^2).sum

/-- An exact optimum on one grid slice, using the same nonnegative
    least-squares conditions as the challenge models. -/
def slice (day : Day) (k : Nat) : Option Rat := do
  let rows := design day k
  let s := moments rows
  let b ← (propose s).find? fun a => decide (kkt s a)
  return objective rows b

def dominates (day : Day) (value : Rat) (k : Nat) : Bool :=
  match slice day k with
  | none => false
  | some optimum => decide (value ≤ optimum)

def decode (level rd : Array Float) : Option Day := do
  guard (level.size == 3 && rd.size == 3)
  (level.zip rd).toList.mapM fun (i,y) => do
    let x ← Sensitivity.binary64 i
    guard (x > 0)
    return (x, ← Sensitivity.binary64 y)

/-- Reject any missing grid slice. The returned dose must be exactly on
    the requested grid and both decoded gains must be within tolerance. -/
def verify (day : Day) (candidates : List Nat) (k basal reserve : Float) :
    Option (Gains Rat) := do
  let dose ← Sensitivity.binary64 k
  guard (candidates.any fun i => (i : Rat) == dose)
  let b ← decodeGains ⟨basal,reserve⟩
  let rows := design day dose
  let witness ← certify rows b
  let loss := objective rows witness
  guard (candidates.all (dominates day loss))
  return witness

end NutriForm.Validation.Disposal
