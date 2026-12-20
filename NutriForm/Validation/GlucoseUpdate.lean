module
public import NutriForm.Validation.PersonalTransfer
public import NutriForm.Validation.RegressionCheck

/-! Exact replay of the recursive glucose update `PersonalGlucose.observe`. The same scalar
    Sherman–Morrison step is repeated in rational arithmetic from the decoded binary64 state.
    Every returned coefficient and covariance entry must lie within a relative 10⁻⁹ of it.
    `GlucoseUpdateProofs` shows that the exact step keeps the covariance equal to the inverse
    of the updated information matrix and the adjustment equal to the solution of the updated
    normal equations, so without decay the recursion reproduces the batch ridge fit. -/
@[expose] public section
namespace NutriForm.Validation.GlucoseUpdate
open PersonalGlucose
open Regression (Vec represents entry)

abbrev Mat (n : Nat) := Fin n → Fin n → Rat

def dot {n : Nat} (a b : Vec n) : Rat := ((List.finRange n).map fun i => a i * b i).sum

/-- One exact observation with unit noise. `residual` is the observed value minus the
    forecast, both decoded from binary64. -/
structure Step (n : Nat) where
  P : Mat n
  θ : Vec n
  x : Vec n
  residual : Rat

def Step.v {n : Nat} (s : Step n) : Vec n := fun i => dot (s.P i) s.x
def Step.den {n : Nat} (s : Step n) : Rat := 1 + dot s.x s.v

def Step.adjustmentAt {n : Nat} (s : Step n) (v : Vec n) (den : Rat) : Vec n :=
  fun i => s.θ i + v i * s.residual / den

def Step.covarianceAt {n : Nat} (s : Step n) (v : Vec n) (den : Rat) : Mat n :=
  fun i j => s.P i j - v i * v j / den

def Step.adjustment {n : Nat} (s : Step n) : Vec n := s.adjustmentAt s.v s.den
def Step.covariance {n : Nat} (s : Step n) : Mat n := s.covarianceAt s.v s.den

def tolerance : Rat := 1 / 10 ^ 9

def gap (a b : Rat) : Rat :=
  let d := if a < b then b - a else a - b
  d / (1 + if b < 0 then -b else b)

/-- Decode every entry, rejecting a missing or nonfinite value. -/
def readVec (v : Array Float) (n : Nat) : Option (Vec n) := do
  let cached := Vector.ofFn fun i : Fin n => (entry v i.val).getD 0
  let q : Vec n := fun i => cached[i]
  guard (represents v q)
  return q

theorem flat_lt {n : Nat} (i j : Fin n) : i.val * n + j.val < n * n :=
  calc i.val * n + j.val < i.val * n + n := Nat.add_lt_add_left j.isLt _
    _ = (i.val + 1) * n := (Nat.succ_mul _ _).symm
    _ ≤ n * n := Nat.mul_le_mul_right n i.isLt

/-- A row-major `n × n` matrix. -/
def readMat (v : Array Float) (n : Nat) : Option (Mat n) := do
  let q ← readVec v (n * n)
  return fun i j => q ⟨i.val * n + j.val, flat_lt i j⟩

/-- Largest relative gap between the returned state and the exact step from the state the
    update started with, if every gap is within the tolerance. -/
def check (p : Pending) (observed : Float) (updated : State) : Option Rat := do
  let n := p.effects.size
  let P ← readMat p.before.covariance n
  let θ ← readVec p.before.adjustment n
  let x ← readVec p.effects n
  let e ← Sensitivity.binary64 p.estimate
  let y ← Sensitivity.binary64 observed
  let s : Step n := ⟨P, θ, x, y - e⟩
  let cached := Vector.ofFn s.v
  let v : Vec n := fun i => cached[i]
  let den := 1 + dot s.x v
  guard (0 < den)
  let θ' ← readVec updated.adjustment n
  let P' ← readMat updated.covariance n
  let gaps := (List.finRange n).map (fun i => gap (θ' i) (s.adjustmentAt v den i)) ++
    (List.finRange n).flatMap fun i =>
      (List.finRange n).map fun j => gap (P' i j) (s.covarianceAt v den i j)
  guard (gaps.all (· ≤ tolerance))
  return gaps.foldl max 0

/-- Run the update and check it. -/
def checkedObserve (p : Pending) (observed : Float) : Option (State × Rat) := do
  let updated ← observe p observed
  return (updated, ← check p observed updated)

/-- Replay every held-out study with the selected rule, checking each update. -/
def audit (data : PersonalTransfer.Panel) : Option (List String) := do
  let mut out := ["study,target,rule_context,rule_decay,rule_slopes,updates,largest_gap_1e18"]
  for target in [PersonalTransfer.Target.average, .peak] do
    for study in MealHistory.studies do
      let f ← PersonalTransfer.fit (data.filter (·.study != study)) study target
      let test := data.filter (·.study == study)
      let (rows, worst) ← PersonalTransfer.replayWith checkedObserve target test
        f.population f.offset f.rule
      out := out ++ [s!"{study},{target.label},{f.rule.context},{f.rule.decay},{f.rule.slopes},{rows.size},{(worst * 1000000000000000000).ceil}"]
  return out

def runAudit : IO UInt32 := do
  let some data ← PersonalTransfer.loadPanel | return 2
  let some lines := audit data | do
    IO.eprintln "A recursive update was not within 1e-9 of the exact step, or a fit failed."
    return 1
  for line in lines do IO.println line
  return 0

end NutriForm.Validation.GlucoseUpdate
