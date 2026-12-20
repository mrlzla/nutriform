module
public import NutriForm.Validation.TrialEffects

/-! Assay intersections and marginal changes within exactly the same people.
    No post-assignment marker enters another marker's response regression. -/
@[expose] public section
namespace NutriForm.Validation.JointAssignment
open TrialEffects
open MealHistory (mean)

def core := ["glucose","insulin","peptide","nefa","weight","fat","homa"]
def profiles (d : Design) : List (String × List String) :=
  if d.study == "Hall" then
    [("fasting",core),("liver_lipids",core ++ ["liver","lpir","bcaa"])]
  else if d.study == "Bath" then
    [("fasting",core)] ++ (if d.week == 4 then
      [("muscle_adipose",core ++ ["bcaa"] ++ tissue)] else [])
  else [("metabolic",["weight","leptin","tg","hdl","lpir"])]

def matched (r : Row) (fields : List String) : Bool :=
  fields.all fun k => (r.measure k false).isSome && (r.measure k true).isSome

def logRatio (r : Row) (marker : String) : Option Float := do
  let a ← r.measure marker false
  let b ← r.measure marker true
  guard (a > 0 && b > 0)
  return Float.log (b/a)

def components (r : Row) : Option (List (String × Float)) := do
  let g ← logRatio r "glucose"
  let i ← logRatio r "insulin"
  let p ← logRatio r "peptide"
  let f ← logRatio r "nefa"
  let h ← logRatio r "homa"
  guard ((g+p-(p-i)-h).abs < 1e-8)
  return [("log_homa",h),("log_glucose",g),("log_insulin",i),("log_peptide",p),
    ("log_peptide_insulin_ratio",p-i),("log_nefa",f),("log_adipo_ir",f+i)]

def header := "study,week,active,control,sample,n_active,n_control,outcome,unit,active_change,control_change,difference,se"

def report (data : Array Row) : Option (Array String) := do
  let mut out := #[header]
  for d in primary ++ secondary do
    for (sample,fields) in profiles d do
      let g := (d.rows data).filter (matched · fields)
      let a := g.filter (·.arm == d.active)
      let c := g.filter (·.arm == d.control)
      guard (a.size ≥ 3 && c.size ≥ 3)
      let key := s!"{d.study},{d.week},{d.active},{d.control},{sample},{a.size},{c.size}"
      let values := fun (r : Row) => do
        let differences ← fields.mapM fun k => do
          return (k,(← r.measure k true)-(← r.measure k false))
        if fields.contains "homa" then return differences ++ (← components r)
        return differences
      let xs ← a.mapM values
      let ys ← c.mapM values
      for (k,_) in xs[0]! do
        let v ← xs.mapM fun row => row.lookup k
        let w ← ys.mapM fun row => row.lookup k
        let label := if k.startsWith "log_" then "log_change" else unit k
        let se := (se2 v + se2 w).sqrt
        out := out.push s!"{key},{k},{label},{mean v},{mean w},{mean v-mean w},{se}"
  return out

def run : IO UInt32 := do
  let some data ← load | return 2
  let some lines := report data | do
    IO.eprintln "Joint assignment analysis needs at least three complete records per arm and a valid paired effect."
    return 1
  for line in lines do IO.println line
  return 0
end NutriForm.Validation.JointAssignment
