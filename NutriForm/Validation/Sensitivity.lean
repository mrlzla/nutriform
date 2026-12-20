module
public import Std

/-! Exact checks for a sensitivity curve with binary64 coefficients.
    Keep the real-number proofs out of the executable's import graph. -/
@[expose] public section
namespace NutriForm.Validation.Sensitivity

/-- Interpret the IEEE 754 bit pattern, including subnormals and both zeros.
    Exponent 2047 covers both infinities and all NaN payloads. -/
def binary64 (v : Float) : Option Rat := do
  let bits := v.toBits.toNat
  let exponent := bits / 2^52 % 2048
  guard (exponent != 2047)
  let mantissa : Nat := bits % 2^52 + (if exponent == 0 then 0 else 2^52)
  let signed : Int := if bits < 2^63 then (mantissa : Int) else -(mantissa : Int)
  let e := max 1 exponent
  return mkRat (signed * (2 : Int)^(e-1075)) (2^(1075-e))

/-- For d > 0, compare p with x / √d without computing a square root.
    A sign check is essential before squaring either side. -/
def below (p x d : Rat) : Prop :=
  (p ≤ 0 ∧ 0 ≤ x) ∨ (0 ≤ p ∧ 0 ≤ x ∧ p*p*d ≤ x*x) ∨
  (p ≤ 0 ∧ x ≤ 0 ∧ x*x ≤ p*p*d)

instance (p x d : Rat) : Decidable (below p x d) := by unfold below; infer_instance

/-- Integers represent millionths, with a closed half-unit rounding cell. -/
def accepts (center x d : Rat) (n : Int) : Prop :=
  0 < d ∧ below ((n : Rat)/1000000 - 1/2000000 - center) x d ∧
    below (center - (n : Rat)/1000000 - 1/2000000) (-x) d

instance (c x d : Rat) (n : Int) : Decidable (accepts c x d n) := by
  unfold accepts
  infer_instance

/-- Integer square root proposes a candidate. Only the exact comparisons
    can authorize a result, including when a proposal lands on a tie. -/
def rounded (center x d : Rat) : Option Int :=
  if d ≤ 0 then none else
    let square := x*x*1000000000000/d
    let magnitude : Int := Nat.sqrt (square.num.natAbs / square.den)
    let n := (center*1000000).floor + (if x < 0 then -magnitude else magnitude)
    [n,n-1,n+1,n+2].find? fun k => decide (accepts center x d k)

def decimal (n : Int) : String :=
  let sign := if n < 0 then "-" else ""
  let digits := (toString (1000000 + n.natAbs % 1000000)).drop 1
  s!"{sign}{n.natAbs / 1000000}.{digits}"

structure Model where
  a : Rat
  beta : Rat
  total : Rat
  ratio : Rat

def fromFit (a beta total ratio : Float) : Option Model := do
  return ⟨← binary64 a, ← binary64 beta, ← binary64 total, ← binary64 ratio⟩

structure Effects where
  indirect : Int
  direct : Int
  deriving BEq, Repr

def evaluate (f : Model) (rho : Rat) : Option Effects := do
  guard (0 < f.ratio && -1 < rho && rho < 1)
  let d := 1-rho*rho
  let shift := f.a * rho * f.ratio
  let indirect ← rounded (f.a*f.beta) (-shift) d
  let direct ← rounded (f.total-f.a*f.beta) shift d
  return ⟨indirect,direct⟩

/-- Public boundary between the fitted binary64 parameters and exact checks. -/
def evaluateFit (a beta total ratio : Float) (rho : Rat) : Option Effects :=
  (fromFit a beta total ratio).bind (evaluate · rho)

end NutriForm.Validation.Sensitivity
