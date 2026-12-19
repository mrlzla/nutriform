module
public import Std

@[expose] public section
namespace NutriForm.Validation.VascularRisk

/-- All features precede follow-up. Years are the start of two-year NHANES cycles. -/
structure Person where
  year : Nat
  stratum : Nat
  psu : Nat
  units : Nat
  weight : Float
  age : Float
  male : Float
  apo : Float
  sbp : Float
  smoking : Float
  a1c : Float
  bmi : Float
  prior : Float
  crp : Option Float
  homa : Option Float

structure Followup where
  person : Person
  months : Nat
  /-- Zero for assumed alive, positive for the public leading cause code. -/
  cause : Nat

def Followup.label (r : Followup) (months : Nat) (allCause : Bool) : Option Bool :=
  if r.months < months && r.cause == 0 then none
  else some (r.months ≤ months && r.cause != 0 && (allCause || r.cause == 1))

inductive Model where
  | basic | apo | pressure | smoker | metabolic | contextOnly | context | interactions
  | inflammation | resistance | crpInteraction | homaInteraction
  deriving BEq, Repr, Inhabited

abbrev Vec := Array Float

def features (m : Model) (r : Person) : Option Vec := do
  let core := #[1.0, (r.age-60)/10, r.male, r.prior]
  let a := (r.apo-100)/25
  let b := core.push a
  let s := (r.sbp-125)/20
  let g := r.a1c-5.5
  let f := (r.bmi-27)/5
  let other := #[s, r.smoking, g, f]
  let full := b ++ other
  match m with
  | .basic => return core
  | .apo => return b
  | .pressure => return b.push s
  | .smoker => return b.push r.smoking
  | .metabolic => return b ++ #[g, f]
  | .contextOnly => return core ++ other
  | .context => return full
  | .interactions => return full ++ other.map (· * a)
  | .inflammation | .crpInteraction =>
    let c := Float.log (1 + (← r.crp))
    return if m == .inflammation then full.push c else full ++ #[c, c*a]
  | .resistance | .homaInteraction =>
    let h := Float.log (← r.homa)
    return if m == .resistance then full.push h else full ++ #[h, h*a]

structure Sample where
  p : Person
  event : Bool

structure Row where
  x : Vec
  y : Float
  w : Float
  deriving Inhabited

def rows (m : Model) (data : Array Sample) : Option (Array Row) :=
  data.mapM fun r => do
    return ⟨← features m r.p, if r.event then 1 else 0, r.p.weight⟩

def probability (beta x : Vec) : Float := Id.run do
  let mut z := 0.0
  for i in [:beta.size] do z := z + beta[i]! * x[i]!
  return 1 / (1 + Float.exp (-z))

/-- Solve a positive definite Newton system by Cholesky factorization. -/
def solve (matrix : Vec) (rhs : Vec) : Option Vec := do
  let n := rhs.size
  guard (matrix.size == n*n)
  let mut l := matrix
  let mut x := rhs
  for i in [:n] do
    for j in [:i+1] do
      let mut v := l[i*n+j]!
      for k in [:j] do v := v - l[i*n+k]! * l[j*n+k]!
      if i == j then
        guard (v > 0 && v.isFinite)
        l := l.set! (i*n+j) v.sqrt
      else
        l := l.set! (i*n+j) (v / l[j*n+j]!)
    let mut v := x[i]!
    for j in [:i] do v := v - l[i*n+j]! * x[j]!
    x := x.set! i (v / l[i*n+i]!)
  for k in [:n] do
    let i := n-1-k
    let mut v := x[i]!
    for j in [i+1:n] do v := v - l[j*n+i]! * x[j]!
    x := x.set! i (v / l[i*n+i]!)
  guard (x.all Float.isFinite)
  return x

/-- Logistic regression with fixed ridge penalty on slopes. The intercept is free.
    Normalize training weights to mean one. Fail closed on nonconvergence. -/
def fit (train : Array Row) (ridge : Float := 1) : Option Vec := do
  let n := (← train[0]?).x.size
  guard (n > 0 && ridge > 0 && ridge.isFinite)
  guard (train.all fun r => r.x.size == n && r.x[0]? == some 1 && r.w > 0 &&
    r.w.isFinite && r.x.all Float.isFinite && (r.y == 0 || r.y == 1))
  let w := train.foldl (fun t r => t + r.w) 0.0
  let pos := train.foldl (fun t r => t + r.w*r.y) 0.0
  guard (pos > 0 && w > pos && w.isFinite && train.any (·.y == 0))
  let scale := Float.ofNat train.size / w
  let mut b := (Array.replicate n 0.0).set! 0 (Float.log (pos/(w-pos)))
  for _ in [:50] do
    let mut grad := Array.replicate n 0.0
    let mut info := Array.replicate (n*n) 0.0
    for j in [1:n] do
      grad := grad.set! j (-ridge * b[j]!)
      info := info.set! (j*n+j) ridge
    for r in train do
      let p := probability b r.x
      let score := scale*r.w*(r.y-p)
      let curvature := scale*r.w*p*(1-p)
      for j in [:n] do
        grad := grad.modify j (· + score*r.x[j]!)
        let t := curvature*r.x[j]!
        for k in [:j+1] do
          info := info.modify (j*n+k) (· + t*r.x[k]!)
    let step ← solve info grad
    let size := step.foldl (fun t a => max t a.abs) 0.0
    for i in [:n] do b := b.modify i (· + step[i]! / max 1 size)
    if size < 0.00000001 then return b
  none

