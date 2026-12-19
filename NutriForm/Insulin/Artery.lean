module
public import Std

/-! A research model of local vessel-wall response. Scaled states and signals
    are dimensionless. They are neither concentrations nor event probabilities.
    Reference time scales are assumptions, not estimated kinetic constants. -/
@[expose] public section
namespace NutriForm.Insulin.Artery

structure State where
  retained : Float := 1
  lipid : Float := 1
  immune : Float := 1
  cap : Float := 1
  mineral : Float := 0
  breach : Float := 0
  clot : Float := 0
  deriving Repr, Inhabited

structure Drive where
  supply : Float
  inflammatory : Float := 1
  erosion : Float := 0
  coagulability : Float := 1
  deriving Repr, Inhabited

/-- Per-year rates. A reference turn of one is an index normalization. -/
structure Rates where
  entry : Float := 2
  clearance : Float := 1
  conversion : Float := 1
  lipidRemoval : Float := 1
  activation : Float := 2
  resolution : Float := 2
  formation : Float := 1
  degradation : Float := 1
  mineralization : Float := 0.1
  disruption : Float := 1
  healing : Float := 4
  coagulation : Float := 2
  lysis : Float := 4
  deriving Repr, Inhabited

def validNumbers (xs : List Float) := xs.all fun v => v.isFinite && v ≥ 0

def State.valid (s : State) := validNumbers [s.retained,s.lipid,s.immune,s.cap,
  s.mineral,s.breach,s.clot]

def Rates.valid (p : Rates) := validNumbers [p.entry,p.clearance,p.conversion,p.lipidRemoval,
  p.activation,p.resolution,p.formation,p.degradation,p.mineralization,p.disruption,
  p.healing,p.coagulation,p.lysis]

def Drive.valid (d : Drive) := validNumbers [d.supply,d.inflammatory,d.erosion,d.coagulability]

/-- Implicit removal prevents negative stocks even with rapid turnover. -/
def turnover (s source removal dt : Float) := (s + dt*source)/(1 + dt*removal)

/-- The CT experiment fits the root increment in the units of each assay.
    Mineral readouts are separate from soft plaque mass. -/
def deposit (start velocity years : Float) : Float :=
  let r := start.sqrt + years*velocity
  r*r

def advance (p : Rates) (s : State) (d : Drive) (dt : Float) : State :=
  let retained := turnover s.retained (p.entry*d.supply) (p.clearance+p.conversion) dt
  let lipid := turnover s.lipid (p.conversion*retained) p.lipidRemoval dt
  let immune := turnover s.immune (p.activation*(lipid+d.inflammatory)/2) p.resolution dt
  let cap := turnover s.cap p.formation (p.degradation*immune) dt
  let mineral := deposit s.mineral (p.mineralization*lipid*immune) dt
  let stress := lipid*immune/(0.25+cap)
  let breach := turnover s.breach (p.disruption*stress) p.healing dt
  let clot := turnover s.clot (p.coagulation*(breach+d.erosion)*d.coagulability) p.lysis dt
  ⟨retained,lipid,immune,cap,mineral,breach,clot⟩

/-- Integrate piecewise constant exposure. Reject invalid or nonfinite states.
    The final fractional year is included exactly in the requested duration. -/
def run (p : Rates) (initial : State) (periods : List (Float × Drive))
    (stepsPerYear : Nat := 24) : Option State := do
  guard (p.valid && initial.valid && stepsPerYear > 0 && stepsPerYear ≤ 1000)
  let mut s := initial
  for (years,d) in periods do
    guard (years.isFinite && years > 0 && years ≤ 120 && d.valid)
    let n := max 1 (years * Float.ofNat stepsPerYear).ceil.toUInt64.toNat
    let dt := years / Float.ofNat n
    for _ in [:n] do
      s := advance p s d dt
      guard s.valid
  return s

end NutriForm.Insulin.Artery
