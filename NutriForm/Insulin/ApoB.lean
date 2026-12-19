module
public import Std

/-! Absolute measured ApoB in mg/dL. Calendar times are in years. A normalized
LDL particle pool and an LDL-C concentration are not ApoB measurements. -/
@[expose] public section
namespace NutriForm.Insulin.ApoB

structure Reading where
  year : Rat
  mgDl : Rat
  deriving Repr, DecidableEq

structure History where
  first : Reading
  last : Reading
  area : Rat
  widestGap : Rat
  lower : Rat
  upper : Rat
  deriving Repr, DecidableEq

def History.duration (h : History) := h.last.year - h.first.year
def History.average (h : History) := h.area / h.duration

def interval (a b : Reading) := (b.year-a.year)*(b.mgDl+a.mgDl)/2

def append (h : History) (r : Reading) : Option History := do
  guard (h.last.year < r.year ∧ 0 ≤ r.mgDl)
  let dt := r.year-h.last.year
  return ⟨h.first,r,h.area+interval h.last r,max h.widestGap dt,
    h.lower + dt*min h.last.mgDl r.mgDl, h.upper + dt*max h.last.mgDl r.mgDl⟩

/-- Trapezoidal integral over the recorded interval only. No imputed childhood
values or extension past the last measurement. -/
def integrate (values : List Reading) : Option History := do
  let a :: b :: tail := values | none
  guard (0 ≤ a.year ∧ 0 ≤ a.mgDl)
  (b :: tail).foldlM append ⟨a,a,0,0,0,0⟩

/-- Treatment contrast scenario. Gap rises linearly from zero to the achieved
control-minus-treatment difference over onset years, then stays constant.
A zero onset is an immediate, sustained difference. -/
def gapArea (difference years onset : Rat) : Option Rat := do
  guard (0 ≤ difference ∧ 0 < years ∧ 0 ≤ onset ∧ onset ≤ years)
  return difference*(years-onset/2)

end NutriForm.Insulin.ApoB
