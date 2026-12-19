module
public import NutriForm.Validation.FollowupData
public import NutriForm.Insulin.Exposure
public import NutriForm.Validation.Calibration

/-! Participant-level prospective prediction on two open longitudinal cohorts.
Use the same fasting/30/120 min grid in both cohorts for the primary test.
The primary outcome is a fasting resistance surrogate on a study-relative scale. -/
@[expose] public section
namespace NutriForm.Validation.Longitudinal
open FollowupData Insulin.Exposure
open Interactions (dot leastSquares)

inductive Endpoint where
  | resistance | glucose120 | diabetesRange
  deriving Repr, DecidableEq

def Endpoint.label : Endpoint → String
  | .resistance => "relative fasting resistance"
  | .glucose120 => "follow-up 2h glucose"
  | .diabetesRange => "2h diabetes-range flag"

def eligible (p : Panel) := p.fasting < 1260 && p.late < 2000

def series (p : Panel) (dense : Bool) : Option (List Sample) := do
  let g := fun (x : Nat) => (x : Rat)/10
  if dense then
    let [a,b,c] := p.extra | none
    return [⟨0,g p.fasting⟩,⟨15,g a⟩,⟨30,g p.early⟩,⟨60,g b⟩,⟨90,g c⟩,⟨120,g p.late⟩]
  return [⟨0,g p.fasting⟩,⟨30,g p.early⟩,⟨120,g p.late⟩]

structure Row where
  fasting : Rat
  exposure : Rat -- time-weighted mean over two hours = total area / 120
  rise : Rat
  prior : Rat
  outcome : Rat
  deriving Repr

/-- The fasting product is proportional to HOMA1-IR. Each cohort uses its
own baseline average so multiplicative assay scales cancel. No follow-up
values enter the scale. Both visits must use the same insulin scale. -/
def cohort (endpoint : Endpoint) (panels : List Panel) (dense := false) : Option (List Row) := do
  let ps := panels.filter fun p => eligible p &&
    (endpoint != .resistance || (p.insulin.isSome && p.afterInsulin.isSome))
  guard (!ps.isEmpty)
  let scale ← if endpoint == .resistance then do
      let raw ← ps.mapM fun p => do
        let i ← p.insulin
        guard (i > 0 && p.fasting > 0)
        pure (p.fasting*i : Nat)
      pure ((raw.sum : Rat)/ps.length)
    else pure 1
  ps.mapM fun p => do
    let x ← analyze (← series p dense) 0
    let (a,y) ← match endpoint with
      | .resistance => do
        let before ← p.insulin
        let after ← p.afterInsulin
        guard (0 < after && 0 < p.afterFasting)
        pure (((p.fasting*before : Nat) : Rat)/scale, ((p.afterFasting*after : Nat) : Rat)/scale)
      | .glucose120 => pure (0,(p.afterLate : Rat)/10)
      | .diabetesRange => pure (0,if p.afterLate ≥ 2000 then 1 else 0)
    return ⟨x.baseline,x.total/120,x.rise,a,y⟩

/-- The same covariates appear in both members of each pair. A rise unit
corresponds to 10 mg/dL. Fasting is always included, so replacing rise with
absolute peak, or total with signed incremental area, preserves linear span. -/
def design (endpoint : Endpoint) (quadratic spike : Bool) (x : Row) : List Rat :=
  let avg := (x.exposure-120)/10
  [1,(x.fasting-90)/10,avg] ++ (if endpoint == .resistance then [x.prior] else []) ++
    (if quadratic then [avg^2] else []) ++ (if spike then [x.rise/10] else [])

structure Fit where
  endpoint : Endpoint
  quadratic : Bool
  spike : Bool
  coeff : List Rat
  inverse : List (List Rat)
  deriving Repr

