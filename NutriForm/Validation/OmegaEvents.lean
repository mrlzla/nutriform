module
public import NutriForm.Validation.OmegaJoint
public import NutriForm.Validation.StudyRegistry

/-! Independent cohort transport on reported relative-risk scales. No linkage or multiplication
    across the dietary and biomarker endpoints. Equal weight per parent cohort within a panel. -/
@[expose] public section
namespace NutriForm.Validation.OmegaEvents

structure Effect where
  endpoint : String
  study : String
  reported : String
  estimate : Float
  se : Option Float

def parent (diet : Bool) (id : String) : Option String := do
  if diet then
    let [base,sex] := id.splitOn "-" | none
    guard (["M","F"].contains sex && !base.isEmpty)
    return base
  match id with
  | "ULSAM 50" | "ULSAM 70" => return "ULSAM"
  | "NSHDS I" | "NSHDS II" => return "NSHDS"
  | "NHS I" => return "NHS"
  | s => return s

def parse (diet : Bool) (fields : List String) : Option Effect := do
  let [e,id,rr,lo,hi,url,locator] := fields | none
  let legal := if diet then ["chd_incidence","chd_death"] else ["chd_total","chd_fatal"]
  guard (legal.contains e && !id.isEmpty && url.startsWith "https://" && !locator.isEmpty)
  let [r,l,h] ← [rr,lo,hi].mapM OmegaJoint.number | none
  guard (l ≤ r && r ≤ h && l < h && r > 0)
  let se := if l == 0 then none else some ((h.log-l.log)/3.92)
  return ⟨e,← parent diet id,id,r.log,se⟩

def source (diet : Bool) : Option (List Effect) := do
  let raw := if diet then include_str "../../data/curated/studies/la-diet-events.tsv"
    else include_str "../../data/curated/studies/epa-events.tsv"
  let rows ← (StudyRegistry.read (if diet then "la-diet-events" else "epa-events") raw
    ["endpoint","cohort","effect","lo","hi","source","locator"] (parse diet)).toOption
  let keys := rows.map fun r => (r.endpoint,r.reported)
  guard (keys.eraseDups.length == rows.length)
  return rows

structure Cohort where
  study : String
  effect : Float
  weight : Float
  strata : Nat

def collapse (rows : List Effect) : Option (List Cohort) := do
  let names := (rows.map (·.study)).eraseDups
  names.mapM fun name => do
    let group := rows.filter (·.study == name)
    let n := group.length.toFloat
    let mean := (group.map (·.estimate)).sum / n
    -- Conservative within-parent SE for unknown dependence. Omit a parent from
    -- the precision sensitivity when any stratum has no usable interval.
    let se := (group.map (fun v => v.se.getD 0)).sum / n
    let w := if group.all (·.se.isSome) && se > 0 then 1/(se*se) else 0
    guard (mean.isFinite && w.isFinite && n > 0)
    return ⟨name,mean,w,group.length⟩

def families : List (String × String × Nat) :=
  [("la-incidence","chd_incidence",7),("la-death","chd_death",9),
   ("epa-total","chd_total",13),("epa-fatal","chd_fatal",11)]

def ledger : Option (List (List String)) := do
  let rows := (← source true) ++ (← source false)
  let mut out := #[]
  for (label,e,n) in families do
    let group ← collapse (rows.filter (·.endpoint == e))
    guard (group.length == n)
    for target in group do
      let train := group.filter (·.study != target.study)
      let total := (train.map (·.effect)).sum
      let weights := (train.map (·.weight)).sum
      guard (weights > 0 && train.length + 1 == n)
      let precision := (train.map fun r => r.effect*r.weight).sum / weights
      let values := [target.effect,total/train.length.toFloat,total/n.toFloat,precision]
      guard (values.all Float.isFinite)
      out := out.push ([label,target.study,toString target.strata,
         String.intercalate "|" (train.map (·.study)),
         String.intercalate "|" ((train.filter (·.weight > 0)).map (·.study))] ++ values.map toString)
  return out.toList

def run : IO UInt32 := do
  let some rows := ledger | do
    IO.eprintln "Check omega cohort labels, effects, interval order and exclusions."
    return 1
  IO.println "family,excluded,strata,training,precision_training,log_observed,log_mean,log_cautious,log_precision"
  for row in rows do IO.println (String.intercalate "," row)
  return 0
end NutriForm.Validation.OmegaEvents
