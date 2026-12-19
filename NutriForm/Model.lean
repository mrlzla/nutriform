module
public import Std

/-!
Single-dose accounting at one instant. All quantities are exact rational grams
of the original dose, counted once. No endogenous input or return from absorption.
Other unabsorbed material includes any unabsorbed losses outside the stomach.
-/
@[expose] public section

namespace NutriForm

/-- Inputs may be inconsistent. The checker must distinguish that from entailment. -/
structure Observation where
  dose : Rat
  stomach : Rat
  /-- Inclusive upper bound on all unabsorbed material outside the stomach. -/
  cap : Rat
  deriving Repr, DecidableEq

def Observation.valid (o : Observation) : Prop :=
  0 ≤ o.dose ∧ 0 ≤ o.stomach ∧ o.stomach ≤ o.dose ∧ 0 ≤ o.cap

instance (o : Observation) : Decidable o.valid := by
  unfold Observation.valid
  infer_instance

/-- The accounting assumptions, independent of the algorithm for computing bounds. -/
def Feasible (o : Observation) (a : Rat) : Prop :=
  ∃ u : Rat, 0 ≤ o.stomach ∧ 0 ≤ a ∧ 0 ≤ u ∧ u ≤ o.cap ∧ o.dose = o.stomach + a + u

def Observation.lower (o : Observation) : Rat := max 0 (o.dose - o.stomach - o.cap)
def Observation.upper (o : Observation) : Rat := o.dose - o.stomach

end NutriForm
