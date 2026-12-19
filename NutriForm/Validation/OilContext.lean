module
public import NutriForm.Validation.VascularRisk

/-! Conditional associations and temporal transfer in NHANES 2005–10.
    The recipe oil, dietary fatty acid and food processing terms are distinct.
    No coefficient is interpreted as an intervention. -/
@[expose] public section
namespace NutriForm.Validation.OilContext
open VascularRisk (Row Vec probability)

structure Diet where
  year : Nat
  stratum : Nat
  psu : Nat
  units : Nat
  weight : Float
  age : Float
  male : Float
  education : Float
  income : Float
  missingIncome : Float
  current : Float
  former : Float
  bmi : Float
  diabetes : Float
  prior : Float
  kcal : Float
  sat : Float
  fiber : Float
  sodium : Float
  sugar : Float
  p182 : Float
  months : Nat
  cause : Nat
  oil : Float
  soy : Float
  sun : Float
  capped : Float
  markedOil : Float
  unknownOil : Float
  marked : Float
  unknown : Float
  unmatched : Float
  soft : Float
  drinks : Float
  meat : Float
  deriving Inhabited

def event (a : Diet) (anyCause : Bool) : Bool :=
  a.months ≤ 96 && a.cause > 0 && (anyCause || a.cause == 1)

inductive Term where
  | oil | marked | unknown | soft | unmatched | sat | sodium | fiber | sugar
  | drinks | meat | interaction | capped | p182 | soy | inUPF
  deriving Inhabited, BEq, Repr

def Term.label : Term → String
  | .oil => "oil10g"
  | .marked => "codedUPF10pp"
  | .unknown => "unknown10pp"
  | .soft => "expandedUPF10pp"
  | .unmatched => "unmapped10pp"
  | .sat => "saturated5pp"
  | .sodium => "sodium1g"
  | .fiber => "fiber10g"
  | .sugar => "sugar50g"
  | .drinks => "sweetDrinks10pp"
  | .meat => "processedMeat10pp"
  | .interaction => "oilByUPF"
  | .capped => "cappedOil10g"
  | .p182 => "dietary18_2_5g"
  | .soy => "soy10g"
  | .inUPF => "oilFromCodedUPF10g"

def Term.value (a : Diet) (term : Term) : Float :=
  let density := 2000 / a.kcal
  let oil := a.oil*density/10
  let upf := 10*a.marked/a.kcal
  match term with
  | .oil => oil
  | .marked => upf
  | .unknown => 10*a.unknown/a.kcal
  | .soft => 10*a.soft/a.kcal
  | .unmatched => 10*a.unmatched/a.kcal
  | .sat => a.sat*9*20/a.kcal
  | .sodium => a.sodium*density/1000
  | .fiber => a.fiber*density/10
  | .sugar => a.sugar*density/50
  | .drinks => 10*a.drinks/a.kcal
  | .meat => 10*a.meat/a.kcal
  | .interaction => (oil-2.5)*(upf-4.5)
  | .capped => a.capped*density/10
  | .p182 => a.p182*density/5
  | .soy => a.soy*density/10
  | .inUPF => a.markedOil*density/10

structure Spec where
  name : String
  terms : List Term

def process : List Term := [.marked,.unknown]
def components : List Term := [.sat,.fiber,.sodium,.sugar,.drinks,.meat]
def full : List Term := [.oil] ++ process ++ components

def specs : List Spec := [
  ⟨"base",[]⟩, ⟨"oil",[.oil]⟩, ⟨"processing",process⟩, ⟨"joint",[.oil] ++ process⟩,
  ⟨"interaction",[.oil] ++ process ++ [.interaction]⟩,
  ⟨"components",process ++ components⟩, ⟨"full",full⟩,
  -- At fixed total recipe oil the extra term contrasts sources. The residual
  -- category is mostly unclassified mixed recipes, not identified home use.
  ⟨"source",full ++ [.inUPF]⟩,
  ⟨"expanded",[.oil,.soft,.unmatched] ++ components⟩,
  ⟨"capped",[.capped] ++ process ++ components⟩,
  ⟨"soy",[.soy] ++ process ++ components⟩, ⟨"18_2",[.p182] ++ process ++ components⟩]

def row (s : Spec) (anyCause : Bool) (a : Diet) : Row :=
  let age := (a.age-60)/10
  let core := #[1,age,age*age,a.male,a.education-3,a.income-2,a.missingIncome,
    a.current,a.former,(a.bmi-27)/5,a.diabetes,a.prior,(a.kcal-2000)/1000]
  ⟨core ++ (s.terms.map (Term.value a)).toArray, if event a anyCause then 1 else 0,a.weight⟩

def mass (a : Array Diet) := a.foldl (fun w r => w+r.weight) 0.0

def average (a : Array Diet) (x : Vec) : Float :=
  (a.zipWith (fun r y => r.weight*y) x).sum / mass a

/-- Linearized standard error of summed influence contributions. Cluster by
    masked PSU within stratum. Include units with zero domain contribution. -/
def clusterSE (a : Array Diet) (influence : Vec) : Option Float := do
  guard (!a.isEmpty && a.size == influence.size && influence.all Float.isFinite)
  let mut strata : Std.HashMap (Nat × Nat) Vec := {}
  for h : i in [:a.size] do
    let r := a[i]
    let key := (r.year,r.stratum)
    let units := strata.getD key (Array.replicate r.units 0.0)
    guard (units.size == r.units && r.psu ≥ 1 && r.psu ≤ r.units && r.units ≥ 2)
    strata := strata.insert key (units.modify (r.psu-1) (· + influence[i]!))
  let mut variance := 0.0
  for (_, u) in strata do
    let m := Float.ofNat u.size
    let center := u.sum/m
    variance := variance + m/(m-1)*u.foldl (fun s x => s+(x-center)*(x-center)) 0.0
  return variance.sqrt

