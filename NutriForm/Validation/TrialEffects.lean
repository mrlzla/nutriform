module
public import NutriForm.Paths
public import NutriForm.Validation.MealHistory
public import NutriForm.Validation.StudyRegistry
meta import NutriForm.Validation.StudyRegistry

/-! Randomized diet contrasts. One assignment per person per trial.
    A complete-case estimate needs an additional missingness assumption. -/
@[expose] public section
namespace NutriForm.Validation.TrialEffects
open MealHistory (scalar mean)
open VascularRisk (Vec)

def markers := ["weight","fat","glucose","insulin","peptide","nefa","tg","hdl","leptin",
  "lpir","leucine","isoleucine","valine","liver","glycogen"]
def tissue := ["muscle_glut4","muscle_akt","muscle_pdk4","adipose_glut4","adipose_hsl","adipose_lpl"]
def outcomes := ["homa","bcaa"] ++ markers ++ tissue
def units := ["kg","kg","mg_dl","uU_ml","ng_ml","mmol_l","mg_dl","mg_dl","ng_ml",
  "points","umol_l","umol_l","umol_l","pct_points","mmol_kg"]
def unit (e : String) : String :=
  if e == "homa" then "index" else if e == "bcaa" then "umol_l"
  else if tissue.contains e then "log_fold" else units[markers.idxOf e]!

def header := String.intercalate "\t" (["study","person","arm","week","same_draw"] ++
  markers.flatMap (fun x => [x++"_before",x++"_after"]) ++ tissue)

structure Row where
  study : String
  person : Nat
  arm : String
  week : Nat
  sameDraw : Bool
  values : Array (Option Float)
  deriving Inhabited

structure Arm where
  study : String
  week : Nat
  arm : String
  people : Nat
  priorWeek : Nat
  deriving Inhabited

inductive Profile where
  | fasting | liverLipids | muscleAdipose | metabolic
  deriving BEq, Inhabited

def Profile.parse : String → Option Profile
  | "fasting" => some .fasting
  | "liver_lipids" => some .liverLipids
  | "muscle_adipose" => some .muscleAdipose
  | "metabolic" => some .metabolic
  | _ => none

structure Design where
  study : String
  week : Nat
  active : String
  control : String := "high"
  profiles : List Profile
  heterogeneity : Bool
  deriving Inhabited

def armRegistry : Except String (List Arm) := do
  let name := "trial-arms.tsv"
  let arms ← StudyRegistry.read name (include_str "../../data/curated/studies/trial-arms.tsv")
    ["study","week","arm","people","prior_week"] fun fields => do
      let [s,w,a,n,p] := fields | none
      let [w,n,p] ← [w,n,p].mapM String.toNat? | none
      guard (StudyRegistry.token s && StudyRegistry.token a && w > p && n ≥ 3)
      return ⟨s,w,a,n,p⟩
  unless StudyRegistry.unique arms (fun a => (a.study,a.week,a.arm)) do
    throw s!"{name}: duplicate study, week and arm"
  for a in arms do
    if a.priorWeek > 0 && !arms.any (fun prior => prior.study == a.study &&
        prior.arm == a.arm && prior.week == a.priorWeek && prior.people == a.people) then
      throw s!"{name}: {a.study} week {a.week} {a.arm} has no matching prior roster"
  return arms

def designRegistry : Except String (List (Design × String)) := do
  let name := "trial-contrasts.tsv"
  let arms ← armRegistry
  let found := fun s w a => arms.any (fun x => x.study == s && x.week == w && x.arm == a)
  let plans ← StudyRegistry.read name
    (include_str "../../data/curated/studies/trial-contrasts.tsv")
    ["study","week","active","control","family","profiles","heterogeneity"] fun fields => do
      let [s,w,a,c,f,panels,transfer] := fields | none
      let profiles ← (panels.splitOn "+").mapM Profile.parse
      let eligible ← StudyRegistry.flag transfer
      guard (!profiles.isEmpty && StudyRegistry.unique profiles id && (!eligible || f == "primary"))
      let w ← w.toNat?
      guard (a != c && ["primary","secondary"].contains f && found s w a && found s w c)
      return (⟨s,w,a,c,profiles,eligible⟩,f)
  unless StudyRegistry.unique plans (fun (d,_) =>
      (d.study,d.week,if d.active < d.control then (d.active,d.control) else (d.control,d.active))) do
    throw s!"{name}: repeated contrast"
  unless ["primary","secondary"].all (fun f => plans.any (fun p => p.2 == f)) &&
      arms.all (fun a => plans.any (fun (d,_) => d.study == a.study && d.week == a.week &&
        (d.active == a.arm || d.control == a.arm))) do
    throw s!"{name}: missing contrast family or registered arm"
  let transfer := plans.filter (fun (d,_) => d.heterogeneity)
  unless transfer.length == 2 && StudyRegistry.unique transfer (fun (d,_) => d.study) do
    throw s!"{name}: expected two different primary studies for heterogeneity transfer"
  return plans

