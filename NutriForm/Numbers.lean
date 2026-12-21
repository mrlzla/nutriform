module
public import Std

@[expose] public section
namespace CLI

/-- Parse decimal digits exactly, without a floating-point conversion. -/
def parseRat (s : String) : Option Rat := do
  let digits := if s.startsWith "-" then (s.drop 1).toString else s
  let (num, den) ← match digits.splitOn "/" with
    | [n, d] => do pure (← n.toNat?, ← d.toNat?)
    | [x] => match x.splitOn "." with
      | [a, b] => do
        let whole ← a.toNat?
        let part ← b.toNat?
        let scale := 10 ^ b.length
        pure (whole * scale + part, scale)
      | [n] => do pure (← n.toNat?, 1)
      | _ => none
    | _ => none
  guard (den != 0)
  return mkRat (if s.startsWith "-" then -(num : Int) else num) den

/-- Nearest-double quotient used wherever a decimal input enters a Float model. -/
def ratToFloat (x : Rat) : Float := Float.ofInt x.num / Float.ofNat x.den

/-- Parse a decimal or fraction as a finite Float. -/
def parseFloat (s : String) : Option Float := do
  let v := ratToFloat (← parseRat s)
  guard v.isFinite
  return v

def number (x : Rat) : String :=
  let n := x.num.natAbs * 100 / x.den
  let sign := if x < 0 then "-" else ""
  let digits := if n % 10 == 0 then toString (n % 100 / 10)
    else s!"{n % 100 / 10}{n % 10}"
  if x.den == 1 || 100 % x.den != 0 then toString x
  else s!"{sign}{n / 100}.{digits}"

namespace IR

/-- Round once at the display boundary, without converting to floating point. -/
def fmt (x : Rat) : String :=
  let n := (x.num.natAbs * 200 + x.den) / (2 * x.den)
  let sign := if x < 0 && n != 0 then "-" else ""
  s!"{sign}{n / 100}.{(n / 10) % 10}{n % 10}"

end IR
end CLI
