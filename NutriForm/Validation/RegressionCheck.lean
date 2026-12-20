module
public import NutriForm.Validation.RegressionWitness
public import NutriForm.Validation.Sensitivity
public import NutriForm.Statistics

/-! A posteriori verification of dense, unweighted least-squares coefficients.
    Check an exact witness, not the numerical path that produced either vector. -/
@[expose] public section
namespace NutriForm.Validation.Regression

/-- Cache the entries, especially Gram entries reused in the inverse check. -/
def materialize {n : Nat} {α : Type} (f : Fin n → α) : Fin n → α :=
  let v := Vector.ofFn f
  fun i => v[i.val]

theorem materialize_eq {n : Nat} {α : Type} (f : Fin n → α) : materialize f = f := by
  funext i
  simp [materialize]

structure Certificate (n : Nat) where
  optimum : Vec n
  units : Fin n → Nat

def bound (units : Nat) : Rat := (units : Rat) / 1000000000000000000

/-- Absolute numerical tolerance in the original coefficient units. -/
def tolerance : Rat := 1/100000000

def enclosed {n : Nat} (candidate : Vec n) (c : Certificate n) : Prop :=
  ∀ i,
    let d := candidate i - c.optimum i
    let u := bound (c.units i)
    (-u ≤ d ∧ d ≤ u ∧ u ≤ tolerance)

instance {n : Nat} (b : Vec n) (c : Certificate n) : Decidable (enclosed b c) := by
  unfold enclosed
  infer_instance

def certify {m n : Nat} (x : Mat m n) (y : Vec m) (candidate : Vec n) :
    Option (Certificate n) := do
  guard (0 < n && n ≤ m)
  let g := materialize fun i => materialize (gram x i)
  let w ← propose g
  guard (inverse g w)
  let target := materialize (rhs x y)
  let beta := materialize fun i => dot (w i) target
  guard (normal x y beta)
  let units := materialize fun i =>
    ((candidate i - beta i).abs * 1000000000000000000).ceil.toNat
  let c : Certificate n := ⟨beta,units⟩
  guard (enclosed candidate c)
  return c

structure Problem (m n : Nat) where
  design : Mat m n
  response : Vec m
  candidate : Vec n

def entry (v : Array Float) (i : Nat) : Option Rat :=
  v[i]?.bind Sensitivity.binary64

def represents {n : Nat} (v : Array Float) (q : Vec n) : Prop :=
  v.size = n ∧ ∀ i : Fin n, entry v i.val = some (q i)

instance {n : Nat} (v : Array Float) (q : Vec n) : Decidable (represents v q) := by
  unfold represents
  infer_instance

def faithful (xs : Array (Array Float)) (y b : Array Float) (p : Problem xs.size b.size) : Prop :=
  represents y p.response ∧ represents b p.candidate ∧
  ∀ i : Fin xs.size, represents xs[i.val] (p.design i)

instance (xs : Array (Array Float)) (y b : Array Float) (p : Problem xs.size b.size) :
    Decidable (faithful xs y b p) := by unfold faithful; infer_instance

/-- Cache the decoded inputs. The subsequent entry-by-entry check rejects
    any missing or nonfinite value, even if its placeholder happened to fit. -/
def readProblem (xs : Array (Array Float)) (y b : Array Float) :
    Option (Problem xs.size b.size) := do
  let read (v : Array Float) (n : Nat) : Vec n :=
    materialize fun i => (entry v i.val).getD 0
  let p : Problem xs.size b.size :=
    ⟨materialize (fun i => read xs[i.val] b.size), read y xs.size, read b b.size⟩
  guard (faithful xs y b p)
  return p

/-- Bind the certificate to the actual observations and returned coefficients. -/
def verify (xs : Array (Array Float)) (y b : Array Float) :
    Option (Certificate b.size) := do
  let p ← readProblem xs y b
  certify p.design p.response p.candidate

/-- An opt-in verified interface to the same QR solver used for calibration. -/
def verifiedOLS (xs : Array (Array Float)) (y : Array Float) :
    Option (Array Float) := do
  let b ← NutriForm.Statistics.leastSquares xs y
  let _ ← verify xs y b
  return b

end NutriForm.Validation.Regression
