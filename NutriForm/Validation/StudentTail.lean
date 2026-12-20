module
public import NutriForm.Validation.Sensitivity

/-! Rational enclosures of the two-sided Student t tail `P(|T| ≥ τ)` for an integer
    number of degrees of freedom `ν`. The reference is the closed form of Abramowitz and
    Stegun 26.7.3–4. Even `ν` needs one square root. Odd `ν` also needs `arctan` and `π`.
    Their bounds use the alternating arctan series with argument reduction and twenty-digit
    bounds on `π`. The proofs are in `StudentTailProofs`. -/
@[expose] public section
namespace NutriForm.Validation.StudentTail

/-- A closed interval with rational ends. -/
structure Box where
  lo : Rat
  hi : Rat
  deriving Repr, BEq

def piLo : Rat := 314159265358979323846 / 100000000000000000000
def piHi : Rat := 314159265358979323847 / 100000000000000000000

/-- `n / 2^p ≤ √x < (n+1) / 2^p` for `x ≥ 0`, with `n = ⌊√⌊x 4^p⌋⌋`. -/
def sqrtBox (x : Rat) (p : Nat := 96) : Box :=
  let n := Nat.sqrt (x * 4 ^ p).floor.toNat
  ⟨(n : Rat) / 2 ^ p, ((n + 1 : Nat) : Rat) / 2 ^ p⟩

/-- `∏_{i<k} (2i+1)/(2i+2)` for even `ν`, or `∏_{i<k} (2i+2)/(2i+3)` for odd `ν`. -/
def coef (odd : Bool) : Nat → Rat
  | 0 => 1
  | k + 1 => coef odd k *
      (if odd then ((2*k+2 : Nat) : Rat) / ((2*k+3 : Nat) : Rat)
       else ((2*k+1 : Nat) : Rat) / ((2*k+2 : Nat) : Rat))

/-- `Σ_{k < ⌊ν/2⌋} coef k · c²ᵏ`, the finite series in `cos² θ`. -/
def series (ν : Nat) (c2 : Rat) : Rat :=
  ((List.range (ν / 2)).map fun k => coef (ν % 2 == 1) k * c2 ^ k).sum

def atanTerm (q : Rat) (k : Nat) : Rat := q ^ (2*k+1) / ((2*k+1 : Nat) : Rat)

def atanPartial (q : Rat) (n : Nat) : Rat :=
  ((List.range n).map fun i => (-1) ^ i * atanTerm q i).sum

/-- For `0 ≤ q < 1`, the partial sums with `2n` and `2n+1` terms bracket `arctan q`. -/
def atanSmall (q : Rat) (n : Nat) : Box := ⟨atanPartial q (2*n), atanPartial q (2*n+1)⟩

/-- `arctan q` for `0 ≤ q ≤ 1`. Above one half, use
    `arctan q = arctan (1/2) + arctan ((2q - 1)/(2 + q))`. -/
def atanUnit (q : Rat) (n : Nat) : Box :=
  if q ≤ 1/2 then atanSmall q n
  else ⟨(atanSmall (1/2) n).lo + (atanSmall ((2*q - 1) / (2 + q)) n).lo,
        (atanSmall (1/2) n).hi + (atanSmall ((2*q - 1) / (2 + q)) n).hi⟩

/-- `arctan q` for `q ≥ 0`, using `π/2 - arctan (1/q)` above one. -/
def atanBox (q : Rat) (n : Nat := 20) : Box :=
  if q ≤ 1 then atanUnit q n
  else ⟨piLo / 2 - (atanUnit (1/q) n).hi, piHi / 2 - (atanUnit (1/q) n).lo⟩

/-- Even `ν`: `1 - τ S / √(ν + τ²)`. -/
def evenBox (ν : Nat) (τ : Rat) : Box :=
  ⟨1 - τ * series ν ((ν : Rat) / ((ν : Rat) + τ * τ)) / (sqrtBox ((ν : Rat) + τ * τ)).lo,
   1 - τ * series ν ((ν : Rat) / ((ν : Rat) + τ * τ)) / (sqrtBox ((ν : Rat) + τ * τ)).hi⟩

/-- Odd `ν`, lower end of `X = arctan (τ/√ν) + τ √ν S / (ν + τ²)`. -/
def oddLow (ν : Nat) (τ : Rat) : Rat :=
  (atanBox (τ / (sqrtBox ν).hi)).lo +
    τ * (sqrtBox ν).lo * series ν ((ν : Rat) / ((ν : Rat) + τ * τ)) / ((ν : Rat) + τ * τ)

/-- Odd `ν`, upper end of the same quantity. -/
def oddHigh (ν : Nat) (τ : Rat) : Rat :=
  (atanBox (τ / (sqrtBox ν).lo)).hi +
    τ * (sqrtBox ν).hi * series ν ((ν : Rat) / ((ν : Rat) + τ * τ)) / ((ν : Rat) + τ * τ)

/-- Odd `ν`: `1 - 2X/π`. -/
def oddBox (ν : Nat) (τ : Rat) : Box := ⟨1 - 2 * oddHigh ν τ / piLo, 1 - 2 * oddLow ν τ / piHi⟩

/-- Enclose the two-sided tail at `τ ≥ 0` with `ν ≥ 1` degrees of freedom. -/
def tailBox (ν : Nat) (τ : Rat) : Box := if ν % 2 == 0 then evenBox ν τ else oddBox ν τ

/-- Absolute tolerance for a published p-value. -/
def tolerance : Rat := 1 / 10 ^ 13

/-- Largest distance from `q` to the enclosed tail, if it is within the tolerance. -/
def certify (ν : Nat) (t p : Float) : Option Rat := do
  guard (ν > 0)
  let τ ← Sensitivity.binary64 t
  let q ← Sensitivity.binary64 p
  guard (0 ≤ τ)
  let b := tailBox ν τ
  let err := max (q - b.lo) (b.hi - q)
  guard (b.lo ≤ b.hi && err ≤ tolerance)
  return err

end NutriForm.Validation.StudentTail
