module
public import NutriForm.Paths
public import NutriForm.Validation.MealHistory

/-! Fit suppression against infused dose, separately from the disposal model
    conditioned on measured insulin concentration in the Oxford clamp. -/
@[expose] public section
namespace NutriForm.Validation.TracerIR
open MealHistory (scalar mean)
open VascularRisk (Vec)

structure Stage where
  study : String
  person : Nat
  dose : Nat
  suppression : Float
  deriving Inhabited

def studies := ["Oxford","Aging","Cold","Lee"]

def parse (line : String) : Option Stage := do
  let [s,n,d,y] := line.splitOn "\t" | none
  let id ← n.toNat?
  let dose ← d.toNat?
  guard (id > 0 && studies.contains s && (match s with
    | "Oxford" => dose == 10 || dose == 50
    | "Cold" => dose == 10
    | _ => dose == 40))
  return ⟨s,id,dose,← scalar y⟩

def se (v : Vec) : Float :=
  let avg := mean v
  let n := Float.ofNat v.size
  ((v.map fun x => (x-avg)*(x-avg)).sum/(n*(n-1))).sqrt

/-- All Oxford participants have the same pair of stages. Each of the other
    studies has one stage per person. Preserve these multiplicities. -/
def valid (rows : Array Stage) : Bool := Id.run do
  for (s,n,k) in [("Oxford",24,2),("Aging",50,1),("Cold",9,1),("Lee",4,1)] do
    let subset := rows.filter (·.study == s)
    if subset.size != n*k then return false
    for i in [:n] do
      let g := subset.filter (·.person == i+1)
      if (g.map (·.dose)).toList.eraseDups.length != k then return false
  return rows.size == 111

inductive Rule where
  | constant | linear | hyperbolic
  deriving BEq, Inhabited

def Rule.label : Rule → String
  | .constant => "source_mean"
  | .linear => "linear_capped"
  | .hyperbolic => "hyperbolic"

/-- Parameter k is an infusion dose (mU per square metre per minute),
    distinct from a plasma insulin K50. -/
def Rule.predict (r : Rule) (k d : Float) : Float :=
  match r with
  | .constant => k
  | .linear => min 100 (50*d/k)
  | .hyperbolic => 100*d/(k+d)

def fit (src : Array Stage) (excluded : String) (rule : Rule) : Option Float := do
  guard (!src.isEmpty && src.all (·.study != excluded))
  let groups := studies.filterMap fun name =>
    let g := src.filter (·.study == name)
    if g.isEmpty then none else some g
  guard (!groups.isEmpty)
  if rule == .constant then
    return mean (groups.toArray.map fun g => mean (g.map (·.suppression)))
  let mut best := 0.0
  let mut minLoss := 1.0e30
  for j in [1:1001] do
    let k := Float.ofNat j/10
    let mut loss := 0.0
    for g in groups do
      let mut sum := 0.0
      for a in g do
        let e := rule.predict k (Float.ofNat a.dose) - a.suppression
        sum := sum + e*e
      loss := loss + sum/Float.ofNat g.size
    if loss < minLoss then
      best := k
      minLoss := loss
  return best

def report (data : Array Stage) : Option (Array String) := do
  guard (valid data)
  let mut out := #["test,people,stages,model,parameter,drop_study_min,drop_study_max,observed_mean,predicted_mean,mae_pp,bias_pp,gain_vs_mean_pp,paired_se,dose_group_mae,gain_vs_dose_group,dose_group_gain_se"]
  for held in studies do
    let src := data.filter (·.study != held)
    let test := data.filter (·.study == held)
    let base ← fit src held .constant
    -- Stronger comparator uses the source response at low (10) or high
    -- (40 or 50) dose. A test study never supplies its own reference.
    let low ← fit (src.filter (·.dose == 10)) held .constant
    let high ← fit (src.filter (·.dose != 10)) held .constant
    let matched := fun (a : Stage) => ((if a.dose == 10 then low else high)-a.suppression).abs
    let people := (test.map (·.person)).toList.eraseDups
    for rule in [Rule.constant,.linear,.hyperbolic] do
      let k ← fit src held rule
      let sensitivity ← (studies.filter (· != held)).mapM fun other =>
        fit (src.filter (·.study != other)) held rule
      let forecast := fun (a : Stage) => rule.predict k (Float.ofNat a.dose)
      let error := fun a => forecast a - a.suppression
      let gains := people.toArray.map fun id =>
        mean ((test.filter (·.person == id)).map fun a => (base-a.suppression).abs - (error a).abs)
      let byDose := people.toArray.map fun id =>
        mean ((test.filter (·.person == id)).map fun a => matched a - (error a).abs)
      let key := s!"{held},{people.length},{test.size},{rule.label},{k},{← sensitivity.min?},{← sensitivity.max?}"
      let summary := s!"{mean (test.map (·.suppression))},{mean (test.map forecast)},{mean (test.map fun a => (error a).abs)}"
      out := out.push s!"{key},{summary},{mean (test.map error)},{mean gains},{se gains},{mean (test.map matched)},{mean byDose},{se byDose}"
  return out

