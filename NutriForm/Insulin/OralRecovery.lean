module

/-! Apparent recovery after an oral challenge. The two rates enter the
    impulse response symmetrically. Fixing one is an identifying assumption. -/
@[expose] public section
namespace NutriForm.Insulin.OralRecovery

structure Curve where
  fasting : Float
  halfHour : Float
  twoHours : Float
  deriving Inhabited

def Curve.valid (g : Curve) :=
  [g.fasting,g.halfHour,g.twoHours].all fun x => x.isFinite && x > 0 && x ≤ 600

def Curve.mean (g : Curve) := (g.fasting + 4*g.halfHour + 3*g.twoHours) / 8

def kernel (q k t : Float) : Float :=
  if q == k then t * Float.exp (-k*t)
  else (Float.exp (-k*t) - Float.exp (-q*t))/(q-k)

structure Fit where
  appearance : Float
  recovery : Float
  amplitude : Float
  sse : Float
  deriving Inhabited

def Fit.expected (r : Fit) (g : Curve) (t : Float) :=
  g.fasting + r.amplitude * kernel r.appearance r.recovery t

def Fit.boundary (r : Fit) :=
  r.recovery == 0 || r.recovery == 0.1 || r.amplitude == 0

/-- Least squares amplitude conditional on the rate pair. An excursion below
    the fasting level cannot be explained by this nonnegative pulse. -/
def project (g : Curve) (q k : Float) : Fit :=
  let u := kernel q k 30
  let v := kernel q k 120
  let a := g.halfHour - g.fasting
  let b := g.twoHours - g.fasting
  let scale := max 0.0 ((u*a+v*b)/(u*u+v*v))
  let x := a - scale*u
  let y := b - scale*v
  ⟨q,k,scale,x*x+y*y⟩

def identify (g : Curve) (q := 0.025) : Option Fit := do
  guard (g.valid && q.isFinite && q ≥ 0.001 && q ≤ 0.1)
  let mut best := project g q 0
  for i in [1:201] do
    let fit := project g q (Float.ofNat i / 2000)
    if fit.sse < best.sse then best := fit
  guard (best.amplitude.isFinite && best.sse.isFinite)
  return best

#guard kernel 0.025 0.01 60 == kernel 0.01 0.025 60
#guard (identify ⟨90,80,70⟩).any (·.amplitude == 0)
#guard (identify ⟨90,140,110⟩ 0).isNone

end NutriForm.Insulin.OralRecovery
