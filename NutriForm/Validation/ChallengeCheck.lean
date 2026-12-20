module
public import NutriForm.Validation.RegressionCheck

/-! Exact two-variable nonnegative least-squares certificates. -/
@[expose] public section
namespace NutriForm.Validation.ChallengeNNLS

structure Gains (α : Type) where
  level : α
  rate : α

structure Row (α : Type) where
  level : α
  rate : α
  observed : α

structure Moments (α : Type) where
  ll : α
  lr : α
  rr : α
  ly : α
  ry : α

def moments {α : Type} [Add α] [Mul α] [OfNat α 0] : List (Row α) → Moments α
  | [] => ⟨0, 0, 0, 0, 0⟩
  | r :: rs =>
    let s := moments rs
    ⟨r.level * r.level + s.ll, r.level * r.rate + s.lr, r.rate * r.rate + s.rr,
      r.level * r.observed + s.ly, r.rate * r.observed + s.ry⟩

def levelGradient {α : Type} [Add α] [Sub α] [Mul α] (s : Moments α) (c : Gains α) : α :=
  s.ll * c.level + s.lr * c.rate - s.ly

def rateGradient {α : Type} [Add α] [Sub α] [Mul α] (s : Moments α) (c : Gains α) : α :=
  s.lr * c.level + s.rr * c.rate - s.ry

/-- Feasibility, nonnegative half-gradients and complementary slackness. -/
def kkt (s : Moments Rat) (c : Gains Rat) : Prop :=
  0 ≤ c.level ∧ 0 ≤ c.rate ∧ 0 ≤ levelGradient s c ∧ 0 ≤ rateGradient s c ∧
  c.level * levelGradient s c = 0 ∧ c.rate * rateGradient s c = 0

instance (s : Moments Rat) (c : Gains Rat) : Decidable (kkt s c) := by
  unfold kkt
  infer_instance

def within (candidate optimum : Rat) : Prop :=
  -Regression.tolerance ≤ candidate - optimum ∧ candidate - optimum ≤ Regression.tolerance

def close (candidate optimum : Gains Rat) : Prop :=
  within candidate.level optimum.level ∧ within candidate.rate optimum.rate

instance (candidate optimum : Gains Rat) : Decidable (close candidate optimum) := by
  unfold close within
  infer_instance

/-- Enumerate exact stationary witnesses on the interior and all faces. -/
def propose (s : Moments Rat) : List (Gains Rat) :=
  let det := s.ll * s.rr - s.lr * s.lr
  let interior := if det = 0 then [] else
    [⟨(s.ly * s.rr - s.ry * s.lr) / det, (s.ry * s.ll - s.ly * s.lr) / det⟩]
  interior ++ [⟨s.ly / s.ll, 0⟩, ⟨0, s.ry / s.rr⟩, ⟨0, 0⟩]

def certify (rows : List (Row Rat)) (candidate : Gains Rat) : Option (Gains Rat) := do
  let s := moments rows
  let witness ← (propose s).find? fun c => kkt s c && close candidate c
  guard (kkt s witness ∧ close candidate witness)
  return witness

def decodeRow (row : Row Float) : Option (Row Rat) := do
  return ⟨← Sensitivity.binary64 row.level, ← Sensitivity.binary64 row.rate,
    ← Sensitivity.binary64 row.observed⟩

def decodeGains (candidate : Gains Float) : Option (Gains Rat) := do
  return ⟨← Sensitivity.binary64 candidate.level, ← Sensitivity.binary64 candidate.rate⟩

def verify (rows : List (Row Float)) (candidate : Gains Float) : Option (Gains Rat) := do
  certify (← rows.mapM decodeRow) (← decodeGains candidate)

end NutriForm.Validation.ChallengeNNLS
