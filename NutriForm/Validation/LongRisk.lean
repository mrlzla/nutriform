module
public import NutriForm.Validation.InputTable
public import NutriForm.Paths
public import NutriForm.Validation.VascularRisk
public import NutriForm.Validation.CertifiedLogistic
public import NutriForm.CLI.VascularRisk

/-! Transport from NHANES III to later examination cohorts. Fixed-horizon
    mortality with competing deaths counted as non-events. -/
@[expose] public section
namespace NutriForm.Validation.LongRisk
open VascularRisk (Vec)

structure Diet where
  kcal : Float
  saturated : Float
  fiber : Float
  sodium : Float
  deriving Inhabited

structure Exam where
  year : Nat
  stratum : Nat
  psu : Nat
  units : Nat
  weight : Float
  age : Float
  male : Float
  smoker : Float
  diabetes : Float
  bmi : Float
  bp : Float
  cholesterol : Float
  hdl : Float
  a1c : Float
  months : Nat
  cause : Nat
  day : Diet
  weight2 : Float
  second : Diet
  deriving Inhabited

def event (months : Nat) (r : Exam) : Bool :=
  r.months ≤ months && (r.cause == 1 || r.cause == 5)

def header := "year\tstratum\tpsu\tunits\twt\tage\tmale\tsmoker\tdiabetes\tbmi\tbp\ttc\thdl\ta1c\tmonths\tcause\tkcal\tsaturated\tfiber\tsodium\twt2\tkcal2\tsaturated2\tfiber2\tsodium2"

def parse (line : String) : Option Exam := do
  let (a,b) := (line.splitOn "\t").splitAt 14
  let [y,h,p,n,w,t,m,s,d,f,v,c,l,g] := a | none
  let [u,z,k,x,r,j,q,k2,x2,r2,j2] := b | none
  let [year,stratum,psu,units,months,cause] ← [y,h,p,n,u,z].mapM CLI.VascularRisk.whole | none
  let [weight,age,male,smoker,diabetes,bmi,bp,chol,hdl,a1c] ←
    [w,t,m,s,d,f,v,c,l,g].mapM CLI.VascularRisk.numeric | none
  let [energy,sat,fiber,sodium,weight2,energy2,sat2,fiber2,sodium2] ←
    [k,x,r,j,q,k2,x2,r2,j2].mapM CLI.VascularRisk.numeric | none
  guard ([1988,2003,2005,2007,2009].contains year && age ≥ 30 && age < 80 &&
    stratum > 0 && units ≥ 2 && units ≤ 3 && psu > 0 && psu ≤ units && cause ≤ 10 &&
    [male,smoker,diabetes].all (fun x => x == 0 || x == 1) &&
    [weight,bmi,bp,chol,hdl,a1c,energy].all (· > 0) && (weight2 > 0) == (energy2 > 0) &&
    (year != 1988 || weight2 == 0))
  return ⟨year,stratum,psu,units,weight,age,male,smoker,diabetes,bmi,bp,chol,hdl,a1c,
    months,cause,⟨energy,sat,fiber,sodium⟩,weight2,⟨energy2,sat2,fiber2,sodium2⟩⟩

inductive Model where
  | basic | clinical | food | repeat
  deriving BEq

def features (r : Exam) (m : Model) : Vec := Id.run do
  let age := (r.age-55)/10
  let basic := #[1,age,age*age,r.male,r.smoker]
  if m == .basic then return basic
  let clinical := basic ++ #[r.diabetes,(r.bmi-27)/5,(r.bp-125)/20,
    (r.cholesterol-200)/40,(r.hdl-50)/15,r.a1c-5.5]
  if m == .clinical then return clinical
  let d := r.day
  let s := if m == .repeat then r.second else r.day
  let e := (d.kcal+s.kcal)/2
  return clinical ++ #[(e-2000)/1000,(d.saturated+s.saturated)*90/e,
    (d.fiber+s.fiber)*100/e,(d.sodium+s.sodium)/e]

abbrev Data := Array Exam

