module
public import Std

/-! Piecewise-linear curves, with no extrapolation outside the supplied window.
Time is measured in minutes. The caller chooses consistent concentration units. -/
@[expose] public section
namespace NutriForm.Insulin.Exposure

structure Sample where
  minute : Rat
  value : Rat
  deriving Repr, DecidableEq

structure Metrics where
  baseline : Rat
  peak : Rat
  peakMinute : Rat
  last : Sample
  total : Rat := 0
  positive : Rat := 0
  minutesAbove : Rat := 0
  deriving Repr, DecidableEq

def Metrics.rise (x : Metrics) := x.peak - x.baseline
def Metrics.net (x : Metrics) := x.total - x.baseline * x.last.minute
def Metrics.endChange (x : Metrics) := x.last.value - x.baseline

/-- Time strictly above a level, given the signed distances at both ends.
A crossing splits the segment at its interpolated zero. -/
def above (dt a b : Rat) : Rat :=
  if 0 < a then
    if 0 ≤ b then dt else dt*a/(a-b)
  else if 0 < b then dt*b/(b-a) else 0

def positiveArea (dt a b : Rat) := above dt a b * (max 0 a + max 0 b) / 2

def advance (level : Rat) (x : Metrics) (p : Sample) : Option Metrics := do
  let dt := p.minute - x.last.minute
  guard (0 < dt ∧ 0 ≤ p.value)
  let a := x.last.value
  return {x with
    peak := max x.peak p.value
    peakMinute := if x.peak < p.value then p.minute else x.peakMinute
    last := p
    total := x.total + dt*(a+p.value)/2
    positive := x.positive + positiveArea dt (a-x.baseline) (p.value-x.baseline)
    minutesAbove := x.minutesAbove + above dt (a-level) (p.value-level)}

/-- Require a time-zero reading and at least one later sample. -/
def analyze (xs : List Sample) (level : Rat) : Option Metrics := do
  let first :: rest := xs | none
  guard (first.minute = 0 ∧ 0 ≤ first.value ∧ 0 ≤ level ∧ rest ≠ [])
  let start : Metrics := {baseline := first.value,peak := first.value,peakMinute := 0,last := first}
  rest.foldlM (advance level) start

/-- Illustrations in mg/dL. Different peaks, equal two-hour exposure. -/
def brief : List Sample := [⟨0,90⟩,⟨30,150⟩,⟨60,90⟩,⟨120,90⟩]
def broad : List Sample := [⟨0,90⟩,⟨60,120⟩,⟨120,90⟩]
def sustained : List Sample := [⟨0,90⟩,⟨60,150⟩,⟨120,90⟩]

end NutriForm.Insulin.Exposure
