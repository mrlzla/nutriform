module
public import NutriForm.Validation.VerifiedLinear
public import NutriForm.Paths
public import NutriForm.Validation.ProcessingCohort
public import NutriForm.Validation.MealHistory

/-! Repeated standardized meal challenges. The same 15-minute grid and
    time-zero reference are used in each cohort. No free-living meals enter. -/
@[expose] public section
namespace NutriForm.Validation.RepeatMeals
open VascularRisk (Vec)

def studies := ["FoodYou","Stanford","Duke"]
def header := "study\tperson\tfood\tminute\tg0\tg15\tg30\tg45\tg60\tg75\tg90\tg105\tg120"

structure Visit where
  study : String
  person : Nat
  food : String
  minute : Nat
  trace : Vec
  deriving Inhabited

def parse (line : String) : Option Visit := do
  let s :: i :: f :: m :: xs := line.splitOn "\t" | none
  let id ← i.toNat?
  let t ← m.toNat?
  let trace ← xs.toArray.mapM MealHistory.scalar
  guard (studies.contains s && id > 0 && !f.isEmpty && trace.size == 9 &&
         trace.all (fun v => v > 0 && v ≤ 600))
  return ⟨s,id,f,t,trace⟩

inductive Target where
  | mean | peak | positive
  deriving BEq, Repr, Inhabited

def Target.label : Target → String
  | .mean => "mean_rise_mg_dl"
  | .peak => "peak_rise_mg_dl"
  | .positive => "positive_iauc_mg_min_dl"

/-- Positive area on a single 15-minute segment, interpolating a zero crossing. -/
def above (a b : Float) : Float :=
  if a ≥ 0 && b ≥ 0 then 7.5*(a+b)
  else if a ≤ 0 && b ≤ 0 then 0
  else 7.5*(max a b)*(max a b)/(a-b).abs

def outcome (target : Target) (trace : Vec) : Option Float := do
  guard (trace.size == 9 && trace.all (fun v => v.isFinite && v > 0 && v ≤ 600))
  let ref := trace[0]!
  let mut total := 0.0
  for i in [:8] do
    let a := trace[i]! - ref
    let b := trace[i+1]! - ref
    total := match target with
      | .mean => total + (a+b)/16
      | .peak => max total b
      | .positive => total + above a b
  return total

abbrev Key := String × Nat

structure Pair where
  id : Key
  food : String
  first : Visit
  second : Visit
  deriving Inhabited

/-- At most one pair per participant and food. The primary comparison uses
    visits one and two. A sensitivity comparison uses the last eligible retest. -/
