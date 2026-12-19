module
public import NutriForm.Model

@[expose] public section

namespace NutriForm

/-- Both endpoints are included. A missing interval represents an empty feasible set. -/
structure Interval where
  lower : Rat
  upper : Rat
  deriving Repr, DecidableEq

inductive Verdict where
  | inconsistent
  | entailed
  | refuted
  | undetermined
  deriving Repr, DecidableEq

/-- Decide the inclusive query "is the quantity at least t?". -/
def classify (bounds : Option Interval) (t : Rat) : Verdict :=
  match bounds with
  | none => .inconsistent
  | some i =>
    if i.upper < i.lower then .inconsistent
    else if t ≤ i.lower then .entailed
    else if i.upper < t then .refuted
    else .undetermined

def Observation.bounds (o : Observation) : Option Interval :=
  if o.valid then some ⟨o.lower, o.upper⟩ else none

def check (o : Observation) (t : Rat) : Verdict := classify o.bounds t

/-- When no separate cap is available, the dose itself bounds every unabsorbed pool. -/
def emptyingOnly (dose stomach : Rat) : Observation := ⟨dose, stomach, dose⟩

namespace Glucose

/-- Synthetic inputs for the question "must at least 50 g have been absorbed?". -/
def baseline := emptyingOnly 75 15
def measured : Observation := { baseline with cap := 10 }
def target : Rat := 50

end Glucose
end NutriForm
