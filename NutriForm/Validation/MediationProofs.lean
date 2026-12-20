module
public import NutriForm.Validation.TrialEffectProofs
import Mathlib.Tactic.Ring

public section
namespace NutriForm.Causality.Mediation

/-- Two decompositions of the same shift of treatment and mediator.
    Nothing here asserts that the four potential means are observed. -/
theorem two_orders (y00 y10 y01 y11 : Rat) :
    (y11-y00 = (y10-y00) + (y11-y10)) ∧
    (y11-y00 = (y01-y00) + (y11-y01)) := by
  constructor <;> ring

def outcome (baseline direct slope interaction t m : Rat) :=
  baseline + direct*t + slope*m + interaction*t*m

/-- In a linear response an assignment-by-mediator term changes the
    indirect component depending on which treatment is held fixed. -/
theorem indirect_at_assignment (baseline direct b interaction t m0 a : Rat) :
    outcome baseline direct b interaction t (m0+a) -
      outcome baseline direct b interaction t m0 = a*(b+t*interaction) := by
  unfold outcome
  ring

/-- With no interaction, replacing the intermediate by its own prediction
    gives exactly the original assignment-and-baseline prediction. -/
theorem baseline_equivalence (baseline direct b t m0 a : Rat) :
    outcome baseline direct b 0 t (m0+a*t) =
      baseline + b*m0 + (direct + a*b)*t := by
  unfold outcome
  ring

/-- Any reassignment of the mediator slope can preserve the total effect
    if the direct coefficient changes accordingly. -/
theorem same_total (direct a b delta : Rat) :
    direct - a*delta + a*(b+delta) = direct + a*b := by ring

end NutriForm.Causality.Mediation
