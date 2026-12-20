module
public import NutriForm.Validation.ContextTransfer

/-! Paired meal contrasts. Freeze the same participant state for both meals.
Both pre-meal conditions are given. None of the response between the meals
can influence either forecast. These are observational comparisons. -/
@[expose] public section
namespace NutriForm.Validation.MealPairs
open MealContext

def comparable (x y : MealContext.Row) : Bool := Id.run do
  let a := x.old
  let b := y.old
  if a.study != b.study || a.person != b.person || a.session != b.session ||
     b.x.minute < a.x.minute+120 || b.x.minute > a.x.minute+7*1440 then return false
  let some px := x.extra.protein | return false
  let some py := y.extra.protein | return false
  let some fx := x.extra.fat | return false
  let some fy := y.extra.fat | return false
  return (a.x.carbs-b.x.carbs).abs ≤ 10 && (a.x.pre-b.x.pre).abs ≤ 20 &&
    (max (px-py).abs (fx-fy).abs ≥ 10)

structure Match where
  id : Nat
  observed : Float
  old : Float
  mixture : Float
  full : Float
  deriving Inhabited

def contrast (state : MealContext.Profile) (a b : MealContext.Row) : Option (Float × Float) := do
  guard (comparable a b)
  let x ← predict state a.old.x a.extra
  let y ← predict state b.old.x b.extra
  return (y.base.estimate-x.base.estimate,y.added.estimate-x.added.estimate)

def matchesFor (target : PersonalTransfer.Target) (rows : Array MealContext.Row)
    (mixed full : MealContext.Profile) : Option (Array Match) := do
  let mut single := mixed
  let mut joint := full
  let mut taken : Std.HashSet Nat := {}
  let mut result := #[]
  for h : i in [:rows.size] do
    let x := rows[i]
    if i > 0 && !taken.contains i then
      for j in [i+1:rows.size] do
        let y := rows[j]!
        if y.old.x.minute > x.old.x.minute+7*1440 then break
        if taken.contains j || !comparable x y then continue
        let (old,combo) ← contrast single x y
        let (_,all) ← contrast joint x y
        result := result.push ⟨x.old.person,target.value y.old-target.value x.old,old,combo,all⟩
        taken := taken.insert j
        break
    single ← learn single x.old.x x.extra (target.value x.old)
    joint ← learn joint x.old.x x.extra (target.value x.old)
  return result

def output (test : String) (target : PersonalTransfer.Target) (data : Array Match) :
    Option (List String) := do
  let ids := (data.toList.map Match.id).eraseDups
  guard (ids.length > 1)
  let mut lines := []
  for (label,f) in [("previous",Match.old),("combinations",Match.mixture),("combined",Match.full)] do
    let errors := ids.toArray.map fun id =>
      let pairs := data.filter (·.id == id)
      let avg := fun loss => MealHistory.mean (pairs.map loss)
      let accuracy := avg fun r =>
        let prod := f r * r.observed
        if prod > 0 then 1.0 else if prod == 0 then 0.5 else 0
      (avg (fun r => r.observed.abs),avg (fun r => (f r-r.observed).abs),accuracy)
    let avg := fun g => MealHistory.mean (errors.map g)
    lines := lines ++ [s!"{test},{target.label},{label},{ids.length},{data.size},{avg (·.1)},{avg (·.2.1)},{avg (·.2.2)}"]
  return lines

def report (data : MealContext.Panel) : Option (List String) := do
  let mut lines := ["test,target,model,people,pairs,zero_mae,contrast_mae,order_accuracy"]
  for test in ["BUT-CGM","CGMacros"] do
    let src := data.filter (·.old.study != test)
    let held := data.filter (·.old.study == test)
    let keys := (held.toList.map (fun x => (x.old.person,x.old.session))).eraseDups
    for target in [PersonalTransfer.Target.average,.peak] do
      let f ← PersonalTransfer.fit (src.map Row.old) test target
      let samples ← training src target f test
      let models ← blocks.mapM fun block => calibrate samples block test
      let mix ← start f (models.filter (·.block == .mixture))
      let full ← start f models
      let mut pairs := #[]
      for key in keys do
        let panel := (held.filter (fun x => (x.old.person,x.old.session) == key)).qsort
          (fun a b => a.old.x.minute < b.old.x.minute)
        pairs := pairs ++ (← matchesFor target panel mix full)
      lines := lines ++ (← output test target pairs)
  return lines

def run : IO UInt32 := do
  let some panel ← ContextTransfer.load | return 2
  let some results := report panel | do
    IO.eprintln "Matched-meal comparison failed. Check paired outcomes and eligible participants in both test studies."
    return 1
  for line in results do IO.println line
  return 0

end NutriForm.Validation.MealPairs
