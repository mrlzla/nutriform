module
public import Std

@[expose] public section
namespace NutriForm.Validation.Logistic

/-- Round down to a multiple of the reciprocal of the scale. -/
def roundDown (scale q : Rat) : Rat := ((q * scale).floor : Rat) / scale

/-- Round up to a multiple of the reciprocal of the scale. -/
def roundUp (scale q : Rat) : Rat := ((q * scale).ceil : Rat) / scale

def expUnits : Nat := 2 ^ 150

def expScale : Rat := expUnits

def outputScale : Rat := 2 ^ 80

def scaledExp (units : Int) : Rat := (units : Rat) / expScale

/-- Square the bounds in fixed-point units, rounding each integer division outward. -/
def squareExpUnits : Nat → Int × Int → Int × Int
  | 0, bounds => bounds
  | n + 1, (lo, hi) =>
      squareExpUnits n (lo * lo / (expUnits : Int), - (-(hi * hi) / (expUnits : Int)))

/-- Bounds for exp(-x) on nonnegative x using range reduction and rounded squaring. -/
def expBracket (x : Rat) : Rat × Rat :=
  let t := x / (2 ^ 80)
  let lo := (max 0 (1 - t) * expScale).floor
  let hi := (1 / (1 + t) * expScale).ceil
  let (l, h) := squareExpUnits 80 (lo, hi)
  (scaledExp l, scaledExp h)

/-- Enclose the sigmoid in dyadic bounds with denominator dividing 2^80. -/
def bracket (z : Rat) : Option (Rat × Rat) :=
  let x := if 0 ≤ z then z else -z
  let (lo, hi) := expBracket x
  let lower := roundDown outputScale (1 / (1 + hi))
  let upper := roundUp outputScale (1 / (1 + lo))
  some (if 0 ≤ z then (lower, upper) else (1 - upper, 1 - lower))

end NutriForm.Validation.Logistic