def fit (endpoint : Endpoint) (quadratic spike : Bool) (train : List Row) : Option Fit := do
  let xs := train.map (design endpoint quadratic spike)
  let coeff ← leastSquares xs (train.map (·.outcome))
  let ids := List.range coeff.length
  let cols := ids.map fun j => xs.map (·[j]!)
  let gram := cols.map fun v => cols.map (dot v)
  -- Solve G b = eⱼ over rationals. A singular design fails closed.
  let inv ← ids.mapM fun j => leastSquares gram (ids.map fun k => if j == k then 1 else 0)
  return ⟨endpoint,quadratic,spike,coeff,inv⟩

def Fit.features (m : Fit) := design m.endpoint m.quadratic m.spike

def Fit.bound (m : Fit) (p : Rat) :=
  if m.endpoint == .diabetesRange then min 1 (max 0 p) else p

def Fit.predict (m : Fit) (x : Row) := m.bound (dot (m.features x) m.coeff)

/-- Leave-one-out residual before bounding the event probability.
The last component is the peak coefficient's HC3 variance contribution
when the augmented model is in use. -/
def Fit.diagnostic (m : Fit) (r : Row) : Option (Rat × Rat) := do
  let x := m.features r
  let w := m.inverse.map (dot x)
  let h := dot w x
  guard (0 ≤ h ∧ h < 1)
  let deleted := (r.outcome-dot x m.coeff)/(1-h)
  let wLast ← w.getLast?
  return (m.bound (r.outcome-deleted)-r.outcome, (deleted*wLast)^2)

def loss (e : Endpoint) (error : Rat) : Rat :=
  if e == .diabetesRange then error^2 else error.abs

def mean (xs : List Rat) := xs.sum / xs.length

/-- Limit denominator growth only when summing diagnostics across deletions. -/
def grid (x : Rat) := ((x*1000000000000+1/2).floor : Rat)/1000000000000

structure Result where
  endpoint : Endpoint
  quadratic : Bool
  dense : Bool
  training : Nat
  testing : Nat
  internal : Rat × Rat
  external : Rat × Rat
  slope : Rat
  hc3 : Rat
  pairedSE : Rat
  meanForecastLoss : Rat
  events : Option (Nat × Nat)
  wins : Nat
  minGain : Rat
  maxGain : Rat
  deriving Repr

def compare (endpoint : Endpoint) (quadratic := false) (dense := false) : Option Result := do
  let train ← cohort endpoint transplant
  let test ← cohort endpoint walking dense
  guard (test.length > 1)
  let a ← fit endpoint quadratic false train
  let b ← fit endpoint quadratic true train
  let diagA ← train.mapM a.diagnostic
  let diagB ← train.mapM b.diagnostic
  let score := fun (ds : List (Rat × Rat)) => mean (ds.map fun d => grid (loss endpoint d.1))
  let losses := fun (m : Fit) => test.map fun r => loss endpoint (m.predict r-r.outcome)
  let ea := losses a
  let eb := losses b
  let gains := List.zipWith (· - ·) ea eb
  let n : Rat := gains.length
  let avg := mean gains
  let variance := (gains.map fun x => (x-avg)^2).sum / (n*(n-1))
  let total := gains.sum
  let omitted := gains.map fun g => (total-g)/(n-1)
  let h ← omitted.head?
  let constant := mean (train.map (·.outcome))
  let count := fun (rs : List Row) => (rs.filter (·.outcome == 1)).length
  return {endpoint,quadratic,dense,training := train.length, testing := test.length
          internal := (score diagA,score diagB), external := (mean ea,mean eb)
          slope := ← b.coeff.getLast?
          hc3 := Calibration.Estimate.se ⟨0,(diagB.map fun v => grid v.2).sum⟩
          pairedSE := Calibration.Estimate.se ⟨0,variance⟩
          meanForecastLoss := mean (test.map fun r => loss endpoint (constant-r.outcome))
          events := if endpoint == .diabetesRange then some (count train,count test) else none
          wins := (gains.filter (0 < ·)).length
          minGain := omitted.foldl min h, maxGain := omitted.foldl max h}

def checks (_ : Unit) : Option (List Result) := do
  return [← compare .resistance,← compare .resistance true,
    ← compare .resistance false true,← compare .glucose120,← compare .diabetesRange]

end NutriForm.Validation.Longitudinal