def gainSE (a : Array Diet) (d : Vec) : Option Float := do
  let mu := average a d
  let w := mass a
  clusterSE a (a.zipWith (fun r y => r.weight*(y-mu)/w) d)

/-- Minimal numerical penalty for the descriptive odds ratios. Prediction
    uses the existing regression's fixed unit slope penalty instead. -/
def epsilon : Float := 0.000001

def associations (a : Array Diet) (spec : Spec) (anyCause : Bool) :
    Option (List (Term × Float × Float)) := do
  let rows := a.map (row spec anyCause)
  let b ← VascularRisk.fit rows epsilon
  let n := b.size
  let scale := Float.ofNat a.size / mass a
  let mut info := Array.replicate (n*n) 0.0
  for j in [1:n] do info := info.set! (j*n+j) epsilon
  for r in rows do
    let p := probability b r.x
    let v := r.w * scale * p*(1-p)
    for i in [:n] do
      for j in [:i+1] do info := info.modify (i*n+j) (· + v*r.x[i]!*r.x[j]!)
  let mut results := []
  for (term,index) in spec.terms.zipIdx do
    let slot := n-spec.terms.length+index
    let inv ← VascularRisk.solve info ((Array.replicate n 0.0).set! slot 1)
    let influence := rows.map fun r =>
      let dot := (r.x.zipWith (· * ·) inv).sum
      let penalty := ((b.zipWith (· * ·) inv).sum-b[0]!*inv[0]!)*epsilon/Float.ofNat rows.size
      r.w*scale*((r.y-probability b r.x)*dot-penalty)
    let se ← clusterSE a influence
    results := (term,b[slot]!,se) :: results
  return results.reverse

structure Scores where
  brier : Float
  auc : Float
  predicted : Float
  losses : Vec

/-- Outcomes in the later cycle never enter the prediction fit. -/
def predict (train test : Array Diet) (spec : Spec) (anyCause : Bool) : Option Scores := do
  guard (train.all (·.year < 2009) && test.all (·.year == 2009))
  let b ← VascularRisk.fit (train.map (row spec anyCause))
  let scores := test.map fun a =>
    let r := row spec anyCause a
    VascularRisk.Score.mk (probability b r.x) (r.y == 1) r.w
  let auc ← VascularRisk.auc scores
  let losses := scores.map fun r =>
    let error := if r.event then 1-r.p else r.p
    error*error
  return ⟨average test losses,auc,average test (scores.map (·.p)),losses⟩

def describe (a : Array Diet) (id : String) : List String :=
  let total := fun f => average a (a.map f)
  let fraction := fun f => 100*total f / total Diet.oil
  let percent := fun f => 100*total (fun r => f r / r.kcal)
  let count := fun flag => (a.filter fun r => event r flag).size
  [s!"{id} n={a.size} deaths={count true} heart={count false}",
   s!"  Recipe oil g per 2000 kcal {10*total (Term.value · .oil)}, soy share {fraction Diet.soy}%, sunflower {fraction Diet.sun}%",
   s!"  Recipe oil in labeled UPF {fraction Diet.markedOil}%, uncertain {fraction Diet.unknownOil}%, other labeled {100-fraction Diet.markedOil-fraction Diet.unknownOil}%",
   s!"  Energy labeled UPF {percent Diet.marked}%, uncertain {percent Diet.unknown}%, unmapped {percent Diet.unmatched}%, expanded estimate {percent Diet.soft}%"]

def forecastRows (a : Array Diet) (name : String) (anyCause : Bool) : Option (List String) := do
  let train := a.filter (·.year < 2009)
  let test := a.filter (·.year == 2009)
  let mut seen : List (String × Scores) := []
  let mut out := []
  for s in specs do
    let model ← predict train test s anyCause
    seen := (s.name,model) :: seen
    let refs := match s.name with
      | "joint" => ["oil","processing"]
      | "interaction" => ["joint"]
      | "components" => ["processing"]
      | "full" => ["components","joint","oil"]
      | "source" | "expanded" | "soy" | "18_2" | "capped" => ["full"]
      | _ => ["base"]
    for ref in refs do
      let other ← seen.lookup ref
      let se ← gainSE test (other.losses.zipWith (· - ·) model.losses)
      let observed := average test (test.map fun r => if event r anyCause then 1 else 0)
      out := (s!"{name},{train.size},{test.size},{s.name},{ref},{observed*100},{model.predicted*100}," ++
        s!"{model.auc},{1000*model.brier},{1000*(other.brier-model.brier)},{1000*se}") :: out
  return out.reverse

def oddsRows (a : Array Diet) (name : String) (anyCause : Bool) : Option (List String) := do
  let mut out := []
  for s in specs do
    if s.name == "base" || s.name == "components" then continue
    for (term,b,se) in ← associations a s anyCause do
      out := s!"{name},{a.size},{s.name},{term.label},{b},{se},{b.exp},{(b-1.96*se).exp},{(b+1.96*se).exp}" :: out
  return out.reverse

end NutriForm.Validation.OilContext
