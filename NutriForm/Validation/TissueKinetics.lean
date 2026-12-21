module
public import NutriForm.Validation.Sensitivity
public import NutriForm.Validation.ArteryTransfer

/-! Bounded profile search for effective clocks, with a separate observation
    scale fitted at each rate. The studies are the unit of weighting and exclusion. -/
@[expose] public section
namespace NutriForm.Validation.TissueKinetics

open NutriForm.Insulin.Artery
open Artery (mean sq)

inductive Target where
  | lipid | immune | cap
  deriving BEq, Repr

def Target.label : Target → String
  | .lipid => "maxArc"
  | .immune => "macrophageArc"
  | .cap => "minCap"

/-- Supply ratios and durations from earlier to later. Never pass a future
    period when evaluating an intermediate scan. -/
structure Input where
  baseline : Float
  retained : Float
  periods : List (Float × Drive)
  deriving Repr

structure Obs where
  study : String
  arm : String
  x : Input
  change : Float

def Obs.valid (r : Obs) : Bool :=
  !r.study.isEmpty && !r.x.periods.isEmpty && r.x.baseline > 0 &&
    r.x.baseline.isFinite && r.change.isFinite && r.x.baseline+r.change ≥ 0

def atVisits (study arm : String) (start ldl0 : Float)
    (visits : List (Float × Float × Float)) : List Obs := Id.run do
  let mut periods := []
  let mut rows := []
  for (duration,ldl,scan) in visits do
    periods := periods ++ [(duration,Drive.mk (ldl/ldl0) 1 0 1)]
    rows := rows ++ [Obs.mk study arm ⟨start,1,periods⟩ (scan-start)]
  return rows

/-- NCT01023607 is represented by Thondapu only. Do not duplicate Dong/Hou. -/
def development (t : Target) : List Obs := Id.run do
  let cap := t == .cap
  let mut rows := if cap then
    atVisits "Harbin" "rosuva" 61.4 100 [(0.5,72,120.9),(0.5,76,171.5)] ++
    atVisits "Harbin" "atorva" 60.8 115 [(0.5,76,99.2),(0.5,80,127)] ++
    [Obs.mk "EASY-FIT" "high" ⟨105,1,[(1,⟨69/127,1,0,1⟩)]⟩ 73,
     Obs.mk "EASY-FIT" "low" ⟨117,1,[(1,⟨78/117,1,0,1⟩)]⟩ 19]
  else
    atVisits "Harbin" "rosuva" 235.3 100 [(0.5,72,220.9),(0.5,76,191.6)] ++
    atVisits "Harbin" "atorva" 230.8 115 [(0.5,76,229.7),(0.5,80,196.2)] ++
    [Obs.mk "EASY-FIT" "high" ⟨145,1,[(1,⟨69/127,1,0,1⟩)]⟩ (-50),
     Obs.mk "EASY-FIT" "low" ⟨140,1,[(1,⟨78/117,1,0,1⟩)]⟩ (-10)]
  for a in SerialPlaque.earlier do
    if a.study != "YELLOW-II" then continue
    let some s := a.scan (if cap then .cap else .arc) | continue
    let d : Drive := {supply := CLI.ratToFloat (a.lipids.ldl1/a.lipids.ldl0)}
    rows := rows ++ [⟨a.study,a.group,⟨CLI.ratToFloat s.initial,1,[(CLI.ratToFloat a.years,d)]⟩,CLI.ratToFloat s.change⟩]
  return if t == .immune then [] else rows

def excluded (t : Target) : List Obs := Id.run do
  if t == .immune then return []
  let cap := t == .cap
  let mut rows := if cap then
    atVisits "ESCORT" "early" 140 117 [(3/52,63,160),(33/52,67,230)] ++
    atVisits "ESCORT" "late" 135 118 [(3/52,119,130),(33/52,76,200)] ++
    atVisits "Adage-Joto" "evo" 110 102 [(0.25,25,220),(0.5,70,240)] ++
    atVisits "Adage-Joto" "standard" 130 92 [(0.25,79,180),(0.5,80,200)]
  else
    atVisits "ESCORT" "early" 175 117 [(3/52,63,180),(33/52,67,153)] ++
    atVisits "ESCORT" "late" 186 118 [(3/52,119,181),(33/52,76,164)]
  for a in SerialPlaque.excluded do
    let some s := a.scan (if cap then .cap else .arc) | continue
    let d : Drive := {supply := CLI.ratToFloat (a.lipids.ldl1/a.lipids.ldl0)}
    rows := rows ++ [⟨a.study,a.group,⟨CLI.ratToFloat s.initial,1,[(CLI.ratToFloat a.years,d)]⟩,CLI.ratToFloat s.change⟩]
  return rows

def inflammation (name : String) (arms : List Artery.InflammationArm) : List Obs :=
  arms.zipIdx.map fun (a,i) =>
    let d : Drive := {supply := a.apo1/100, inflammatory := a.ratio}
    ⟨name,if i == 0 then "control" else "active",⟨a.initial,a.apo0/100,[(1,d)]⟩,a.change⟩

def ids (a : List Obs) := (a.map (·.study)).eraseDups

def weights (a : List Obs) : List Float :=
  a.map fun r => 1 / Float.ofNat ((a.filter (·.study == r.study)).length * (ids a).length)

/-- Co-vary matched production and removal to keep the unit equilibrium.
    Speed one always recovers the original scenario rates. -/
def rates (t : Target) (speed : Float) : Rates :=
  match t with
  | .lipid => {entry := 2*speed, clearance := speed, conversion := speed, lipidRemoval := speed}
  | .immune => {activation := 2*speed, resolution := 2*speed}
  | .cap => {formation := speed, degradation := speed}

