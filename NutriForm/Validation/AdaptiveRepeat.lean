module
public import NutriForm.Validation.RepeatEvidence

/-! Learn a distribution of persistent person-by-meal responses and separate
    visit noise from stable signal. All fits and jackknifes use source data. -/
@[expose] public section
namespace NutriForm.Validation.AdaptiveRepeat
open RepeatMeals
open VascularRisk (Vec)

structure Observation where
  id : Key
  x : Float  -- first starting level centred at 100, or a difference of levels
  y : Float  -- earlier outcome
  u : Float  -- second starting level
  v : Float  -- later outcome
  deriving Inhabited

def Observation.example (a : Observation) : Example := ⟨a.id,a.y,a.u-a.x,a.v⟩

def row (t : Target) (p : Pair) : Option Observation := do
  let r ← sample t p
  return ⟨p.id,p.first.trace[0]! - 100,r.prior,p.second.trace[0]! - 100,r.later⟩

def comparisons (ps : Array Pair) (t : Target) : Option (Array Observation) := do
  let mut byPerson : Std.HashMap Key (Array Pair) := {}
  for p in ps do byPerson := byPerson.insert p.id ((byPerson.getD p.id #[]).push p)
  let mut out := #[]
  for (id,g) in byPerson.toArray do
    for a in g do
      for b in g do
        if a.food ≥ b.food then continue
        if max a.first.minute b.first.minute + 120 > min a.second.minute b.second.minute then continue
        let l ← row t a
        let r ← row t b
        out := out.push ⟨id,r.x-l.x,r.y-l.y,r.u-l.u,r.v-l.v⟩
  return out

/-- Average observed response and starting level across *only* the first
    two visits. The third outcome is reserved for scoring. -/
def thirds (data : Array Visit) (t : Target) : Option (Array Observation) := do
  let mut out := #[]
  for g in RepeatEvidence.visitPairs data 3 do
    let a := g[0]!
    let b := g[1]!
    let c := g[2]!
    guard (a.minute + 720 ≤ b.minute && b.minute + 720 ≤ c.minute)
    let y := ((← outcome t a.trace) + (← outcome t b.trace))/2
    out := out.push ⟨(a.study,a.person),(a.trace[0]!+b.trace[0]!)/2-100,y,
      c.trace[0]!-100,← outcome t c.trace⟩
  return out

/-- Raw moments of the visit midpoint and the paired difference. -/
def moments (a : Observation) : Vec :=
  let m := (a.x+a.u)/2
  let n := (a.y+a.v)/2
  let d := a.u-a.x
  let e := a.v-a.y
  #[m,n,m*m,m*n,n*n,d*d,d*e,e*e]

def average (rows : Array Vec) : Vec :=
  let sum := rows.foldl (fun v r => v.zipWith (· + ·) r) (Array.replicate (rows[0]?.getD #[]).size (0.0 : Float))
  sum.map (· / Float.ofNat rows.size)

structure Prior where
  center : Float
  beta : Float
  raw : Float
  noise : Float
  deriving Inhabited, Repr

def Prior.stable (p : Prior) := max 0.0 p.raw

def Prior.share (p : Prior) (n : Nat) : Float :=
  let total := Float.ofNat n * p.stable
  total / (p.noise+total)

def Prior.estimate (p : Prior) (n : Nat) (x y u : Float) : Float :=
  p.center + p.beta*u + p.share n * (y - p.center - p.beta*x)

/-- Nominal two-sided 90% Gaussian predictive half-width for one new visit.
    This includes uncertainty about the person's latent mean and day noise. -/
def Prior.radius (p : Prior) (n : Nat) :=
  1.6448536269514722 * (p.noise + p.stable*(1-p.share n)).sqrt

def identify (m : Vec) (contrast : Bool) : Option Prior := do
  guard (m.size == 8 && m.all Float.isFinite && m[5]! > 1e-10)
  let b := m[6]! / m[5]!
  let noise := (m[7]! - b*m[6]!)/2
  guard (noise > 1e-10)
  -- A contrast is oriented by label. Symmetrize it to avoid learning an
  -- artificial direction when a different pair is presented in reverse.
  let center : Float := if contrast then 0 else m[1]! - b*m[0]!
  let raw : Float := m[4]! - (2.0 : Float)*b*m[3]! + b*b*m[2]! - center*center - noise/2
  guard ([b,noise,center,raw].all Float.isFinite)
  return ⟨center,b,raw,noise⟩

abbrev Strata := Array (Array Vec)

def strata (src : Array Observation) (excluded : String) : Option Strata := do
  guard (!src.isEmpty && src.all (·.id.1 != excluded))
  let mut result := #[]
  for study in studies do
    let mut group : Std.HashMap Nat (Array Vec) := {}
    for a in src do
      if a.id.1 != study then continue
      group := group.insert a.id.2 ((group.getD a.id.2 #[]).push (moments a))
    if group.isEmpty then continue
    guard (group.size ≥ 2)
    result := result.push (group.toArray.map fun (_,r) => average r)
  guard (!result.isEmpty)
  return result

def parameters (p : Prior) : Vec := #[p.center,p.beta,p.raw,p.noise,p.share 1]

/-- Delete one participant, including all their food pairs. Preserve equal
    total weight per study under each deletion. Sum stratum variances. -/
def jackknife (groups : Strata) (contrast : Bool) : Option Vec := do
  let means := groups.map average
  let mut variance := Array.replicate 5 (0.0 : Float)
  for i in [:groups.size] do
    let g := groups[i]!
    let n := Float.ofNat g.size
    guard (n ≥ 2)
    let values ← g.mapM fun rowStats => do
      let smaller := means[i]!.zipWith (fun m r => (m*n-r)/(n-1)) rowStats
      return parameters (← identify (average (means.set! i smaller)) contrast)
    let center := average values
    for v in values do
      let sq := v.zipWith (fun a b => (a-b)*(a-b)) center
      variance := variance.zipWith (fun a b => a + b*((n-1)/n)) sq
  return variance.map Float.sqrt

def intervalScore (error radius : Float) := 2*radius + 20*max 0 (error-radius)

def scoresHeader := "test,task,target,train_people,people,comparisons,copy_mae,previous_mae,hier_mae,gain_vs_previous,gain_se,copy_coverage,copy_width,copy_interval_score,hier_coverage,hier_width,hier_interval_score,previous_order,hier_order"

def parameterHeader := "test,task,target,train_people,center,baseline_slope,stable_variance_raw,noise_variance,personal_weight,center_se,baseline_slope_se,stable_variance_se,noise_variance_se,personal_weight_se"

set_option maxHeartbeats 600000 in
def evaluate (data testRows : Array Observation) (held : String) (target : Target)
    (contrast third : Bool) : Option (String × String) := do
  let src := data.filter (·.id.1 != held)
  let test := testRows.filter (·.id.1 == held)
  guard (!test.isEmpty && !(contrast && third))
  let groups ← strata src held
  let p ← identify (average (groups.map average)) contrast
  let train := src.map Observation.example
  let ref ← RepeatMeals.fit train held contrast
  let n := if third then 2 else 1
  let radius := p.radius n
  let predictNew := fun a => p.estimate n (Observation.x a) a.y a.u
  let predictOld := fun e => RepeatMeals.predict ref (Example.prior e) e.preChange
  let xs := test.map Observation.example
  let w := weights xs
  let mean := fun (f : Observation → Float) => avg w (test.map f)
  let copy := fun a => (Observation.v a-a.y).abs
  let old := fun a => (Observation.v a - predictOld a.example).abs
  let err := fun a => (Observation.v a - predictNew a).abs
  let changes := test.map fun a => { a.example with later := old a - err a }
  let se ← standardError changes (·.later)
  let kind := if third then "third" else if contrast then "contrast" else "repeat"
  let key := s!"{held},{kind},{target.label},{uniquePeople train}"
  let showVec := fun (v : Vec) => String.intercalate "," (v.toList.map toString)
  let params := s!"{key},{showVec (parameters p)},{showVec (← jackknife groups contrast)}"
  let score := s!"{key},{uniquePeople xs},{test.size},{mean copy},{mean old},{mean err},{mean old - mean err},{se}"
  let band := fun (f : Observation → Float) (r : Float) => s!"{mean (fun a => if f a ≤ r then 1 else 0)},{2*r},{mean (fun a => intervalScore (f a) r)}"
  let ranks := if contrast then
      s!"{mean (fun a => rankAccuracy (predictOld a.example) a.v)},{mean (fun a => rankAccuracy (predictNew a) a.v)}"
    else ","
  return (s!"{score},{band copy ref.noise90},{band err radius},{ranks}",params)

def report (data : Array Visit) (coefficients : Bool) : Option (Array String) := do
  let pairs ← makePairs data
  let mut out := #[if coefficients then parameterHeader else scoresHeader]
  for target in RepeatEvidence.targets do
    let records ← pairs.mapM (row target)
    let diffs ← comparisons pairs target
    let extra ← thirds data target
    for held in studies do
      let (s,p) ← evaluate records records held target false false
      out := out.push (if coefficients then p else s)
      if held != "Duke" then
        let (sc,pc) ← evaluate diffs diffs held target true false
        out := out.push (if coefficients then pc else sc)
      if held != "Stanford" && !coefficients then
        out := out.push (← evaluate records extra held target false true).1
  return out

def run (coefficients := false) : IO UInt32 := do
  let some data ← load | return 2
  let some result := report data coefficients | do
    IO.eprintln "Hierarchical repeat-meal fit failed. Check paired visits, reference meals and study exclusions."
    return 1
  for line in result do IO.println line
  return 0

end NutriForm.Validation.AdaptiveRepeat
