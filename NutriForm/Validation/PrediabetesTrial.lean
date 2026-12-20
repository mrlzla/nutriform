module
public import NutriForm.Validation.InputTable
public import NutriForm.Paths
public import NutriForm.Validation.TrialEffects
public import NutriForm.Validation.PancreasTransfer

/-! Independent randomized prediabetes trial. Compare assignment effects and
    separately test a glucose-conditioned hypothesis calibrated elsewhere. -/
@[expose] public section
namespace NutriForm.Validation.PrediabetesTrial
open TrialEffects
open MealHistory (scalar mean)

def names := ["glucose","insulin","peptide","reported_homa","fatty_liver_index","bmi","hba1c","tg"]
def header := String.intercalate "\t" (["person","arm"] ++ names.flatMap (fun n => [n++"_before",n++"_after"]))

structure Person where
  id : Nat
  active : Bool
  values : Array (Option Float)
  deriving Inhabited

def parse (line : String) : Option Person := do
  let id :: armName :: rest := line.splitOn "\t" | none
  guard (rest.length == 16 && ["BSE","Placebo"].contains armName)
  let v ← rest.toArray.mapM fun s => if s == "NA" then some none else some <$> scalar s
  guard (v.all (fun x => x.all fun n => n > 0))
  return ⟨← id.toNat?, armName == "BSE", v⟩

def measure (p : Person) (index : Nat) : Option Observation := do
  let v := p.values
  if index == 8 then
    return ⟨p.active,(← v[0]!)*(← v[2]!)/22.5,(← v[1]!)*(← v[3]!)/22.5⟩
  return ⟨p.active, ← v[2*index]!, ← v[2*index+1]!⟩

def contrasts (people : Array Person) : Option (Array String) := do
  let mut out := #["outcome,n_active,n_placebo,active_change,placebo_change,change_effect,adjusted_effect,adjusted_se"]
  for e in names ++ ["recomputed_homa"] do
    let obs := people.filterMap fun p => measure p (names.idxOf e)
    let f ← estimate obs
    let var ← stratifiedVariance obs fun xs => (estimate xs).map (·.adjusted)
    let a := delta f.active
    let b := delta f.control
    out := out.push s!"{e},{f.active.size},{f.control.size},{a},{b},{a-b},{f.adjusted},{var.sqrt}"
  return out

structure Change where
  active : Bool
  glucose : Float
  insulin : Float
  peptide : Float
  deriving Inhabited

def pairedLog (p : Person) : Option Change := do
  let ratio := fun (i : Nat) => do
    let a ← measure p i
    return Float.log (a.y/a.x)
  return ⟨p.active,← ratio 0,← ratio 1,← ratio 2⟩

def test (people : Array Person) (b : PancreasTransfer.Gains) : Option (Array String) := do
  let group := people.filterMap pairedLog
  guard (group.size == 73 && group.countP (·.active) == 35)
  let mut out := #["outcome,model,source_people,n_active,n_placebo,peptide_slope,ratio_slope,observed_contrast,predicted_contrast,contrast_error,mae_log,gain_vs_persistence,paired_se"]
  let contrast := fun (v : Change → Float) =>
    mean ((group.filter (·.active)).map v) - mean ((group.filter (!·.active)).map v)
  let choices : List (String × (Change → Float) × List (String × Float)) :=
    [("peptide", Change.peptide,[("carry",0),("glucose",b.peptide)]),
     ("insulin",Change.insulin,[("carry",0),("fixed_ratio",b.peptide),("both",b.peptide-b.ratio)]),
     ("recomputed_homa",fun r => r.glucose+r.insulin,
       [("carry",0),("fixed_insulin",1),("fixed_ratio",1+b.peptide),("both",1+b.peptide-b.ratio)])]
  for (outcome,actual,models) in choices do
    for (model,slope) in models do
      let prediction := fun (r : Change) => slope*r.glucose
      let error := fun r => (prediction r - actual r).abs
      let gain := group.map fun r => (actual r).abs - error r
      let y := contrast actual
      let p := contrast prediction
      let key := s!"{outcome},{model},93,35,38,{b.peptide},{b.ratio}"
      out := out.push s!"{key},{y},{p},{(y-p).abs},{mean (group.map error)},{mean gain},{(se2 gain).sqrt}"
  return out

def run (conditional : Bool) : IO UInt32 := do
  let file ← NutriForm.Paths.data "build/causal/prediabetes.tsv"
  unless ← System.FilePath.pathExists file do
    IO.eprintln "Prepare the placebo trial using scripts/prepare_causal_prediabetes.py"
    return 2
  let some rows ← InputTable.read file header parse "invalid prediabetes arm, participant or paired marker" | return 2
  unless rows.size == 89 && rows.countP (·.active) == 44 &&
      (rows.map (·.id)).toList.eraseDups.length == 89 do
    IO.eprintln s!"{file}: expected 89 unique participants with 44 assigned to BSE"
    return 2
  let output ← if conditional then do
      let some b ← PancreasTransfer.sourceGains | do
        IO.eprintln "Cannot estimate pancreatic gains from the source assay panel"
        return 1
      pure (test rows b)
    else pure (contrasts rows)
  let some scores := output | do
    IO.eprintln "Prediabetes comparison failed. Check complete paired markers in the BSE and placebo arms."
    return 1
  for s in scores do IO.println s
  return 0

end NutriForm.Validation.PrediabetesTrial
