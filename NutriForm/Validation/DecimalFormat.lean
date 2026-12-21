module
public import NutriForm.Numbers
public import NutriForm.Validation.Sensitivity

/-! Correctly rounded decimal output from the exact value of a binary64 number. -/
@[expose] public section
namespace NutriForm.Validation

def pow10 (e : Int) : Rat :=
  if e ≥ 0 then ((10 ^ e.toNat : Nat) : Rat) else 1 / ((10 ^ (-e).toNat : Nat) : Rat)

def halfEven (r : Rat) : Nat :=
  let f := r.floor
  let rest := r - f
  (if rest > 1/2 || (rest == 1/2 && f % 2 == 1) then f + 1 else f).toNat

def trimZeros (cs : List Char) : List Char :=
  (cs.reverse.dropWhile (· == '0')).reverse

/-- Python's `%.12g` for the exact binary64 value, rounding half to even. -/
def formatG (x : Float) (digits : Nat := 12) : Option String := do
  guard (digits > 0)
  let q ← Sensitivity.binary64 x
  if q == 0 then return "0"
  let sign := if q < 0 then "-" else ""
  let a := if q < 0 then -q else q
  let mut e : Int := 0
  for _ in [:700] do
    if a < pow10 e then e := e - 1
    else if pow10 (e+1) ≤ a then e := e + 1
  guard (pow10 e ≤ a && a < pow10 (e+1))
  let mut n := halfEven (a * pow10 ((digits : Int) - 1 - e))
  if n == 10 ^ digits then
    n := n / 10
    e := e + 1
  let ds := (toString n).toList
  guard (ds.length == digits)
  if -4 ≤ e && e < digits then
    let (whole, frac) :=
      if e ≥ 0 then (ds.take (e.toNat+1), ds.drop (e.toNat+1))
      else (['0'], List.replicate ((-e).toNat - 1) '0' ++ ds)
    let frac := trimZeros frac
    return sign ++ String.ofList whole ++ (if frac.isEmpty then "" else "." ++ String.ofList frac)
  let frac := trimZeros ds.tail
  let size := toString e.natAbs
  let exponent := (if e < 0 then "e-" else "e+") ++ (if size.length < 2 then "0" else "") ++ size
  return sign ++ String.ofList (ds.take 1) ++
    (if frac.isEmpty then "" else "." ++ String.ofList frac) ++ exponent

end NutriForm.Validation