#guard armRegistry.isOk
#guard designRegistry.isOk

def registeredArms := armRegistry.toOption.getD []

def primary : List Design := (designRegistry.toOption.getD []).filterMap
  fun (d,f) => if f == "primary" then some d else none

def secondary : List Design := (designRegistry.toOption.getD []).filterMap
  fun (d,f) => if f == "secondary" then some d else none

def parse (line : String) : Option Row := do
  let s :: n :: a :: t :: same :: xs := line.splitOn "\t" | none
  let id ← n.toNat?
  let w ← t.toNat?
  guard (id > 0 && ["0","1"].contains same && xs.length == 2*markers.length+tissue.length)
  guard (registeredArms.any fun arm => arm.study == s && arm.week == w && arm.arm == a)
  let v ← xs.toArray.mapM fun x => if x == "NA" then some none else some <$> scalar x
  guard (v.all fun z => z.all (· ≥ 0))
  return ⟨s,id,a,w,same == "1",v⟩

def Row.measure (r : Row) (name : String) (post : Bool) : Option Float := do
  let j := if post then 1 else 0
  let field := fun (i : Nat) => r.values[2*i+j]!
  if name == "homa" then
    guard (!post || r.sameDraw)
    return (← field 2)*(← field 3)/405
  if name == "bcaa" then return (← field 10)+(← field 11)+(← field 12)
  if tissue.contains name then
    if !post then return 0
    let x ← r.values[2*markers.length + tissue.idxOf name]!
    guard (x > 0)
    return Float.log x
  guard (markers.contains name)
  field (markers.idxOf name)

def Design.rows (d : Design) (data : Array Row) :=
  data.filter fun r => r.study == d.study && r.week == d.week &&
    (r.arm == d.active || r.arm == d.control)

def validate (data : Array Row) : Except String Unit := do
  let arms ← armRegistry
  let mut seen : Std.HashMap (String × Nat × Nat) String := {}
  for r in data do
    let key := (r.study,r.week,r.person)
    if seen.contains key then
      throw s!"{r.study} week {r.week} participant {r.person}: duplicate trial record"
    unless arms.any (fun a => a.study == r.study && a.week == r.week && a.arm == r.arm) do
      throw s!"{r.study} week {r.week}: unregistered trial arm {r.arm}"
    seen := seen.insert key r.arm
  for a in arms do
    let group := data.filter fun r => r.study == a.study && r.week == a.week && r.arm == a.arm
    unless group.size == a.people do
      throw s!"{a.study} week {a.week} {a.arm}: expected {a.people} people, found {group.size}"
    if a.priorWeek > 0 then
      for r in group do
        unless seen[(r.study,a.priorWeek,r.person)]? == some r.arm do
          throw s!"{r.study} week {r.week} participant {r.person}: missing matching assignment at week {a.priorWeek}"

def valid (data : Array Row) : Bool := (validate data).isOk

def load : IO (Option (Array Row)) := do
  let path ← NutriForm.Paths.data "build/causal/panel.tsv"
  unless ← System.FilePath.pathExists path do
    IO.eprintln s!"{path}: missing trial panel. Run scripts/prepare_causal_panel.py"
    return none
  let lines ← IO.FS.lines path
  unless lines[0]? == some header do
    IO.eprintln s!"{path}:1: expected TSV columns {header}"
    return none
  let mut data := #[]
  for i in [1:lines.size] do
    let some r := parse lines[i]! | do
      IO.eprintln s!"{path}:{i + 1}: invalid trial record. Check study, week, arm, identifier and measurements."
      return none
    data := data.push r
  match validate data with
  | .error msg => IO.eprintln s!"{path}: {msg}"; return none
  | .ok () => return some data

structure Observation where
  active : Bool
  x : Float
  y : Float
  deriving Inhabited

