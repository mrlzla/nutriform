module
public import NutriForm.Validation.VerifiedLinear
public import NutriForm.Validation.PersonalTransfer
meta import NutriForm.Validation.PersonalGlucose

/-! Meal-level deviations from the existing personal glucose forecast. A
    separate calibration for each measured channel avoids filling absent
    composition or sleep logs with zero. -/
@[expose] public section
namespace NutriForm.Validation.MealContext
open PersonalGlucose
open VascularRisk (Vec)

structure Extra where
  protein : Option Float := none
  fat : Option Float := none
  fiber : Option Float := none
  exercise : Option Float := none
  gap : Option Float := none
  deriving Inhabited

def Extra.valid (x : Extra) : Bool :=
  [x.protein,x.fat,x.fiber,x.exercise,x.gap].all (fun v => v.all fun a => a.isFinite && a ≥ 0)
    && x.exercise.all (· ≤ 60.000001) && x.gap.all (· ≥ 120)

def parseExtra (xs : List String) : Option Extra := do
  let [p,f,b,a,g] ← xs.mapM PersonalTransfer.optional | none
  let x := Extra.mk p f b a g
  guard x.valid
  return x

structure Row where
  old : PersonalTransfer.Record
  extra : Extra
  deriving Inhabited

def parse (s : String) : Option Row := do
  let (base,more) := (s.splitOn "\t").splitAt 13
  return ⟨← PersonalTransfer.parse (String.intercalate "\t" base),← parseExtra more⟩

inductive Block where
  | nutrients | mixture | timing | movement | night | fiber
  deriving BEq, Repr, Inhabited

def blocks := [Block.mixture,.timing,.movement,.night]

def Block.label : Block → String
  | .nutrients => "protein_fat"
  | .mixture => "combinations"
  | .timing => "timing"
  | .movement => "exercise"
  | .night => "sleep"
  | .fiber => "fiber"

def Block.size : Block → Nat
  | .nutrients => 2
  | .mixture => 5
  | .timing => 5
  | .movement => 2
  | .night => 3
  | .fiber => 2

/-- All features are available at the meal. Time is local; gap comes from
    the raw meal log, including prior meals without a usable glucose window. -/
def features (b : Block) (r : Input) (x : Extra) : Option Vec := do
  let c := Float.log ((30+r.carbs)/80)
  let t := Float.ofNat r.clock * (2*3.141592653589793/1440)
  match b with
  | .nutrients | .mixture =>
    let p := Float.log ((20+(← x.protein))/40)
    let f := Float.log ((15+(← x.fat))/30)
    if b == .nutrients then return #[p,f]
    return #[p,f,c*p,c*f,p*f]
  | .timing =>
    let gap := Float.log ((min 1440 (← x.gap))/240)
    return #[gap,(2*t).sin,(2*t).cos,c*t.sin,c*t.cos]
  | .movement =>
    let a := (← x.exercise)/30
    return #[a,a*c]
  | .night =>
    let s := ((← r.sleep)-7)/2
    return #[s*s,s*c,s*t.cos]
  | .fiber =>
    let f := Float.log ((5+(← x.fiber))/10)
    return #[f,f*c]

structure Calibration where
  block : Block
  center : Vec
  beta : Vec
  deriving Inhabited

structure Sample where
  row : Row
  residual : Float
  deriving Inhabited

abbrev Panel := Array Row

def training (data : Panel) (target : PersonalTransfer.Target) (model : PersonalTransfer.Fit)
    (excluded : String) : Option (Array Sample) := do
  guard (!data.isEmpty && data.all (·.old.study != excluded))
  let mut result := #[]
  for name in MealHistory.studies.filter (· != excluded) do
    let subset := data.filter (·.old.study == name)
    let predictions ← PersonalTransfer.replay target (subset.map Row.old) model.population model.offset model.rule
    result := result ++ subset.zipWith (fun r p => Sample.mk r (p.observed-p.personal)) predictions
  return result

/-- Fit slopes from within-person deviations. Repeated recordings share the
    same person's weight. The test person's future mean is never used. -/
