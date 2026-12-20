module
public import NutriForm.Validation.SequentialMediation
meta import NutriForm.Validation.SequentialMediation
public import NutriForm.Validation.StudyRegistry
meta import NutriForm.Validation.StudyRegistry

/-! Standardize a shift of an entire intermediate panel. Do not assign a
    causal order to markers measured together. With an outcome linear in
    the intermediates, their joint mean suffices for the intervention. -/
@[expose] public section
namespace NutriForm.Validation.JointMediation
open SequentialMediation
open VascularRisk (Vec)
open MealHistory (mean)

structure Design where
  key : Path
  markers : List String

def jointRegistry : Except String (List Design) := do
  let name := "joint-mediation.tsv"
  let plans ← StudyRegistry.read name (include_str "../../data/curated/studies/joint-mediation.tsv")
    ["study","contrast","day_m","day_y","mediators","outcome"] fun fields => do
      let [s,c,m,y,ks,o] := fields | none
      let [early,horizon] ← [m,y].mapM String.toNat? | none
      let markers := ks.splitOn "+"
      let key := Path.mk s c early horizon "" o
      guard ([s,c,o].all StudyRegistry.token && markers.all StudyRegistry.token &&
        StudyRegistry.unique markers id && markers.all (fun k => {key with marker := k}.valid))
      return ⟨key,markers⟩
  unless StudyRegistry.unique plans (fun p => (p.key,p.markers.mergeSort)) do
    throw s!"{name}: repeated joint pathway"
  return plans

#guard jointRegistry.isOk

def plans : List Design := jointRegistry.toOption.getD []

structure Person where
  active : Bool
  x : Vec
  m : Vec
  y : Float
  deriving Inhabited

def merge (groups : Array Group) (plan : Design) : Option (Array Person) := do
  let panels ← plan.markers.toArray.mapM fun k => do
    let [g] := (groups.filter fun g => g.key == {plan.key with marker := k}).toList | none
    return g.rows
  let first ← panels[0]?
  let mut out := #[]
  for r in first do
    let some matched := panels.mapM (fun rows => rows.find? (·.id == r.id)) | continue
    guard (matched.all (fun a => a.active == r.active && a.change == r.change &&
      a.x.y == r.x.y && a.x.weight == r.x.weight))
    let extras := matched.filterMap fun v => v.x.marker.map Float.log
    let x := #[Float.log (r.x.weight/80),Float.log r.x.y] ++ extras
    out := out.push ⟨r.active,x,matched.map (·.m),r.change⟩
  return out

def base (x : Vec) (t : Bool) : Vec := #[1,if t then 1 else 0] ++ x

def expanded (x m : Vec) (t interact : Bool) :=
  base x t ++ m ++ (if interact then (if t then m else m.map (fun _ => 0.0)) else #[])

/-- Standardized potential mean Y(t, M(s)) on the log-change scale. The
    two assignment arguments can differ. The evaluation uses identical
    baseline profiles and does not condition on other post-assignment data. -/
def potential (rows : Array Person) (interact : Bool) : Option Vec := do
  let first ← rows[0]?
  let x := rows.map fun r => base r.x r.active
  let mediator ← (Array.range first.m.size).mapM fun j => ols x (rows.map (·.m[j]!))
  let full := rows.map fun r => expanded r.x r.m r.active interact
  let b ← ols full (rows.map (·.y))
  let counter := fun (t s : Bool) => mean (rows.map fun r =>
    let m := mediator.map (fun a => dot a (base r.x s))
    dot b (expanded r.x m t interact))
  return #[counter false false,counter true false,counter false true,counter true true]

def effects (v : Vec) : Vec :=
  #[v[3]!-v[0]!,v[1]!-v[0]!,v[3]!-v[1]!,v[2]!-v[0]!,v[3]!-v[2]!]

def uncertainty (rows : Array Person) (interact : Bool) : Option Vec := do
  let mut var := Array.replicate 5 (0.0 : Float)
  for t in [true,false] do
    let mut g := #[]
    for i in [:rows.size] do
      if rows[i]!.active == t then
        g := g.push (effects (← potential (rows.eraseIdx! i) interact))
    guard (g.size ≥ 4)
    for j in [:5] do
      let v := g.map (·[j]!)
      var := var.modify j (· + NutriForm.Statistics.jackknifeVariance v)
  return var.map Float.sqrt

def header := "study,contrast,day_m,day_y,mediator,outcome,active,control,interaction,y00,y10,y01,y11,total,direct_control_m,indirect_active,indirect_control,direct_active_m,se_total,se_direct_control_m,se_indirect_active,se_indirect_control,se_direct_active_m"

def report (gs : Array Group) : Except String (Array String) := do
  let mut out := #[header]
  let showVec := fun (v : Vec) => String.intercalate "," (v.toList.map toString)
  for plan in plans do
    let key := {plan.key with marker := String.intercalate "+" plan.markers}
    let some rows := merge gs plan | throw s!"{key.label}: unmatched mediation rows"
    let n := rows.countP (·.active)
    for interaction in [false,true] do
      let some y := potential rows interaction
        | throw s!"{key.label}, interaction={interaction}: joint fit or certification failed"
      let some se := uncertainty rows interaction
        | throw s!"{key.label}, interaction={interaction}: leave-one-out fit or certification failed"
      let info := s!"{key.label},{n},{rows.size-n},{interaction}"
      out := out.push s!"{info},{showVec y},{showVec (effects y)},{showVec se}"
  return out

def run : IO UInt32 := do
  let some data ← load | return 2
  match report data with
  | .error msg => IO.eprintln msg; return 1
  | .ok scores =>
    for s in scores do IO.println s
    return 0
end NutriForm.Validation.JointMediation
