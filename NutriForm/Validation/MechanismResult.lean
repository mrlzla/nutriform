module
public import Std

/-! A common contract for trial-level predictions. Zero denotes no change.
    Multiple contrasts within the same study must share a study identifier. -/
@[expose] public section
namespace NutriForm.Validation

/-- What swapping the two compared arms does to a reported effect. -/
inductive EffectScale where
  | logRatio | difference | percentChange
  deriving Repr, BEq

def EffectScale.label : EffectScale → String
  | .logRatio => "log_ratio"
  | .difference => "difference"
  | .percentChange => "percent_change"

/-- A swapped log ratio or difference changes sign. A swapped percent change
    inverts the underlying ratio, so −50% becomes +100%. -/
def EffectScale.reverse (s : EffectScale) (y : Float) : Float :=
  match s with
  | .logRatio | .difference => -y
  | .percentChange => 100 * (1 / (1 + y/100) - 1)

structure MechanismResult where
  family : String
  study : String
  training : List String
  unit : String
  scale : EffectScale
  observed : Float
  baseline : Float
  extended : Float
  deriving Repr

def MechanismResult.valid (r : MechanismResult) : Bool :=
  !r.family.isEmpty && !r.study.isEmpty && !r.unit.isEmpty &&
  !r.training.isEmpty && !r.training.contains r.study &&
  r.training.eraseDups.length == r.training.length &&
  (r.study :: r.training).all (fun s => !s.isEmpty && !s.contains "|") &&
  [r.observed,r.baseline,r.extended,r.scale.reverse r.observed].all Float.isFinite &&
  (r.scale != .percentChange || r.observed > -100)

end NutriForm.Validation
