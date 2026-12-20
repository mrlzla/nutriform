module
public import NutriForm.Validation.MealHistory

/-! A recursive, participant-specific correction to an external glucose model.
    The forecast consumes only a pre-meal record. Learning consumes a completed
    outcome afterwards. Coefficients are predictive and have no dosing semantics. -/
@[expose] public section
namespace NutriForm.Validation.PersonalGlucose
open VascularRisk (Vec)

structure Input where
  minute : Nat
  pre : Float
  trend : Float
  carbs : Float
  clock : Nat
  active : Option Float := none
  sleep : Option Float := none
  bolus : Option Float := none
  deriving Inhabited

def Input.valid (r : Input) : Bool :=
  [r.pre,r.trend,r.carbs].all Float.isFinite && r.pre > 0 && r.pre ≤ 600 &&
  r.pre-r.trend > 0 && r.pre-r.trend ≤ 600 && r.carbs > 0 && r.carbs ≤ 1300 &&
  r.clock < 1440 && r.active.all (fun a => a == 0 || a == 1) &&
  r.sleep.all (fun s => s.isFinite && s > 0 && s ≤ 16) &&
  r.bolus.all (fun x => x.isFinite && x ≥ 0 && x ≤ 40)

structure Outcome where
  meanRise : Float
  peakRise : Float
  deriving Inhabited

def Outcome.valid (y : Outcome) : Bool :=
  y.meanRise.isFinite && y.peakRise.isFinite && y.peakRise ≥ y.meanRise

/-- The measured outcomes are changes relative to the pre-meal level. -/
def Outcome.validFor (y : Outcome) (x : Input) : Bool :=
  y.valid && x.pre + y.meanRise > 0 && x.pre + y.peakRise ≤ 600

/-- Strength of shrinkage towards the population model, in units of residual
    variance. The elapsed-time option has a seven-day half-life. -/
structure Rule where
  shift : Float
  slopes : Float
  context : Bool
  decay : Bool
  deriving Inhabited, BEq

def Rule.size (r : Rule) := if r.context then 9 else 4

def Input.base (r : Input) : Vec :=
  #[1,(r.pre-120)/40,r.trend/25,Float.log (1+r.carbs/30)]

def Input.effects (r : Input) (context : Bool) : Vec := Id.run do
  let core := r.base.modify 3 (· - Float.log (1+50/30))
  if !context then return core
  let phase := Float.ofNat r.clock * (2*3.141592653589793/1440)
  -- A missing measurement contributes no correction along that coordinate.
  return core ++ #[phase.sin,phase.cos,r.active.getD 0,
    ((r.sleep.getD 7)-7)/2,(r.bolus.getD 0)/5]

structure State where
  count : Nat
  available : Nat
  adjustment : Vec
  covariance : Vec
  deriving Inhabited

def initial (r : Rule) : Option State := do
  guard (r.shift > 0 && r.slopes > 0 && r.shift.isFinite && r.slopes.isFinite)
  let n := r.size
  let mut prior := Array.replicate (n*n) 0.0
  for i in [:n] do
    prior := prior.set! (i*n+i) (1/(if i == 0 then r.shift else r.slopes))
  guard (prior.all Float.isFinite)
  return ⟨0,0,Array.replicate n 0.0,prior⟩

structure Pending where
  input : Input
  estimate : Float
  population : Float
  before : State
  effects : Vec
  deriving Inhabited

/-- Decay to a population-centred prior between meal start times. -/
def project (rule : Rule) (state : State) (t : Nat) : Option State := do
  guard (t ≥ state.available && state.adjustment.size == rule.size &&
    state.covariance.size == rule.size^2)
  if !rule.decay || state.count == 0 then return state
  let base ← initial rule
  let retention := Float.exp (-0.6931471805599453 * Float.ofNat (t+120-state.available) / 10080)
  let q := retention*retention
  return {state with adjustment := state.adjustment.map (· * retention)
                     covariance := state.covariance.zipWith (fun a b => q*a+(1-q)*b) base.covariance}

def forecast (beta : Vec) (rule : Rule) (s : State) (r : Input) : Option Pending := do
  guard (r.valid && beta.size == 4)
  let before ← project rule s r.minute
  let x := r.effects rule.context
  let y := (r.base.zipWith (· * ·) beta).sum
  let estimate := y + (x.zipWith (· * ·) before.adjustment).sum
  guard (estimate.isFinite && y.isFinite)
  return ⟨r,estimate,y,before,x⟩

def covarianceProduct (s : State) (x : Vec) : Vec := Id.run do
  let n := x.size
  let mut v := #[]
  for i in [:n] do
    let mut z := 0.0
    for j in [:n] do z := z + s.covariance[i*n+j]! * x[j]!
    v := v.push z
  return v

def updateCovariance (s : State) (v : Vec) (denom : Float) : Vec := Id.run do
  let n := v.size
  let mut matrix := Array.mkEmpty (n*n)
  for i in [:n] do
    for j in [:n] do
      matrix := matrix.push (s.covariance[i*n+j]! - v[i]!*v[j]!/denom)
  return matrix

/-- Scalar observation update with unit noise variance. P is expressed in
    units of that variance. No posterior interval is inferred from P. -/
def observe (p : Pending) (observed : Float) : Option State := do
  let s := p.before
  let x := p.effects
  let n := x.size
  guard (observed.isFinite && n > 0 && s.adjustment.size == n && s.covariance.size == n*n)
  let v := covarianceProduct s x
  let denom := 1 + (x.zipWith (· * ·) v).sum
  guard (denom ≥ 1 && denom.isFinite)
  let step := (observed-p.estimate)/denom
  let b := s.adjustment.zipWith (fun a t => a+t*step) v
  let matrix := updateCovariance s v denom
  guard (b.all Float.isFinite && matrix.all Float.isFinite)
  return ⟨s.count+1,p.input.minute+120,b,matrix⟩

structure Profile where
  coefficients : Vec
  rule : Rule
  state : State
  deriving Inhabited

def Profile.start (b : Vec) (r : Rule) : Option Profile := do
  guard (b.size == 4 && b.all Float.isFinite)
  return ⟨b,r,← initial r⟩

def Profile.next (p : Profile) (x : Input) : Option Pending :=
  forecast p.coefficients p.rule p.state x

def Profile.learn (p : Profile) (x : Input) (y : Float) : Option Profile := do
  let f ← p.next x
  return {p with state := ← observe f y}

#guard (initial ⟨1,0,false,false⟩).isNone
#guard (do
  let model ← Profile.start #[10,0,0,0] ⟨1,10,false,false⟩
  let x : Input := ⟨0,120,0,50,720,none,none,none⟩
  let updated ← model.learn x 20
  let prediction ← updated.next {x with minute := 120}
  return (updated.next {x with minute := 119}).isNone && prediction.estimate == 15) == some true

end NutriForm.Validation.PersonalGlucose
