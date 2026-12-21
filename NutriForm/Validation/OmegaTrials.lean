module
public import NutriForm.Validation.OmegaJoint
public import NutriForm.Validation.StudyRegistry

/-! Exploratory replication of the randomized-trial groups from Ramsden et al.
    (BMJ 2016, supplement Fig J). Group assignment is not randomized across trials. -/
@[expose] public section
namespace NutriForm.Validation.OmegaTrials

structure Trial where
  id : String
  group : String
  y : Float
  precision : Float

def parse (fields : List String) : Option Trial := do
  let [id,group,rr,l,h] := fields | none
  let [y,lo,hi] ← [rr,l,h].mapM OmegaJoint.number | none
  guard (!id.isEmpty && ["LA","LA+ALA","LA+EPA-DHA"].contains group)
  guard (lo > 0 && lo < y && y < hi)
  let se := (hi.log-lo.log)/3.92
  guard (se > 0 && se.isFinite)
  return ⟨id,group,y.log,1/(se*se)⟩

def forecast (sources : List Trial) : Option (Float × Float) := do
  guard (!sources.isEmpty)
  let n := sources.length.toFloat
  let weight := (sources.map (·.precision)).sum
  guard (weight > 0 && weight.isFinite)
  return ((sources.map (·.y)).sum/n,(sources.map fun r => r.y*r.precision).sum/weight)

def predictions : Option (List (List String)) := do
  let rows ← (StudyRegistry.read "la-randomized-events"
    (include_str "../../data/curated/studies/la-randomized-events.tsv")
    ["trial","group","ratio","lo","hi"] parse).toOption
  guard ((rows.map (·.id)).eraseDups.length == 8 && rows.length == 8)
  rows.mapM fun t => do
    let train := rows.filter (·.id != t.id)
    let matched := train.filter (·.group == t.group)
    let (a,b) ← forecast train
    let (c,d) ← forecast matched
    return [t.id,t.group,String.intercalate "|" (train.map (·.id)),
      String.intercalate "|" (matched.map (·.id)),toString t.y,toString a,toString b,toString c,toString d]

def run : IO UInt32 := do
  let some rows := predictions | do
    IO.eprintln "Check randomized omega contrasts, uncertainty and excluded trial groups."
    return 1
  IO.println "trial,group,training,matched,log_observed,log_mean,log_precision,log_group,log_group_precision"
  for row in rows do IO.println (String.intercalate "," row)
  return 0
end NutriForm.Validation.OmegaTrials