def fit (src : Data) (months : Nat) (m : Model) : Option Vec := do
  guard (m != .repeat && src.all fun r => r.year == 1988 && (r.cause > 0 || r.months ≥ months))
  let fit ← Logistic.fit (src.map fun p =>
    ⟨features p m, if event months p then 1 else 0,p.weight⟩) 10
  return fit.beta

def weight (r : Exam) (paired : Bool) := if paired then r.weight2 else r.weight

def average (data : Data) (paired : Bool) (x : Vec) : Float :=
  (data.zipWith (fun r y => weight r paired*y) x).sum / (data.map (weight · paired)).sum

def errorSE (data : Data) (paired : Bool) (loss : Vec) : Option Float := do
  let total := (data.map (weight · paired)).sum
  let avg := average data paired loss
  let mut clusters : Std.HashMap (Nat × Nat) Vec := {}
  for h : i in [:data.size] do
    let a := data[i]
    let key := (a.year,a.stratum)
    let u := clusters.getD key (Array.replicate a.units 0.0)
    guard (u.size == a.units)
    let x := weight a paired * (loss[i]! - avg) / total
    clusters := clusters.insert key (u.modify (a.psu-1) (· + x))
  let mut v := 0.0
  for (_,u) in clusters do
    let n := Float.ofNat u.size
    let mu := u.sum/n
    v := v + n/(n-1)*(u.map fun t => (t-mu)*(t-mu)).sum
  return v.sqrt

def adaptationFeatures (middle : Data) := middle.map (features · .clinical)

def adaptationLabels (middle : Data) (months : Nat) : Vec :=
  middle.map fun r => if event months r then 1 else 0

def adaptationWeights (middle : Data) : Vec := middle.map Exam.weight

def calibrationPanel (middle : Data) (months : Nat) : Bool :=
  !middle.isEmpty && middle.all fun r =>
    (r.year == 2003 || r.year == 2005) && (r.cause > 0 || r.months ≥ months)

/-- Only the intercept is re-estimated on the intermediate examination cycles. -/
def update (b : Vec) (middle : Data) (months : Nat) : Option Vec := do
  guard (calibrationPanel middle months)
  let xs := adaptationFeatures middle
  let rate := average middle false (adaptationLabels middle months)
  guard (0 < rate && rate < 1)
  let mut beta := b
  for _ in [:24] do
    let prob := xs.map (VascularRisk.probability beta)
    let err := rate - average middle false prob
    if err.abs < 0.000000001 then return beta
    let info := average middle false (prob.map (fun p => p*(1-p)))
    guard (info > 0)
    beta := beta.modify 0 (· + err/info)
  none

def slopesUnchanged (before after : Vec) : Prop :=
  before.size = after.size ∧ ∀ j : Fin after.size, 0 < j.val →
    before[j.val]?.map Float.toBits = after[j.val]?.map Float.toBits

instance {before after : Vec} : Decidable (slopesUnchanged before after) := by
  unfold slopesUnchanged
  infer_instance

abbrev Bracket := Rat × Rat

@[noinline] def completeBrackets {n : Nat} (cache : Vector (Option Bracket) n) : Bool :=
  decide (∀ i, (Regression.view cache i).isSome = true)

def weightedResidual {m n : Nat} (p : Regression.Problem m n) (w endpoint : Regression.Vec m) : Rat :=
  Logistic.sum (fun i => w i * (endpoint i - p.response i))

/-- Bound the absolute difference between the exact weighted mean sigmoid
and observed rate for the candidate's decoded Float coefficients and inputs. -/
def certifyCalibration (middle : Data) (months : Nat) (candidate : Vec) : Option Rat := do
  let xs := adaptationFeatures middle
  let labels := adaptationLabels middle months
  let weights := adaptationWeights middle
  let p ← Regression.readProblem xs labels candidate
  let w := Regression.view (Vector.ofFn fun i : Fin xs.size =>
    (Regression.entry weights i.val).getD 0)
  guard (Regression.represents weights w)
  guard (∀ i, 0 < w i)
  let total := Logistic.sum w
  guard (0 < total)
  let cache := Vector.ofFn fun i => Logistic.bracket (Regression.dot (p.design i) p.candidate)
  guard (completeBrackets cache)
  let atRow := fun i => (Regression.view cache i).getD (0,0)
  let lower := weightedResidual p w (fun i => (atRow i).1)
  let upper := weightedResidual p w (fun i => (atRow i).2)
  let error := max (-lower) upper / total
  guard (error ≤ Regression.tolerance)
  return error

