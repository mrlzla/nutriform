module
public import NutriForm.Paths
public import NutriForm.Validation.MealHistory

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

def parse (line : String) : Option Row := do
  let s :: n :: a :: t :: same :: xs := line.splitOn "\t" | none
  let id ← n.toNat?
  let w ← t.toNat?
  guard (id > 0 && ["0","1"].contains same && xs.length == 2*markers.length+tissue.length)
  guard ((s == "Hall" && w == 2 && ["low","high"].contains a) ||
    (s == "Bath" && (w == 4 || w == 12) && ["low","high","sugar"].contains a) ||
    (s == "Framingham" && w == 20 && ["low","moderate","high"].contains a))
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

structure Design where
  study : String
  week : Nat
  active : String
  control : String := "high"
  deriving Inhabited

def primary : List Design := [⟨"Hall",2,"low","high"⟩,⟨"Bath",4,"low","high"⟩,
  ⟨"Framingham",20,"low","high"⟩]

def secondary : List Design := [⟨"Bath",12,"low","high"⟩,⟨"Bath",4,"sugar","high"⟩,
  ⟨"Bath",12,"sugar","high"⟩,⟨"Framingham",20,"moderate","high"⟩]

def Design.rows (d : Design) (data : Array Row) :=
  data.filter fun r => r.study == d.study && r.week == d.week &&
    (r.arm == d.active || r.arm == d.control)

def valid (data : Array Row) : Bool := Id.run do
  if data.size != 300 || (data.map fun r => (r.study,r.week,r.person)).toList.eraseDups.length != data.size then return false
  for (s,w,a,n) in [("Hall",2,"low",10),("Hall",2,"high",6),("Bath",4,"low",22),
      ("Bath",4,"high",20),("Bath",4,"sugar",18),("Framingham",20,"low",57),
      ("Framingham",20,"moderate",53),("Framingham",20,"high",54)] do
    if (data.filter fun r => r.study == s && r.week == w && r.arm == a).size != n then return false
  for r in data.filter (fun r => r.study == "Bath" && r.week == 4) do
    unless data.any (fun y => y.study == r.study && y.week == 12 && y.person == r.person && y.arm == r.arm) do
      return false
  return true

def load : IO (Option (Array Row)) := do
  let path ← NutriForm.Paths.data "build/causal/panel.tsv"
  unless ← System.FilePath.pathExists path do
    IO.eprintln "Prepare the released trial records with scripts/prepare_causal_panel.py"
    return none
  let h :: lines := (← IO.FS.readFile path).trimAscii.toString.splitOn "\n" | return none
  unless h == header do return none
  return do
    let data ← lines.toArray.mapM parse
    guard (valid data)
    return data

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

def jackVar (v : Vec) : Float :=
  let m := mean v
  let n := Float.ofNat v.size
  (v.map fun a => (a-m)*(a-m)).sum * (n-1)/n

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

def report (data : Array Row) : Option (Array String) := do
  let mut out := #[effectHeader]
  for d in primary ++ secondary do
    for e in outcomes do
      let sample := paired d e data
      if sample.isEmpty then continue
      out := out.push (← describe d e data sample)
  return out

def run : IO UInt32 := do
  let some data ← load | return 2
  let some scores := report data | return 1
  for s in scores do IO.println s
  return 0

end NutriForm.Validation.TrialEffects
