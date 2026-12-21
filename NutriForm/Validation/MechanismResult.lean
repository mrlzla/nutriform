module
public import Std

/-! A common contract for trial-level predictions. Zero denotes no change.
    Multiple contrasts within the same study must share a study identifier. -/
@[expose] public section
namespace NutriForm.Validation

structure MechanismResult where
  family : String
  study : String
  training : List String
  unit : String
  observed : Float
  baseline : Float
  extended : Float
  deriving Repr

def MechanismResult.valid (r : MechanismResult) : Bool :=
  !r.family.isEmpty && !r.study.isEmpty && !r.unit.isEmpty &&
  !r.training.isEmpty && !r.training.contains r.study &&
  r.training.eraseDups.length == r.training.length &&
  (r.study :: r.training).all (fun s => !s.isEmpty && !s.contains "|") &&
  [r.observed,r.baseline,r.extended].all Float.isFinite

end NutriForm.Validation