structure Session where
  level : Vec
  rd : Vec
  deriving Inhabited

structure Pair where
  id : Nat
  group : String
  day : Session
  night : Session
  deriving Inhabited

def pair (line : String) : Option Pair := do
  let n :: group :: fields := line.splitOn "\t" | none
  let v ← fields.toArray.mapM scalar
  guard (v.size == 12 && v.all (· > 0) && ["MASLD","control"].contains group)
  let triple := fun (j : Nat) => #[v[j]!,v[j+2]!,v[j+4]!]
  return ⟨← n.toNat?,group,⟨triple 0,triple 6⟩,⟨triple 1,triple 7⟩⟩

structure Parameters where
  k : Float
  basal : Float
  reserve : Float
  loss : Float
  deriving Inhabited

def activation (k i : Float) := i*i/(i*i + k*k)

def Parameters.expected (p : Parameters) (i : Float) := p.basal + p.reserve * activation p.k i

/-- Profile the nonnegative intercept and reserve exactly for each candidate
    K. If an unconstrained fit is infeasible the optimum is on an axis. -/
def conditional (day : Session) (k : Float) : Parameters := Id.run do
  let x := day.level.map (activation k)
  let y := day.rd
  let xx := (x.zipWith (· * ·) x).sum
  let xy := (x.zipWith (· * ·) y).sum
  let denom := 3*xx - x.sum*x.sum
  let build := fun b h =>
    let es := x.zipWith (fun a z => b + h*a - z) y
    Parameters.mk k b h (es.zipWith (· * ·) es).sum
  let flat := build (mean y) 0.0
  if denom ≤ 1e-12 then return flat
  let slope := (3*xy - x.sum*y.sum)/denom
  if slope ≤ 0 then return flat
  let basal := mean y - slope * mean x
  if basal ≥ 0 then return build basal slope
  return build 0 (xy/xx)

/-- Fit day only. The plasma scale is pmol/L. The endpoints of the search
    bracket indicate poorly resolved responses rather than precise values. -/
def profile (day : Session) : Parameters := Id.run do
  let mut best := conditional day 10
  for i in [3:401] do
    let p := conditional day (Float.ofNat i * 5)
    if p.loss < best.loss then best := p
  return best

def nightReport (data : Array Pair) : Option (Array String) := do
  guard (data.size == 24 && (data.map (·.id)).toList.eraseDups.length == 24 &&
    (data.filter (·.group == "MASLD")).size == 12)
  let mut out := #["group,stage,n,at_grid_limit,zero_reserve,zero_basal,median_k_pmol_l,copy_day_mae,fixed_k_mae,personal_mae,personal_bias,gain_vs_fixed,paired_se"]
  for label in ["all","MASLD","control"] do
    let rows := data.filter fun p => label == "all" || p.group == label
    let fitRows := rows.map fun p => (p,conditional p.day 330,profile p.day)
    let ks := (fitRows.map fun (_,_,p) => p.k).qsort (· < ·)
    let n := rows.size
    let median := (ks[n/2-1]! + ks[n/2]!)/2
    let edges := (ks.filter fun x => x == 10 || x == 2000).size
    let flat := (fitRows.filter fun (_,_,p) => p.reserve == 0).size
    let atZero := (fitRows.filter fun (_,_,p) => p.basal == 0).size
    for (stage,j) in [("basal",0),("low",1),("high",2)] do
      let errors := fitRows.map fun (p,f,h) =>
        let y := p.night.rd[j]!
        let i := p.night.level[j]!
        ((p.day.rd[j]! - y).abs,(f.expected i-y).abs,h.expected i-y)
      let diff := errors.map fun (_,a,b) => a-b.abs
      let key := s!"{label},{stage},{n},{edges},{flat},{atZero},{median}"
      let loss := s!"{mean (errors.map (·.1))},{mean (errors.map (·.2.1))},{mean (errors.map fun r => r.2.2.abs)}"
      out := out.push s!"{key},{loss},{mean (errors.map (·.2.2))},{mean diff},{se diff}"
  return out

def run (disposal := false) : IO UInt32 := do
  let file := (← NutriForm.Paths.data "build/clamp-ir/") ++ if disposal then "disposal.tsv" else "suppression.tsv"
  unless ← System.FilePath.pathExists file do
    IO.eprintln "Run python3 -B scripts/prepare_tracer_ir.py"
    return 2
  let head :: rows := (← IO.FS.readFile file).trimAscii.toString.splitOn "\n" | return 2
  let result := if disposal then do
      guard (head == "person\tgroup\tinsulin_basal_day\tinsulin_basal_night\tinsulin_low_day\tinsulin_low_night\tinsulin_high_day\tinsulin_high_night\trd_basal_day\trd_basal_night\trd_low_day\trd_low_night\trd_high_day\trd_high_night")
      nightReport (← rows.toArray.mapM pair)
    else do
      guard (head == "study\tperson\tdose\tegp_suppression_pct")
      report (← rows.toArray.mapM parse)
  let some lines := result | return 1
  for line in lines do IO.println line
  return 0

end NutriForm.Validation.TracerIR