structure Score where
  p : Float
  event : Bool
  w : Float
  deriving Inhabited

/-- Weighted case-control concordance with half credit for ties. -/
def auc (scores : Array Score) : Option Float := do
  let a := scores.qsort (fun x y => x.p < y.p)
  let mut cases := 0.0
  let mut controls := 0.0
  let mut area := 0.0
  let mut pos := 0.0
  let mut neg := 0.0
  for i in [:a.size] do
    let r := a[i]!
    if r.event then pos := pos + r.w else neg := neg + r.w
    if i+1 == a.size || a[i+1]!.p != r.p then
      area := area + pos * (controls + neg/2)
      cases := cases + pos
      controls := controls + neg
      pos := 0
      neg := 0
  guard (cases > 0 && controls > 0)
  return area / (cases * controls)

def weighted (data : Array Sample) (values : Vec) : Float := Id.run do
  let mut total := 0.0
  let mut w := 0.0
  for h : i in [:data.size] do
    let wi := data[i].p.weight
    total := total + wi*values[i]!
    w := w + wi
  return total / w

/-- Conditional Taylor SE for a paired change in mean loss. The masked stratum
    labels are distinct across these cycles. Include zero-contribution PSUs. -/
def pairedSE (test : Array Sample) (diff : Vec) : Option Float := do
  guard (test.size == diff.size && !test.isEmpty)
  let avg := weighted test diff
  let w := test.foldl (fun s r => s+r.p.weight) 0.0
  let mut strata : Std.HashMap Nat Vec := {}
  for h : i in [:test.size] do
    let r := test[i].p
    let units := strata.getD r.stratum (Array.replicate r.units 0.0)
    guard (units.size == r.units && r.units > 1 && r.psu > 0 && r.psu ≤ r.units)
    let v := r.weight*(diff[i]! - avg)/w
    strata := strata.insert r.stratum (units.modify (r.psu-1) (· + v))
  let mut variance := 0.0
  for (_, u) in strata do
    let m := Float.ofNat u.size
    let center := u.sum / m
    variance := variance + m/(m-1) * u.foldl (fun s x => s+(x-center)*(x-center)) 0.0
  return variance.sqrt

/-- Descriptive concordance for comparable case-control pairs. Reuse controls
    across cases and report how many cases had at least one match. -/
structure Matched where
  cases : Nat
  pairs : Nat
  concordance : Option Float

def matched (test : Array Sample) (scores : Array Score) (gap : Float) : Matched := Id.run do
  let mut pairs := 0
  let mut cases := 0
  let mut total := 0.0
  let mut wins := 0.0
  if test.size != scores.size then return ⟨0,0,none⟩
  for h : i in [:test.size] do
    if !test[i].event then continue
    let a := test[i].p
    let before := pairs
    for hj : j in [:test.size] do
      if test[j].event then continue
      let b := test[j].p
      if a.male != b.male || a.prior != b.prior || (a.age-b.age).abs > 5 ||
          (a.apo-b.apo).abs > gap then continue
      let w := a.weight*b.weight
      let x := scores[i]!.p
      let y := scores[j]!.p
      pairs := pairs+1
      total := total+w
      wins := wins + (if x > y then w else if x == y then w/2 else 0)
    if pairs > before then cases := cases+1
  return ⟨cases,pairs,if total > 0 then some (wins/total) else none⟩

structure Metrics where
  predicted : Float
  brier : Float
  roc : Float
  losses : Vec
  exactApo : Matched
  closeApo : Matched

def evaluate (train test : Array Sample) (model : Model) (ridge : Float := 1) :
    Option Metrics := do
  let b ← fit (← rows model train) ridge
  let scores ← test.mapM fun r => do
    let p := probability b (← features model r.p)
    guard p.isFinite
    return Score.mk p r.event r.p.weight
  let roc ← auc scores
  let losses := scores.map fun r =>
    let d := if r.event then 1-r.p else r.p
    d*d
  return ⟨weighted test (scores.map (·.p)), weighted test losses, roc, losses,
    matched test scores 0, matched test scores 5⟩

end NutriForm.Validation.VascularRisk
