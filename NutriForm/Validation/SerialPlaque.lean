module
public import Std

/-! Reconstruction of published arm summaries. See docs/SERIAL_PLAQUE.md for
    tables, denominators, estimands, arm order and limits on transport. -/
@[expose] public section
namespace NutriForm.Validation.SerialPlaque

inductive Endpoint where
  | pav | cap | arc | nirs
  deriving BEq, Repr, Inhabited, DecidableEq

def Endpoint.label : Endpoint → String
  | .pav => "PAV-pp"
  | .cap => "minFCT-um"
  | .arc => "maxArc-deg"
  | .nirs => "maxLCBI4mm"

def Endpoint.scale : Endpoint → Rat
  | .pav => 10
  | .cap => 50
  | .arc => 60
  | .nirs => 100

structure Lipids where
  apo0 : Rat
  apo1 : Rat
  ldl0 : Rat
  ldl1 : Rat
  deriving Repr, DecidableEq

structure Scan where
  endpoint : Endpoint
  initial : Rat
  change : Rat
  deriving Repr, DecidableEq

structure Arm where
  study : String
  group : String
  years : Rat
  lipids : Lipids
  scans : List Scan
  deriving Repr, DecidableEq

/-- ApoB and LDL-C in mg/dL. Post-baseline levels may be achieved or time-weighted.
    Scan entries are baseline and published change, not the two raw endpoints. -/
def earlier : List Arm := [
  ⟨"REVERSAL","prava",3/2,⟨153,1181/10,1502/10,1104/10⟩,[⟨.pav,395/10,19/10⟩]⟩,
  ⟨"REVERSAL","atorva",3/2,⟨1524/10,918/10,1502/10,789/10⟩,[⟨.pav,384/10,6/10⟩]⟩,
  ⟨"ASTEROID","rosuva",2,⟨1279/10,745/10,1304/10,608/10⟩,[⟨.pav,396/10,-98/100⟩]⟩,
  ⟨"JAPAN-ACS","pitava",19/24,⟨1036/10,733/10,1309/10,811/10⟩,[⟨.pav,494/10,-57/10⟩]⟩,
  ⟨"JAPAN-ACS","atorva",4/5,⟨1048/10,746/10,1338/10,841/10⟩,[⟨.pav,505/10,-63/10⟩]⟩,
  ⟨"Hong","atorva",11/12,⟨93,60,117,70⟩,[⟨.pav,499/10,-19/100⟩]⟩,
  ⟨"Hong","rosuva",11/12,⟨95,59,122,62⟩,[⟨.pav,48,-73/100⟩]⟩,
  ⟨"SATURN","atorva",2,⟨1049/10,751/10,1199/10,702/10⟩,[⟨.pav,36,-99/100⟩]⟩,
  ⟨"SATURN","rosuva",2,⟨1054/10,725/10,120,626/10⟩,[⟨.pav,367/10,-122/100⟩]⟩,
  ⟨"PRECISE-IVUS","atorva",97/120,⟨94,69,1083/10,733/10⟩,[⟨.pav,509/10,-3/10⟩]⟩,
  ⟨"PRECISE-IVUS","ezetimibe",101/120,⟨969/10,625/10,1098/10,632/10⟩,[⟨.pav,513/10,-14/10⟩]⟩,
  ⟨"GLAGOV","control",78/52,⟨819/10,835/10,924/10,93⟩,[⟨.pav,372/10,5/100⟩]⟩,
  ⟨"GLAGOV","evo",78/52,⟨811/10,424/10,926/10,366/10⟩,[⟨.pav,364/10,-95/100⟩]⟩,
  ⟨"TRUTH","low",2/3,⟨80,60,100,67⟩,[⟨.pav,542/10,15/10⟩]⟩,
  ⟨"TRUTH","mid",2/3,⟨103,75,132,87⟩,[⟨.pav,549/10,-85/100⟩]⟩,
  ⟨"TRUTH","high",2/3,⟨128,85,162,100⟩,[⟨.pav,546/10,-65/100⟩]⟩,
  ⟨"Dong","statins",1,⟨89,633/10,1094/10,739/10⟩,
    [⟨.cap,611/10,98⟩,⟨.arc,2412/10,-348/10⟩]⟩,
  ⟨"YELLOW-II","rosuva",10/52,⟨796/10,574/10,868/10,506/10⟩,
    [⟨.pav,6071/100,26/100⟩,⟨.cap,1009/10,77/10⟩,⟨.arc,1472/10,-8⟩,⟨.nirs,4166/10,-164/10⟩]⟩
]