structure CertifiedUpdate where
  beta : Vec
  error : Rat

def certifiedUpdate (b : Vec) (middle : Data) (months : Nat) : Option CertifiedUpdate := do
  let beta ← update b middle months
  guard (slopesUnchanged b beta)
  return ⟨beta, ← certifyCalibration middle months beta⟩

def compareModels (test : Data) (months : Nat) (pair : Bool)
    (label : String) (m0 m1 : Model) (b0 b1 : Vec) : Option String := do
  guard (!test.isEmpty && test.all fun p => p.year > 1988 &&
    (!pair || p.weight2 > 0) && (p.cause > 0 || p.months ≥ months))
  guard ((m0 != .repeat && m1 != .repeat) || pair)
  let avg := average test pair
  let y := test.map fun r => if event months r then 1.0 else 0.0
  let p0 := test.map fun r => VascularRisk.probability b0 (features r m0)
  let p1 := test.map fun r => VascularRisk.probability b1 (features r m1)
  let rank := fun (x : Vec) => VascularRisk.auc (test.zipWith
    (fun r p => ⟨p,event months r,weight r pair⟩) x)
  let loss := fun (p : Vec) => p.zipWith (fun u t => 1000*(t-u)*(t-u)) y
  let a := loss p0
  let b := loss p1
  let gain := a.zipWith (· - ·) b
  let description := s!"{months},{label},{test.size},{(test.filter (event months)).size}"
  return s!"{description},{100*avg y},{100*avg p0},{100*avg p1},{avg a},{avg b},{avg gain},{← errorSE test pair gain},{← rank p0},{← rank p1}"

def report (data : Data) : Option (List String) := do
  guard ([1988,2003,2005,2007,2009].all (fun y => data.any (·.year == y)))
  let train := data.filter (·.year == 1988)
  let recent := data.filter (·.year > 1988)
  let mut lines := ["training_n,months,comparison,test_n,events,observed_pct,reference_pct,model_pct,reference_brier1000,model_brier1000,gain1000,paired_se1000,reference_auc,model_auc"]
  for (months,last) in [(96,2009),(120,2007),(168,2003)] do
    let test := recent.filter (·.year ≤ last)
    let twice := test.filter (·.weight2 > 0)
    let basic ← fit train months .basic
    let clinical ← fit train months .clinical
    let food ← fit train months .food
    let mut scores := [← compareModels test months false "clinical-vs-basic" .basic .clinical basic clinical,
      ← compareModels test months false "diet-vs-clinical" .clinical .food clinical food,
      ← compareModels twice months true "two-vs-clinical" .clinical .repeat clinical food,
      ← compareModels twice months true "two-vs-one-recall" .food .repeat food food]
    if months ≤ 120 then
      let adapt ← certifiedUpdate clinical (recent.filter (·.year ≤ 2005)) months
      scores := scores ++ [← compareModels (test.filter (·.year > 2005)) months false
        "adjusted-vs-frozen" .clinical .clinical clinical adapt.beta]
    lines := lines ++ scores.map (fun x => s!"{train.size},{x}")
  return lines

def run : IO UInt32 := do
  let file ← NutriForm.Paths.data "build/longrisk/cohort.tsv"
  unless ← System.FilePath.pathExists file do
    IO.eprintln "Prepare the public surveys with python3 -B scripts/prepare_longrisk.py"
    return 2
  let some people ← InputTable.read file header parse "invalid survey cycle, participant weight or risk measurement" | return 2
  let some result := report people | do IO.eprintln s!"{file}: mortality transfer needs the 1988, 2003, 2005, 2007 and 2009 cycles with events and eligible follow-up at each horizon"; return 1
  for line in result do IO.println line
  return 0

end NutriForm.Validation.LongRisk