abbrev Sample := Array Observation

def paired (d : Design) (e : String) (rows : Array Row) : Sample :=
  (d.rows rows).filterMap fun r => do
    return ⟨r.arm == d.active, ← r.measure e false, ← r.measure e true⟩

def arm (xs : Sample) (t : Bool) := xs.filter (·.active == t)

def avg (xs : Sample) (f : Observation → Float) := mean (xs.map f)
def pre (xs : Sample) := avg xs Observation.x
def post (xs : Sample) := avg xs Observation.y
def delta (xs : Sample) := post xs - pre xs

def ss (xs : Sample) :=
  let center := pre xs
  (xs.map fun r => (r.x-center)*(r.x-center)).sum

def cross (xs : Sample) :=
  let a := pre xs
  let b := post xs
  (xs.map fun r => (r.x-a)*(r.y-b)).sum

structure Estimate where
  active : Sample
  control : Sample
  slope : Float
  adjusted : Float
  deriving Inhabited

/-- Common within-arm baseline slope. For reported tissue log-fold
    outcomes, the baseline is already removed and the fitted slope is zero. -/
def estimate (rows : Sample) : Option Estimate := do
  let a := arm rows true
  let c := arm rows false
  guard (a.size ≥ 2 && c.size ≥ 2)
  let denom := ss a + ss c
  let b := if denom > 1e-12 then (cross a+cross c)/denom else 0
  let theta := post a - post c - b*(pre a-pre c)
  guard (theta.isFinite && b.isFinite)
  return ⟨a,c,b,theta⟩

abbrev jackVar := NutriForm.Statistics.jackknifeVariance

def stratifiedVariance (obs : Sample) (f : Sample → Option Float) : Option Float := do
  let mut total := 0.0
  for t in [true,false] do
    let mut values := #[]
    for i in [:obs.size] do
      if obs[i]!.active == t then values := values.push (← f (obs.eraseIdx! i))
    guard (values.size ≥ 3)
    total := total + jackVar values
  return total

def se2 (xs : Vec) : Float :=
  let n := Float.ofNat xs.size
  let m := mean xs
  (xs.map fun v => (v-m)*(v-m)).sum/(n*(n-1))

def effectHeader := "study,week,active,control,outcome,unit,roster_active,roster_control,n_active,n_control,before_active,before_control,after_active,after_control,post_difference,change_difference,change_se,adjusted,adjusted_se,baseline_slope,missing_delta_to_null"

def describe (d : Design) (e : String) (rows : Array Row) (obs : Sample) : Option String := do
  let fit ← estimate obs
  let a := fit.active
  let c := fit.control
  let n := (d.rows rows).countP (·.arm == d.active)
  let m := (d.rows rows).size - n
  let variance ← stratifiedVariance obs fun xs => (estimate xs).map (·.adjusted)
  let changes := fun (g : Sample) => g.map (fun v => v.y-v.x)
  let se := (se2 (changes a) + se2 (changes c)).sqrt
  let gap := delta a - delta c
  let missing := (n-a.size).toFloat/n.toFloat + (m-c.size).toFloat/m.toFloat
  let tipping := if missing > 0 then toString (gap.abs / missing) else "NA"
  let key := s!"{d.study},{d.week},{d.active},{d.control},{e},{unit e},{n},{m},{a.size},{c.size}"
  let arms := s!"{pre a},{pre c},{post a},{post c},{post a-post c}"
  return s!"{key},{arms},{gap},{se},{fit.adjusted},{variance.sqrt},{fit.slope},{tipping}"

def checkedReport (data : Array Row) : Except String (Array String) := do
  let mut out := #[effectHeader]
  for d in primary ++ secondary do
    for e in outcomes do
      let sample := paired d e data
      if sample.isEmpty then continue
      let some result := describe d e data sample
        | throw s!"{d.study} week {d.week}, {d.active} vs {d.control}, {e}: adjusted fit or within-arm jackknife failed (active={ (arm sample true).size }, control={ (arm sample false).size })"
      out := out.push result
  return out

def report (data : Array Row) : Option (Array String) := (checkedReport data).toOption

def run : IO UInt32 := do
  let some data ← load | return 2
  match checkedReport data with
  | .error msg => IO.eprintln msg; return 1
  | .ok scores =>
    for s in scores do IO.println s
    return 0

end NutriForm.Validation.TrialEffects