def calibrate (src : Array Sample) (block : Block) (excluded : String) : Option Calibration := do
  guard (src.all (·.row.old.study != excluded))
  let points := src.filterMap fun a => do
    let x ← features block a.row.old.x a.row.extra
    return ((a.row.old.study,a.row.old.person),x,a.residual)
  let n := block.size
  let mut sums : Std.HashMap (String × Nat) (Vec × Float × Nat) := {}
  for (key,x,y) in points do
    let (a,t,k) := sums.getD key (Array.replicate n 0,0,0)
    sums := sums.insert key (a.zipWith (· + ·) x,t+y,k+1)
  let mut counts : Std.HashMap String Nat := {}
  for ((study,_),_,_,k) in sums.toArray do
    if k ≥ 2 then counts := counts.insert study (1+counts.getD study 0)
  guard (!counts.isEmpty)
  let mut center := Array.replicate n 0.0
  let mut rows := #[]
  for (key,x,y) in points do
    let (a,t,k) := sums[key]!
    if k < 2 then continue
    let w := 1/Float.ofNat (counts[key.1]!*k)
    center := center.zipWith (fun v u => v+w*u/Float.ofNat counts.size) x
    let z := x.zipWith (fun value total => value-total/Float.ofNat k) a
    rows := rows.push (VascularRisk.Row.mk (#[1.0] ++ z) (y-t/Float.ofNat k) w)
  let b ← VerifiedLinear.fit rows 30
  return ⟨block,center,b.extract 1 (n+1)⟩

/-- A missing block contributes no correction. Other measured blocks remain usable. -/
def design (models : List Calibration) (r : Input) (x : Extra) : Option (Vec × Float) := do
  guard (x.valid && r.valid)
  let mut effect := 0.0
  let mut z := #[]
  for m in models do
    let n := m.block.size
    guard (m.center.size == n && m.beta.size == n)
    let current := match features m.block r x with
      | none => Array.replicate n 0.0
      | some v => v.zipWith (· - ·) m.center
    effect := effect + (current.zipWith (· * ·) m.beta).sum
    z := z ++ current
  guard (effect.isFinite && z.all Float.isFinite)
  return (z,effect)

structure Profile where
  base : PersonalGlucose.Profile
  models : List Calibration
  residual : State
  deriving Inhabited

def start (fit : PersonalTransfer.Fit) (models : List Calibration) : Option Profile := do
  let base ← PersonalGlucose.Profile.start fit.population fit.rule
  let n := (models.map (·.block.size)).sum
  guard (n > 0 && (models.map (·.block)).eraseDups.length == models.length)
  let mut gram := Array.replicate (n*n) 0.0
  for i in [:n] do gram := gram.set! (i*n+i) (1/30)
  return ⟨base,models,⟨0,0,Array.replicate n 0.0,gram⟩⟩

structure PendingMeal where
  base : PersonalGlucose.Pending
  added : PersonalGlucose.Pending
  deriving Inhabited

/-- The extra coefficients correct the old model's errors. They never
    replace the old model's own response and update history. -/
def predict (p : Profile) (x : Input) (a : Extra) : Option PendingMeal := do
  let prior ← p.base.next x
  let (z,y) ← design p.models x a
  guard (x.minute ≥ p.residual.available && p.residual.adjustment.size == z.size)
  let shift := (z.zipWith (· * ·) p.residual.adjustment).sum
  let estimate := prior.estimate+y+shift
  guard estimate.isFinite
  return ⟨prior,⟨x,estimate,prior.estimate+y,p.residual,z⟩⟩

def learn (state : Profile) (x : Input) (a : Extra) (y : Float) : Option Profile := do
  let m ← predict state x a
  let base := {state.base with state := ← observe m.base y}
  return ⟨base,state.models,← observe m.added y⟩

#guard !(Extra.mk none none none (some 61) none).valid
#guard (features .mixture ⟨0,110,5,50,720,none,none,none⟩ {}).isNone
#guard (features .mixture ⟨0,110,5,50,720,none,none,none⟩
  ⟨some 20,some 15,none,none,none⟩).any (·.size == 5)

end NutriForm.Validation.MealContext
