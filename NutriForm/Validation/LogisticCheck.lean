module
public import NutriForm.Validation.Sigmoid
public import NutriForm.Validation.RidgeCheck

/-! A posteriori certificate for weighted binary logistic regression.
    All interval calculations use rational arithmetic on the supplied bits. -/
@[expose] public section
namespace NutriForm.Validation.Logistic
open Regression (Vec Mat Problem view)

structure Probe where
  low : Rat
  high : Rat
  leftUpper : Rat
  rightLower : Rat
  deriving Inhabited

def probe (z delta : Rat) : Option Probe := do
  let (lo,hi) ← bracket z
  let (_,left) ← bracket (z-delta)
  let (right,_) ← bracket (z+delta)
  return ⟨lo,hi,left,right⟩

def sum {n : Nat} (f : Vec n) : Rat := ((List.finRange n).map f).sum

def term (a y : Rat) (s : Probe) (upper : Bool) : Rat :=
  if 0 ≤ a then a * ((if upper then s.high else s.low) - y)
  else a * ((if upper then s.low else s.high) - y)

def endpoint {m n : Nat} (p : Problem m n) (w : Vec m) (q : Rat)
    (s : Fin m → Probe) (j : Fin n) (upper : Bool) : Rat :=
  sum (fun i => term (w i * p.design i j) (p.response i) (s i) upper) +
    if j.val = 0 then 0 else q * p.candidate j

structure Limits where
  maxRow : Rat
  eps : Rat
  delta : Rat
  slope : Rat

def Limits.interceptBound (c : Limits) := c.delta + c.maxRow * c.slope

def magnitude (x : Rat) : Rat := if x < 0 then -x else x

def error (c : Limits) {n : Nat} (j : Fin n) : Rat :=
  if j.val = 0 then c.interceptBound else c.slope

def permissible {m n : Nat} (p : Problem m n) (q : Rat) (c : Limits) : Prop :=
  0 < c.maxRow ∧ 0 < c.eps ∧ 0 < c.delta ∧ 0 < c.slope ∧
  (∀ i, sum (fun j => magnitude (p.design i j)) ≤ c.maxRow) ∧
  c.eps * (c.delta + (c.maxRow + n) * c.slope) < q * c.slope^2 ∧
  c.slope ≤ Regression.tolerance ∧ c.interceptBound ≤ Regression.tolerance

instance {m n : Nat} (p : Problem m n) (q : Rat) (c : Limits) :
    Decidable (permissible p q c) := by unfold permissible; infer_instance

def residuals {m n : Nat} (p : Problem m n) (w : Vec m) (q : Rat)
    (s : Fin m → Probe) (c : Limits) : Prop :=
  (∀ j, -c.eps ≤ endpoint p w q s j false ∧ endpoint p w q s j true ≤ c.eps) ∧
  sum (fun i => w i * ((s i).leftUpper - p.response i)) < 0 ∧
  0 < sum (fun i => w i * ((s i).rightLower - p.response i))

instance {m n : Nat} (p : Problem m n) (w : Vec m) (q : Rat)
    (s : Fin m → Probe) (c : Limits) : Decidable (residuals p w q s c) := by
  unfold residuals
  infer_instance

def binary {m : Nat} (y : Vec m) : Prop :=
  (∀ i, y i = 0 ∨ y i = 1) ∧ (∃ i, y i = 0) ∧ (∃ i, y i = 1)

instance {m : Nat} (y : Vec m) : Decidable (binary y) := by unfold binary; infer_instance

/-- Keep the per-row validity pass independent from the whole-panel guard.
    Otherwise compiler specialization can re-evaluate permissible per row. -/
@[noinline] def complete {m : Nat} (cache : Vector (Option Probe) m) : Bool :=
  decide (∀ i, (view cache i).isSome = true)

def check {m n : Nat} (p : Problem m n) (w : Vec m) (q : Rat) (c : Limits) : Option Unit := do
  guard (Regression.ridgeInputs p.design w q)
  guard (binary p.response)
  guard (permissible p q c)
  let cached := Vector.ofFn fun i => probe (Regression.dot (p.design i) p.candidate) c.delta
  guard (complete cached)
  guard (residuals p w q (fun i => (view cached i).getD default) c)

def limits {m n : Nat} (p : Problem m n) (q : Rat) : Limits :=
  let b := (List.finRange m).foldl (fun b i =>
    max b ((sum (fun j => magnitude (p.design i j))).ceil : Rat)) 1
  let r := Regression.tolerance / (b+1)
  ⟨b, q*r / (2*(1+b+n)), r, r⟩

def verify (xs : Array (Array Float)) (y weights : Array Float)
    (ridge : Float) (b : Array Float) : Option Limits := do
  let p ← Regression.readProblem xs y b
  let q ← Sensitivity.binary64 ridge
  let ws := Vector.ofFn fun i : Fin xs.size => (Regression.entry weights i.val).getD 0
  let w := view ws
  guard (Regression.represents weights w)
  let c := limits p q
  let _ ← check p w q c
  return c

end NutriForm.Validation.Logistic
