module
public import NutriForm.Validation.VascularRisk
public import NutriForm.Numbers

@[expose] public section
namespace CLI.VascularRisk
open NutriForm.Validation.VascularRisk

def header := "year\tstratum\tpsu\tunits\tweight\tage\tsex\tapob\tsbp\tsmoking\ta1c\tbmi\tprior\tmonths\tcause\tcrp\tglucose\tinsulin"

def numeric (s : String) : Option Float := do
  let r ← parseRat s
  let v := Float.ofInt r.num / Float.ofNat r.den
  guard (v.isFinite && v ≥ 0)
  return v

def whole (s : String) : Option Nat := do
  let r ← parseRat s
  guard (r.den == 1 && r.num ≥ 0)
  return r.num.toNat

def optionalNumber (s : String) : Option (Option Float) :=
  if s == "NA" then some none else some <$> numeric s

def parse (line : String) : Option Followup := do
  let [y,h,j,k,w,t,s,a,b,c,g,f,d,m,z,r,u,v] := line.splitOn "\t" | none
  let [year,stratum,psu,units,age,sex,smoke,prior,months,cause] ←
    [y,h,j,k,t,s,c,d,m,z].mapM whole | none
  let [weight,apo,sbp,a1c,bmi] ← [w,a,b,g,f].mapM numeric | none
  guard ([2007,2009,2011,2013].contains year && age ≥ 40 && age < 80 &&
    (sex == 1 || sex == 2) && smoke ≤ 1 && prior ≤ 1 && cause ≤ 10 &&
    stratum > 0 && units ≥ 2 && units ≤ 3 && psu > 0 && psu ≤ units &&
    [weight,apo,sbp,a1c,bmi].all (· > 0))
  let crp ← optionalNumber r
  let glucose ← optionalNumber u
  let insulin ← optionalNumber v
  guard (glucose.isSome == insulin.isSome)
  let homa := glucose.bind fun x => insulin.map fun i => x*i/405
  guard (homa.all fun x => x.isFinite && x > 0)
  return ⟨⟨year,stratum,psu,units,weight,Float.ofNat age,if sex == 1 then 1 else 0,
    apo,sbp,Float.ofNat smoke,a1c,bmi,Float.ofNat prior,crp,homa⟩,months,cause⟩

inductive Panel where
  | standard | crp | lowCRP | fasting
  deriving BEq

structure Experiment where
  name : String
  months : Nat := 60
  allCause : Bool := false
  panel : Panel := .standard
  ridge : Float := 1
  unitWeights : Bool := false
  testYear : Option Nat := none

def experiments : List Experiment := [
  {name := "heart"},
  {name := "heart58", months := 58},
  {name := "unweighted", unitWeights := true},
  {name := "ridge10", ridge := 10},
  {name := "test2011", testYear := some 2011},
  {name := "test2013", testYear := some 2013},
  {name := "allCause", allCause := true},
  {name := "crp", panel := .crp, months := 96},
  {name := "crpLe10", panel := .lowCRP, months := 96},
  {name := "homa", panel := .fasting, months := 96}
]

def split (e : Experiment) (data : Array Followup) : Array Sample × Array Sample := Id.run do
  let mut train := #[]
  let mut test := #[]
  for r in data do
    let some event := r.label e.months e.allCause | continue
    let p := if e.unitWeights then {r.person with weight := 1} else r.person
    match e.panel with
    | .standard => pure ()
    | .crp => if p.crp.isNone then continue
    | .lowCRP => if p.crp.isNone || p.crp.getD 0 > 10 then continue
    | .fasting => if p.homa.isNone then continue
    if e.panel != .standard && p.year > 2009 then continue
    let boundary := if e.panel == .standard then 2011 else 2009
    if p.year < boundary then train := train.push (Sample.mk p event)
    else if e.testYear.all (· == p.year) then test := test.push (Sample.mk p event)
  return (train,test)

def models (panel : Panel) : List (Model × Model) :=
  match panel with
  | .standard => [(.basic,.basic), (.apo,.basic), (.pressure,.apo), (.smoker,.apo),
      (.metabolic,.apo), (.contextOnly,.basic), (.context,.apo), (.context,.contextOnly),
      (.interactions,.context)]
  | .crp | .lowCRP => [(.context,.context),(.inflammation,.context),(.crpInteraction,.inflammation)]
  | .fasting => [(.context,.context),(.resistance,.context),(.homaInteraction,.resistance)]

def name (m : Model) : String := (reprStr m).splitOn "." |>.getLastD ""

def matchSummary (v : Matched) : String :=
  s!"{v.cases},{v.pairs}," ++ ((v.concordance.map toString).getD "NA")

def report (data : Array Followup) (e : Experiment) : Option (Array String) := do
  let (train,test) := split e data
  let count := fun (d : Array Sample) => (d.filter (·.event)).size
  let mut out := #[]
  let mut cache : List (Model × Metrics) := []
  for (m,base) in models e.panel do
    let result ← match cache.lookup m with
      | some found => some found
      | none => evaluate train test m e.ridge
    cache := (m,result) :: cache
    let ref ← cache.lookup base
    let diff := ref.losses.zipWith (· - ·) result.losses
    let se ← pairedSE test diff
    let obs := weighted test (test.map fun r => if r.event then 1 else 0)
    out := out.push (s!"{e.name},{e.months},{train.size},{count train},{test.size},{count test}," ++
      s!"{name m},{name base},{100*obs},{100*result.predicted},{result.roc}," ++
      s!"{1000*result.brier},{1000*(ref.brier-result.brier)},{1000*se}," ++
      matchSummary result.exactApo ++ "," ++ matchSummary result.closeApo)
  return out

def run (path : String) : IO UInt32 := do
  unless ← System.FilePath.pathExists path do
    IO.eprintln s!"{path}: missing NHANES cohort. Run python3 scripts/prepare_vascular_cohorts.py."
    return 2
  let lines := (← IO.FS.readFile path).trimAscii.toString.splitOn "\n"
  unless lines.head? == some header do
    IO.eprintln s!"{path}:1: unexpected vascular cohort columns"
    return 2
  let mut data := #[]
  for line in lines.drop 1 do
    let some row := parse line | do
      IO.eprintln s!"{path}:{data.size+2}: invalid vascular cohort record"
      return 2
    data := data.push row
  let mut output := #[]
  for e in experiments do
    let some lines := report data e | do
      IO.eprintln s!"{path}: cannot estimate {e.name}. Check training and test event coverage and model convergence."
      return 2
    output := output ++ lines
  IO.println "experiment,months,n_train,events_train,n_test,events_test,model,reference,observed_pct,predicted_pct,auc,brier_x1000,gain_x1000,conditional_se_x1000,exact_cases,exact_pairs,exact_concordance,close_cases,close_pairs,close_concordance"
  for line in output do IO.println line
  return 0

end CLI.VascularRisk
