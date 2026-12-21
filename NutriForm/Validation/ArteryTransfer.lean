module
public import NutriForm.Validation.RidgeCheck
public import NutriForm.Validation.Artery
public import NutriForm.Numbers

@[expose] public section
namespace NutriForm.Validation.Artery
open NutriForm.Insulin.Artery
open SerialPlaque (Arm Endpoint)

/-- Only use the scan for the endpoint being tested. The last scan is absent
    from Inputs. Treatment-period ApoB is a conditional exposure. -/
def response (e : Endpoint) (x : SerialPlaque.Inputs) (p : Rates) : Option Float := do
  let a := CLI.ratToFloat x.initial
  let start : State := {
    retained := CLI.ratToFloat x.lab.apo0/100
    lipid := if e == .arc then a/180 else 1
    cap := if e == .cap then a/100 else 1 }
  let d : Drive := {supply := CLI.ratToFloat x.lab.apo1/100}
  let s ← run p start [(CLI.ratToFloat x.years,d)]
  match e with
  | .pav => return (s.retained-start.retained)+(s.lipid-start.lipid)+s.mineral
  | .cap => return s.cap-start.cap
  | .arc => return s.lipid-start.lipid
  | .nirs => none

def armX (e : Endpoint) (a : Arm) (p : Option Rates) : Option (Array Float) := do
  let z ← SerialPlaque.inputs e a
  let v := (← SerialPlaque.features e .serial z).map CLI.ratToFloat
  let some par := p | return v
  return v.push (← response e z par)

/-- Refit the earlier study-weighted serial-lipid ridge, adding one simulated
    signal. Penalty and all input scales are shared across folds. -/
def armFit (e : Endpoint) (train : List Arm) (p : Option Rates) : Option (Array Float) := do
  let n := (← armX e (← train.head?) p).size
  let mut design := #[]
  let mut weights := #[]
  let mut responses := #[]
  let mut gram := Array.replicate (n*n) 0.0
  let mut rhs := Array.replicate n 0.0
  for i in [1:n] do gram := gram.set! (i*n+i) 1
  for a in train do
    let x ← armX e a p
    let w := 1 / Float.ofNat (train.filter (·.study == a.study)).length
    let y := CLI.ratToFloat (← a.scan e).change
    design := design.push x
    weights := weights.push w
    responses := responses.push y
    for i in [:n] do
      rhs := rhs.modify i (· + w*x[i]!*y)
      for j in [:n] do
        gram := gram.modify (i*n+j) (· + w*x[i]!*x[j]!)
  let beta ← VascularRisk.solve gram rhs
  -- These weights sum to one per study. Do not rescale to unit mean.
  let _ ← Regression.verifyRidge design responses weights 1 beta
  return beta

def armError (e : Endpoint) (train test : List Arm) (p : Option Rates) : Option Float := do
  guard (!test.isEmpty && test.all fun a => !(SerialPlaque.studies train).contains a.study)
  let b ← armFit e train p
  let errors ← test.mapM fun a => do
    let x ← armX e a p
    let y := CLI.ratToFloat (← a.scan e).change
    return ((x.zipWith (· * ·) b).sum - y).abs
  return mean errors.toArray

def armMAE (e : Endpoint) (rotate : Bool) (p : Option Rates) : Option Float := do
  let all := SerialPlaque.eligible SerialPlaque.allArms e
  let pool := if rotate then all else SerialPlaque.eligible SerialPlaque.earlier e
  let test := if rotate then all else SerialPlaque.eligible SerialPlaque.excluded e
  let errors ← (SerialPlaque.studies test).mapM fun id =>
    armError e (pool.filter (·.study != id)) (test.filter (·.study == id)) p
  guard (!errors.isEmpty)
  return mean errors.toArray

/-- Fit disappearance of a pre-existing, tracked rupture site, with no new
    source term. The effective constant uses 24 implicit steps per year. -/
def removalRate (remaining years : Float) : Float :=
  24 * (Float.exp (-remaining.log/(years*24)) - 1)

def healingReport : Option String := do
  -- Rioufol IVUS 14/28 healed at 22 months. Hong IVUS 4/14 statin-treated at 12.
  let k := removalRate (14/28) (22/12)
  let p : Rates := {healing := k, disruption := 0}
  let s ← run p {breach := 1} [(1,{supply := 1})]
  let pred := 1-s.breach
  let observed := 4/14.0
  return s!"IVUS healing, Rioufol -> Hong statin arm, observed {observed}, constant 0.5, time-adjusted {pred}, rate {k}/year. Treated EROSION median-volume loss rate {removalRate (0.2/3.7) (1/12)}/year is descriptive only."

/-- Separate OCT macrophage-signal transfer. The two trials use different
    systemic CRP summaries, so the CRP ratio is a sensitivity assumption. -/
structure InflammationArm where
  apo0 : Float
  apo1 : Float
  ratio : Float
  initial : Float
  change : Float

def pacman : List InflammationArm :=
  [⟨113.6,72.6,2.4/5.7,57.57,-15.95⟩,⟨115.4,32.3,1.9/6.4,58.54,-25.98⟩]

def coloct : List InflammationArm :=
  [⟨69.5,66.5,0.6/1.1,38.9,-8.9⟩,⟨70.7,65.3,0.5/1.2,43.2,-14⟩]

def localChange (a : InflammationArm) : Option Float := do
  let s ← run {} {retained := a.apo0/100} [(1,{supply := a.apo1/100, inflammatory := a.ratio})]
  return a.initial * (s.immune - 1)

def localTransfer (train test : List InflammationArm) : Option String := do
  let xs ← train.mapM localChange
  let k := (List.zipWith (fun x a => x*a.change) xs train).sum / (xs.map sq).sum
  guard (k.isFinite && k ≥ 0)
  let a := mean (train.map (·.change)).toArray
  let base := mean (test.map fun t => (t.change-a).abs).toArray
  let errors ← test.mapM fun t => do
    return (t.change-k*(← localChange t)).abs
  let shared := (train.map (·.change)).sum / (train.map (·.initial)).sum
  let fraction := mean (test.map fun t => (t.change-t.initial*shared).abs).toArray
  return s!"mean MAE {base}, proportional {fraction}, immune MAE {mean errors.toArray}, scale {k}"

/-- The serial-lipid fits include exact coefficient checks. Only the
    aggregate artery report should incur that cost. -/
def summary : Thunk (Option (List String)) := Thunk.mk fun _ => do
  let mut out := ["Study-weighted MAE. Serial lipids and baseline scan vs same inputs plus a simulated feature."]
  for e in [Endpoint.pav,.cap,.arc] do
    for rotate in [false,true] do
      let base ← armMAE e rotate none
      let dynamic ← armMAE e rotate (some {})
      let slow ← armMAE e rotate (some {entry := 1.5, clearance := 0.5})
      let fast ← armMAE e rotate (some {entry := 3, clearance := 2})
      let name := if rotate then "rotation" else "excluded"
      out := out ++ [s!"{e.label} {name} base {base}, dynamic {dynamic}, retention sensitivity {slow} / {fast}"]
  return out ++ [s!"OCT macrophage degrees, PACMAN -> COLOCT, {← localTransfer pacman coloct}",
    s!"OCT macrophage degrees, COLOCT -> PACMAN, {← localTransfer coloct pacman}",
    ← healingReport]

end NutriForm.Validation.Artery