def excluded : List Arm := [
  ⟨"HUYGENS","control",50/52,⟨929/10,796/10,1421/10,872/10⟩,
    [⟨.pav,451/10,-61/100⟩,⟨.cap,546/10,215/10⟩,⟨.arc,2248/10,-314/10⟩]⟩,
  ⟨"HUYGENS","evo",50/52,⟨91,388/10,1404/10,281/10⟩,
    [⟨.pav,458/10,-229/100⟩,⟨.cap,566/10,427/10⟩,⟨.arc,2302/10,-575/10⟩]⟩,
  ⟨"PACMAN-AMI","control",1,⟨1136/10,726/10,1509/10,744/10⟩,
    [⟨.pav,4301/100,-92/100⟩,⟨.cap,11053/100,3319/100⟩,⟨.nirs,27623/100,-3760/100⟩]⟩,
  ⟨"PACMAN-AMI","ali",1,⟨1154/10,323/10,1548/10,236/10⟩,
    [⟨.pav,4091/100,-213/100⟩,⟨.cap,10697/100,6267/100⟩,⟨.nirs,26060/100,-7942/100⟩]⟩
]

/-- Groups selected on achieved ApoB change. Used only as an additional
    external stress test of the PAV models. NIRS here is a relative endpoint. -/
def optimal : List Arm := [
  ⟨"OPTIMAL","no-drop",48/52,⟨634/10,735/10,784/10,79⟩,[⟨.pav,477/10,-33/100⟩]⟩,
  ⟨"OPTIMAL","drop",48/52,⟨74,57,921/10,60⟩,[⟨.pav,451/10,-27/100⟩]⟩
]

def allArms := earlier ++ excluded

def Arm.scan (a : Arm) (e : Endpoint) : Option Scan :=
  a.scans.find? (·.endpoint == e)

def Arm.valid (a : Arm) : Bool :=
  let b := a.lipids
  !a.study.isEmpty && !a.group.isEmpty && [a.years,b.apo0,b.apo1,b.ldl0,b.ldl1].all (· > 0) &&
  !a.scans.isEmpty && (a.scans.map (·.endpoint)).eraseDups.length == a.scans.length &&
  a.scans.all fun s => [s.initial,s.initial+s.change].all fun x =>
    x ≥ 0 && match s.endpoint with
    | .pav => x ≤ 100
    | .cap => true
    | .arc => x ≤ 360
    | .nirs => x ≤ 1000

def studies (arms : List Arm) := (arms.map (·.study)).eraseDups
def eligible (arms : List Arm) (e : Endpoint) (needCap := false) :=
  arms.filter fun a => (a.scan e).isSome && (!needCap || (a.scan .cap).isSome)

inductive Rule where
  | mean | image | initialLDL | initialBoth | initialCap | ldl | achieved | serial | plusCap
  deriving BEq, DecidableEq, Repr, Inhabited

def Rule.label : Rule → String
  | .mean => "mean"
  | .image => "scan"
  | .initialLDL => "startLDL"
  | .initialBoth => "startBoth"
  | .initialCap => "startBothCap"
  | .ldl => "serialLDL"
  | .achieved => "addAchievedB"
  | .serial => "serialBoth"
  | .plusCap => "serialBothCap"

def Rule.needsCap (r : Rule) := r == .initialCap || r == .plusCap

/-- Only the baseline image enters the predictor. Treatment-period lipid
    summaries are permitted in the explicitly conditional models. -/
structure Inputs where
  years : Rat
  lab : Lipids
  initial : Rat
  cap : Option Rat
  deriving Repr

def inputs (e : Endpoint) (a : Arm) : Option Inputs := do
  return ⟨a.years,a.lipids,(← a.scan e).initial,(a.scan .cap).map (·.initial)⟩

abbrev Vec := Array Rat

def features (e : Endpoint) (r : Rule) (x : Inputs) : Option Vec := do
  let b := x.lab
  let base := #[1,x.years,x.initial/e.scale]
  let start := base.push (b.ldl0/40)
  let pre := start.push (b.apo0/30)
  let ldl := start.push (b.ldl1/40)
  let ach := ldl.push (b.apo1/30)
  let both := ach.push (b.apo0/30)
  match r with
  | .mean => return #[1]
  | .image => return base
  | .initialLDL => return start
  | .initialBoth => return pre
  | .ldl => return ldl
  | .achieved => return ach
  | .serial => return both
  | .initialCap | .plusCap =>
    guard (e == .pav)
    return (if r == .initialCap then pre else both).push ((← x.cap)/50)

/-- At fixed imaging interval, the baseline features ignore every possible
    replacement of the follow-up lipid results. -/
theorem baseline_invariance (x : Inputs) (e : Endpoint) (b l : Rat) (r : Rule)
    (h : r = .initialLDL ∨ r = .initialBoth ∨ r = .initialCap) :
    features e r { x with lab := {x.lab with apo1 := b, ldl1 := l} } = features e r x := by
  rcases h with rfl | rfl | rfl <;> rfl

/-- Solve a positive definite ridge system using exact Gauss-Jordan elimination.
    The intercept has positive mass. Every other diagonal receives a penalty. -/
def solve (matrix : Array Vec) : Option Vec := do
  let n := matrix.size
  guard (n > 0 && matrix.all (·.size == n+1))
  let mut m := matrix
  for i in [:n] do
    let pivot := m[i]![i]!
    guard (pivot > 0)
    let row := m[i]!.map (· / pivot)
    m := m.set! i row
    for j in [:n] do
      if j != i then
        let ratio := m[j]![i]!
        m := m.set! j (m[j]!.zipWith (fun a b => a - ratio*b) row)
  return m.map (·[n]!)

