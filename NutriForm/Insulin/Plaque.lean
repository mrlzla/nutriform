module
public import Std

/-! A bounded, piecewise-constant LDL-C exposure model of segment-level IVUS
percent atheroma volume (PAV). The coefficients describe PAV change in percentage
points; the exposure integral tracks mg/dL-years. -/
@[expose] public section
namespace NutriForm.Insulin.Plaque

structure Step where
  years : Rat
  ldlMgDl : Rat
  deriving Repr, DecidableEq

def Step.valid (step : Step) : Bool :=
  0 ≤ step.years && 0 ≤ step.ldlMgDl

structure Params where
  depositionPpPerMgDlYear : Rat
  backgroundLossPpPerYear : Rat
  deriving Repr, DecidableEq

def Params.valid (p : Params) : Bool :=
  0 ≤ p.depositionPpPerMgDlYear && 0 ≤ p.backgroundLossPpPerYear

structure State where
  pav : Rat
  ldlMgDlYears : Rat
  years : Rat
  deriving Repr, DecidableEq

def State.valid (state : State) : Bool :=
  0 ≤ state.pav && state.pav ≤ 100 && 0 ≤ state.ldlMgDlYears && 0 ≤ state.years

def clampPav (pav : Rat) : Rat := min 100 (max 0 pav)

def Step.exposure (step : Step) : Rat := step.years * step.ldlMgDl

def Params.change (p : Params) (step : Step) : Rat :=
  p.depositionPpPerMgDlYear * step.exposure - p.backgroundLossPpPerYear * step.years

def advance (p : Params) (state : State) (step : Step) : State :=
  ⟨clampPav (state.pav + p.change step), state.ldlMgDlYears + step.exposure,
    state.years + step.years⟩

def simulate (p : Params) (initialPav : Rat) (steps : List Step) : Option State := do
  let initial : State := ⟨initialPav, 0, 0⟩
  guard (p.valid && initial.valid && steps.all Step.valid)
  return steps.foldl (advance p) initial

/-- Unclipped difference in active versus comparator PAV change at a shared
background loss rate and follow-up. Common background loss cancels. -/
def contrast (slope years comparatorLdl activeLdl : Rat) : Rat :=
  slope * (years * (activeLdl - comparatorLdl))

end NutriForm.Insulin.Plaque