def makePairs (visits : Array Visit) (last := false) : Option (Array Pair) := do
  let mut groups : Std.HashMap (Key × String) (Array Visit) := {}
  for v in visits do
    let k := ((v.study,v.person),v.food)
    groups := groups.insert k ((groups.getD k #[]).push v)
  let mut pairs := #[]
  for ((key,f),g) in groups.toArray do
    let sorted := g.qsort fun a b => a.minute < b.minute
    if sorted.size < 2 then continue
    let a := sorted[0]!
    let b := if last then sorted.back! else sorted[1]!
    guard (a.minute + 720 ≤ b.minute)
    pairs := pairs.push ⟨key,f,a,b⟩
  return pairs

structure Example where
  id : Key
  prior : Float
  preChange : Float
  later : Float
  deriving Inhabited

def sample (t : Target) (p : Pair) : Option Example := do
  let x ← outcome t p.first.trace
  let y ← outcome t p.second.trace
  return ⟨p.id,x,p.second.trace[0]! - p.first.trace[0]!,y⟩

/-- Both reference outcomes must be complete before either retest begins.
    The orientation is by meal label, independent of glucose values. -/
def contrasts (pairs : Array Pair) (t : Target) : Option (Array Example) := do
  let mut groups : Std.HashMap Key (Array Pair) := {}
  for p in pairs do groups := groups.insert p.id ((groups.getD p.id #[]).push p)
  let mut result := #[]
  for (id,g) in groups.toArray do
    for a in g do
      for b in g do
        if a.food ≥ b.food then continue
        if max a.first.minute b.first.minute + 120 > min a.second.minute b.second.minute then continue
        let x ← sample t a
        let y ← sample t b
        result := result.push ⟨id,y.prior-x.prior,y.preChange-x.preChange,y.later-x.later⟩
  return result

/-- Participants have equal weight within a study. In calibration each
    study has equal weight despite differences in the number of people. -/
def weights (xs : Array Example) : Vec := Id.run do
  let mut sizes : Std.HashMap Key Nat := {}
  let mut people : Std.HashMap String Nat := {}
  for r in xs do
    if !sizes.contains r.id then people := people.insert r.id.1 (people.getD r.id.1 0 + 1)
    sizes := sizes.insert r.id (sizes.getD r.id 0 + 1)
  return xs.map fun r => 1.0/Float.ofNat (people.size*people[r.id.1]!*sizes[r.id]!)

def avg (w y : Vec) := (w.zipWith (· * ·) y).sum / w.sum

def uniquePeople (xs : Array Example) := (xs.map (·.id)).toList.eraseDups.length

structure Fit where
  center : Float
  intercept : Float
  previous : Float
  baseline : Float
  noise90 : Float
  deriving Repr

/-- Reference marker drift is known at the start of the second challenge.
    For food contrasts, zero intercept ensures reversing labels negates the
    estimate. The coefficients are estimated only from the source studies. -/
def fit (src : Array Example) (excluded : String) (difference : Bool) : Option Fit := do
  guard (!src.isEmpty && src.all (fun r => r.id.1 != excluded))
  let w := weights src
  let feature := fun r => #[Example.prior r,r.preChange]
  let rows := src.zipWith (fun r a => VascularRisk.Row.mk (#[1.0] ++ feature r) r.later a) w
  let beta ← if difference then do
      let reflected := rows.map fun r => {r with x := #[1,-r.x[1]!,-r.x[2]!],y := -r.y}
      VerifiedLinear.fit (rows ++ reflected) 0.000001
    else VerifiedLinear.fit rows 0.000001
  let diff := src.map fun r => (r.later-r.prior).abs
  let mut mass := 0.0
  let mut radius := 0.0
  for (amount,a) in (diff.zip w).qsort (fun x y => x.1 < y.1) do
    radius := amount
    mass := mass + a
    if mass ≥ 0.90 then break
  return ⟨if difference then 0 else avg w (src.map (·.later)),
    if difference then 0 else beta[0]!,beta[1]!,beta[2]!,radius⟩

def predict (b : Fit) (prior preChange : Float) :=
  b.intercept + b.previous*prior + b.baseline*preChange

def rankAccuracy (x y : Float) := if x*y > 0 then 1.0 else if x*y < 0 then 0.0 else 0.5

def standardError (xs : Array Example) (loss : Example → Float) : Option Float := do
  let mut totals : Std.HashMap Key (Float × Nat) := {}
  for r in xs do
    let (a,n) := totals.getD r.id (0,0)
    totals := totals.insert r.id (a+loss r,n+1)
  let gains := totals.toArray.map fun (_,a,n) => a/Float.ofNat n
  let count := Float.ofNat gains.size
  guard (count ≥ 2)
  let mu := gains.sum/count
  return ((gains.map fun x => (x-mu)*(x-mu)).sum/(count*(count-1))).sqrt

def csvHeader := "test,task,visit,target,n_train,n_test,pairs,source_mean_mae,copy_mae,fit_mae,gain,gain_se,intercept,prior_coef,pre_change_coef,source_gap_p90,gap_coverage,copy_order,fit_order,prior_only_mae,baseline_only_mae"

def score (data : Array Example) (holdout : String) (t : Target) (difference last : Bool) :
    Option String := do
  let src := data.filter (·.id.1 != holdout)
  let test := data.filter (·.id.1 == holdout)
  guard (!test.isEmpty && src.all (·.id.1 != holdout))
  let b ← fit src holdout difference
  -- Fit each input alone on the same source people. A prior-only
  -- regression can improve on direct copying through shrinkage.
  let priorOnly ← fit (src.map fun r => {r with preChange := 0}) holdout difference
  let baseOnly ← fit (src.map fun r => {r with prior := 0}) holdout difference
  let w := weights test
  let mean := fun f => avg w (test.map f)
  let pred := fun r => predict b r.prior r.preChange
  let gap := fun r => (Example.later r-r.prior).abs
  let err := fun r => (Example.later r-pred r).abs
  let gain := fun r => gap r - err r
  let task := if difference then "contrast" else "repeat"
  let visit := if last then "last" else "second"
  let ranks := if difference then
      s!"{mean (fun r => rankAccuracy r.prior r.later)},{mean (fun r => rankAccuracy (pred r) r.later)}"
    else ","
  let metaInfo := s!"{holdout},{task},{visit},{t.label},{uniquePeople src},{uniquePeople test},{test.size}"
  let loss := s!"{mean (fun r => (b.center-r.later).abs)},{mean gap},{mean err},{mean gain},{← standardError test gain}"
  let params := s!"{b.intercept},{b.previous},{b.baseline},{b.noise90},{mean (fun r => if gap r ≤ b.noise90 then 1 else 0)}"
  let priorErr := mean (fun r => (r.later - predict priorOnly r.prior 0).abs)
  let baseErr := mean (fun r => (r.later - predict baseOnly 0 r.preChange).abs)
  return s!"{metaInfo},{loss},{params},{ranks},{priorErr},{baseErr}"

def report (data : Array Visit) : Option (List String) := do
  guard (studies.all fun s => data.any (·.study == s))
  let mut out := [csvHeader]
  for last in [false,true] do
    let pairs ← makePairs data last
    for t in [Target.mean,.peak,.positive] do
      let records ← pairs.mapM (sample t)
      for held in studies do out := out ++ [← score records held t false last]
      let diffs ← contrasts pairs t
      for held in ["FoodYou","Stanford"] do out := out ++ [← score diffs held t true last]
  return out

def load : IO (Option (Array Visit)) := do
  let file ← NutriForm.Paths.data "build/repeated/visits.tsv"
  unless ← System.FilePath.pathExists file do
    IO.eprintln "Prepare public meal challenges with python3 -B scripts/prepare_repeated_meals.py"
    return none
  let h :: lines := (← IO.FS.readFile file).trimAscii.toString.splitOn "\n" | return none
  unless h == header do return none
  let mut visits := #[]
  for line in lines do
    let some r := parse line | do IO.eprintln s!"Invalid challenge at row {visits.size+2}"; return none
    visits := visits.push r
  return some visits

def run : IO UInt32 := do
  let some data ← load | return 2
  let some result := report data | return 1
  for line in result do IO.println line
  return 0

#guard outcome .mean #[100,110,110,110,110,110,110,110,100] == some 8.75
#guard outcome .peak #[100,90,90,90,90,90,90,90,90] == some 0
#guard above (-10) 10 == 37.5
#guard (outcome .positive #[100]).isNone

end NutriForm.Validation.RepeatMeals