structure Fit where
  endpoint : Endpoint
  rule : Rule
  coefficients : Vec
  training : List String

def fit (e : Endpoint) (r : Rule) (train : List Arm) (penalty : Rat := 1) : Option Fit := do
  guard (penalty > 0 && train.all Arm.valid)
  let first ← train.head?
  let n := (← features e r (← inputs e first)).size
  let mut m := Array.replicate n (Array.replicate (n+1) (0 : Rat))
  for i in [1:n] do m := m.modify i (·.set! i penalty)
  for a in train do
    let x ← features e r (← inputs e a)
    let y := (← a.scan e).change
    let xy := x.push y
    let w : Rat := 1 / (train.filter (·.study == a.study)).length
    for i in [:n] do
      m := m.modify i fun row => row.zipWith (fun u v => u+w*x[i]!*v) xy
  return ⟨e,r,← solve m,studies train⟩

def Fit.predict (f : Fit) (x : Inputs) : Option Rat := do
  let v ← features f.endpoint f.rule x
  guard (v.size == f.coefficients.size)
  return (v.zipWith (· * ·) f.coefficients).sum

structure Prediction where
  study : String
  group : String
  observed : Rat
  predicted : Rat
  deriving Repr

def Fit.score (f : Fit) (test : List Arm) : Option (List Prediction) := do
  guard (!test.isEmpty && test.all fun a => a.valid && !f.training.contains a.study)
  test.mapM fun a => do
    let pred ← f.predict (← inputs f.endpoint a)
    return ⟨a.study,a.group,(← a.scan f.endpoint).change,pred⟩

def splitScore (e : Endpoint) (r : Rule) (train test : List Arm) (penalty : Rat := 1) :
    Option (List Prediction) := do
  let f ← fit e r train penalty
  f.score test

def rotate (e : Endpoint) (r : Rule) (arms : List Arm) (penalty : Rat := 1) :
    Option (List Prediction) := do
  guard (!arms.isEmpty)
  let parts ← (studies arms).mapM fun id =>
    splitScore e r (arms.filter (·.study != id)) (arms.filter (·.study == id)) penalty
  return parts.flatten

def average (xs : List Rat) := xs.sum / xs.length

def studyErrors (rows : List Prediction) : List Rat :=
  (rows.map (·.study)).eraseDups.map fun name =>
    average ((rows.filter (·.study == name)).map fun p => (p.predicted - p.observed).abs)

def mae (rows : List Prediction) := average (studyErrors rows)

/-- Separate treatment-contrast estimand. Only prespecified two-arm randomized
    trials. No outcome-defined strata, pooled arms, single arms or reused substudies. -/
def randomized : List String :=
  ["REVERSAL","JAPAN-ACS","Hong","SATURN","PRECISE-IVUS","GLAGOV","HUYGENS","PACMAN-AMI"]

structure Contrast where
  study : String
  deltaLDL : Rat
  achievedB : Rat
  deltaB : Rat
  years : Rat
  deltaPAV : Rat

def contrast (id : String) : Option Contrast := do
  guard (randomized.contains id)
  let [c,t] := allArms.filter (·.study == id) | none
  let a := c.lipids
  let b := t.lipids
  let gap := b.apo1-a.apo1
  let ldl := (b.ldl1-b.ldl0)-(a.ldl1-a.ldl0)
  return ⟨id,ldl,gap,gap-(b.apo0-a.apo0),(c.years+t.years)/2,
    (← t.scan .pav).change - (← c.scan .pav).change⟩

inductive GapRule where
  | ldl | achieved | serial | time
  deriving BEq

def GapRule.label : GapRule → String
  | .ldl => "deltaLDL"
  | .achieved => "achievedB"
  | .serial => "deltaB"
  | .time => "deltaBYears"

def gapFeature (r : GapRule) (c : Contrast) : Rat :=
  match r with
  | .ldl => c.deltaLDL
  | .achieved => c.achievedB
  | .serial => c.deltaB
  | .time => c.deltaB * c.years

def gapPredict (r : GapRule) (train : List Contrast) (test : Contrast) :
    Option Prediction := do
  guard (train.all (·.study != test.study))
  let xx := (train.map fun t => (gapFeature r t)^2).sum
  guard (xx > 0)
  let xy := (train.map fun t => gapFeature r t * t.deltaPAV).sum
  return ⟨test.study,"contrast",test.deltaPAV,gapFeature r test * xy/xx⟩

def gapScores (r : GapRule) (rotateAll : Bool) : Option (List Prediction) := do
  let data ← randomized.mapM contrast
  let test := if rotateAll then data else data.filter fun t => (studies excluded).contains t.study
  test.mapM fun t =>
    let train := data.filter fun a =>
      if rotateAll then a.study != t.study else (studies earlier).contains a.study
    gapPredict r train t

end NutriForm.Validation.SerialPlaque