def signal (t : Target) (speed : Float) (x : Input) (steps := 24) : Option Float := do
  guard (!x.periods.isEmpty && speed.isFinite && speed > 0)
  let s ← run (rates t speed) {retained := x.retained} x.periods steps
  let value := match t with
    | .lipid => s.lipid
    | .immune => s.immune
    | .cap => s.cap
  return x.baseline*(value-1)

structure Fit where
  speed : Float
  scale : Float
  mse : Float
  minimum : Rat
  deriving Repr, Inhabited

/-- Study-weighted moments conditional on the computed tissue signal.
    The weights, predictions and observed changes are decoded exactly. -/
structure Moments where
  xx : Rat
  xy : Rat
  yy : Rat

def moments (v : List ((Obs × Float) × Float)) : Option Moments := do
  let terms ← v.mapM fun ((r,x),w) => do
    let a ← Sensitivity.binary64 x
    let b ← Sensitivity.binary64 r.change
    let weight ← Sensitivity.binary64 w
    guard (0 < weight)
    return Moments.mk (weight*a*a) (weight*a*b) (weight*b*b)
  return ⟨(terms.map Moments.xx).sum,(terms.map Moments.xy).sum,(terms.map Moments.yy).sum⟩

def Moments.optimum (m : Moments) : Rat := max 0 (m.xy/m.xx)
def Moments.loss (m : Moments) (s : Rat) : Rat := m.xx*s^2 - 2*m.xy*s + m.yy

def checkFit (v : List ((Obs × Float) × Float)) (speed beta mse : Float) : Option Fit := do
  let m ← moments v
  let b ← Sensitivity.binary64 beta
  let e ← Sensitivity.binary64 mse
  let optimum := m.optimum
  let loss := m.loss optimum
  let tol : Rat := 1 / 100000000
  guard (0 < m.xx ∧ 0 ≤ loss ∧ 0 ≤ b ∧ 0 ≤ e ∧
    -tol ≤ b-optimum ∧ b-optimum ≤ tol ∧ -tol ≤ e-loss ∧ e-loss ≤ tol)
  return ⟨speed,beta,mse,loss⟩

def fitAt (t : Target) (rows : List Obs) (speed : Float) (steps := 24) : Option Fit := do
  guard (!rows.isEmpty && rows.all Obs.valid)
  let xs ← rows.mapM fun r => signal t speed r.x steps
  let v := (rows.zip xs).zip (weights rows)
  let xx := (v.map fun ((_,x),w) => w*x*x).sum
  guard (xx > 0 && xx.isFinite)
  let beta := max 0 ((v.map fun ((r,x),w) => w*x*r.change).sum / xx)
  let mse := (v.map fun ((r,x),w) => w*sq (r.change-beta*x)).sum
  guard (beta.isFinite && mse.isFinite)
  checkFit v speed beta mse

def grid : List Float := [0.0625,0.125,0.25,0.5,1,2,4,8,16]

/-- Break exact ties in the original order of the candidate speeds. -/
def bestFit (fits : List Fit) : Option Fit := fits.minOn? Fit.minimum

def validate (name : String) (t : Target) (train test : List Obs)
    (steps := 24) (wide := false) : Option (List String) := do
  guard (!test.isEmpty && test.all Obs.valid && (ids test).all fun i => !(ids train).contains i)
  let speeds := if wide then [0.00390625,0.0078125,0.015625,0.03125] ++ grid ++ [32,64,128,256] else grid
  let fits ← speeds.mapM fun speed => fitAt t train speed steps
  let best ← bestFit fits
  let base ← fits.find? (·.speed == 1)
  let near := fits.filter (·.mse ≤ best.mse*1.05)
  let avg := (List.zipWith (fun r w => w*r.change) train (weights train)).sum
  let predict := fun (f : Fit) (r : Obs) => do
    return f.scale * (← signal t f.speed r.x steps)
  let mae := fun (f : Fit) => do
    let ys ← test.mapM (predict f)
    return (((test.zip ys).zip (weights test)).map fun ((r,y),w) => w*(r.change-y).abs).sum
  let meanErr := (List.zipWith (fun r w => w*(r.change-avg).abs) test (weights test)).sum
  let similar ← near.mapM mae
  let err ← mae best
  let lo := similar.foldl min err
  let hi := similar.foldl max err
  let mut out := [s!"{name} {t.label} steps={steps} grid={speeds.length} speed={best.speed} scale={best.scale} meanMAE={meanErr} fixedMAE={← mae base} fitMAE={err} within5pct={near.length} nearMAE={lo}..{hi}"]
  if steps == 24 then
    out := out ++ ["  profile speed:MSE:scale " ++ String.intercalate " "
      (fits.map fun f => s!"{f.speed}:{f.mse}:{f.scale}")]
    for r in test do
      out := out ++ [s!"  {r.study} {r.arm} visit={r.x.periods.length} observed={r.change} fixed={← predict base r} fit={← predict best r}"]
  return out

def report : Thunk (Option (List String)) := Thunk.mk fun _ => do
  let mut out := []
  for (steps,wide) in [(24,false),(96,false),(96,true)] do
    for t in [Target.lipid,.cap] do
      let train := development t
      let test := excluded t
      out := out ++ (← validate "external" t train test steps wide)
    let pac := inflammation "PACMAN-AMI" Artery.pacman
    let col := inflammation "COLOCT" Artery.coloct
    out := out ++ (← validate "PACMAN->COLOCT" .immune pac col steps wide)
    out := out ++ (← validate "COLOCT->PACMAN" .immune col pac steps wide)
  return out

end NutriForm.Validation.TissueKinetics
