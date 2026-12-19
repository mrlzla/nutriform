module
public import NutriForm.Insulin.Dynamics

/-! Movement and sleep scenarios. A session replaces quiet sitting. Sleep
opportunity is a scenario modifier, not a prescription or a clinical estimate. -/
@[expose] public section
namespace NutriForm.Insulin.Context
open Dynamics

inductive Activity where
  | sitting | walk | brisk | resistance | cycle
  deriving Repr, DecidableEq

/-- 2024 Adult Compendium codes 07021, 17152, 17190, 02054 and 01220. -/
def Activity.met : Activity → Rat
  | .sitting => 1
  | .walk => 28/10
  | .brisk => 38/10
  | .resistance => 35/10
  | .cycle => 6

structure Session where
  activity : Activity
  minutes : Rat
  kg : Rat
  sleepHours : Rat
  fuelShare : Rat := 1/2
  deriving Repr, DecidableEq

def Session.valid (x : Session) : Prop :=
  0 ≤ x.minutes ∧ x.minutes ≤ 360 ∧ 0 < x.kg ∧
  4 ≤ x.sleepHours ∧ x.sleepHours ≤ 17/2 ∧ 0 ≤ x.fuelShare ∧ x.fuelShare ≤ 1
instance (x : Session) : Decidable x.valid := by unfold Session.valid; infer_instance

def Session.cost (x : Session) := (x.activity.met - 1) * x.kg * x.minutes / 60

/-- Donga et al., PMID 20371664. Relative clamp responses after one night
with four vs 8.5 hours in bed. Interpolation and repetition are assumptions. -/
def sleepSettings (p : Settings) (hours : Rat) : Settings :=
  let dose := (17/2 - hours) / (9/2)
  { p with
    hepaticResponse := p.hepaticResponse * (1 - dose * (1 - 36/44))
    peripheralResponse := p.peripheralResponse * (1 - dose * (1 - 325/407)) }

/-- A single intervention block. A chosen fraction of incremental demand is
targeted for carbohydrate uptake and oxidation. It is not extra intake. -/
def activeSettings (p : Settings) (x : Session) : Settings :=
  {sleepSettings p x.sleepHours with contraction := x.fuelShare * x.cost}

def activeInput (u : Input) (x : Session) : Input :=
  {u with demand := u.demand + x.cost}

def day (p : Settings) (s : State) (u : Input) (x : Session) : Option State := do
  guard x.valid
  let base := sleepSettings p x.sleepHours
  let a ← Dynamics.run base s [u,u]
  let b ← Dynamics.run (activeSettings p x) a.state [activeInput u x]
  let c ← Dynamics.run base b.state [u]
  return c.state

def simulate (p : Settings) (s : State) (u : Input) (x : Session) (n : Nat) : Option State := do
  guard (x.valid ∧ 0 < n)
  (List.range n).foldlM (fun t _ => day p t u x) s

/- Separate short-term experiment, independent of the tissue model.
Dunstan 2012 (training) and Dempsey 2016 (test). Both intervention protocols
allocate 10% of each break interval to movement. -/
namespace Breaks
structure AUC where
  glucose : Rat
  insulin : Rat
  deriving Repr, DecidableEq

def trainingSit : AUC := ⟨69/10,8286/10⟩
def trainingLight : AUC := ⟨52/10,6336/10⟩
def trainingModerate : AUC := ⟨49/10,6376/10⟩

def ratio (active sit : AUC) : AUC :=
  ⟨active.glucose / sit.glucose, active.insulin / sit.insulin⟩

def fit : AUC := ratio trainingLight trainingSit
def predict (sit : AUC) : AUC := ⟨sit.glucose * fit.glucose, sit.insulin * fit.insulin⟩

def testSit : AUC := ⟨242/10,3293⟩
def testLight : AUC := ⟨148/10,2104⟩
def testResistance : AUC := ⟨147/10,2066⟩

end Breaks
end NutriForm.Insulin.Context

namespace NutriForm.Insulin.Context.Sleep
open Dynamics

/-- External sign check on the assumption that relative liver response
transfers directly to inverse relative clamp EGP. Hold out Rao et al.
(PMID 25658017, Table 2). The native concentrations have different units,
so compare within-study ratios, not the levels across studies. -/
def ratio (normal restricted : Rat) : Rat :=
  (sleepSettings standard normal).hepaticResponse /
    (sleepSettings standard restricted).hepaticResponse

def predicted : Rat := ratio 8 4
def observed : Rat := (19/100) / (30/100)
def observedPeripheralChange : Rat := -29
end NutriForm.Insulin.Context.Sleep
