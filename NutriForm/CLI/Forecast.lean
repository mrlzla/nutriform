module
public import NutriForm.CLI.Artery
public import NutriForm.Validation.CalciumUncertainty
public import NutriForm.Validation.LesionUncertainty
public import NutriForm.Validation.TissueUncertainty
public import NutriForm.Validation.TurnoverUncertainty
public import NutriForm.Validation.EventUncertainty

@[expose] public section
namespace CLI.Forecast
open NutriForm.Validation
open CalciumUncertainty
open CLI.Artery (loadTable readCT checked)

def help := "nutriform diet validate uncertainty [points|intervals|adapt|tissue|tissue-csv|lesions|turnover|events]"

abbrev Pairs := Array (Artery.CT × Artery.CT)

def select (volume positive : Bool) (a : Pairs) : Array Artery.CT :=
  (a.map fun x => if volume then x.1 else x.2).filter fun r => !positive || r.start > 0

def years (a : Pairs) := a.map fun x => (x.1.start,x.2.start)

def points : IO (List String) := do
  let noctx ← loadTable "noctx" readCT
  let gong ← loadTable "gong" readCT
  let complete ← ["balanced1","balanced2","balanced3"].mapM (loadTable · readCT)
  let follow ← ["month3","month6","year2","year3"].mapM (loadTable · readCT)
  let [n1,n2,n3] := complete | throw <| IO.userError "Incomplete NOCTx panel"
  let [g3,g6,y2,y3] := follow | throw <| IO.userError "Missing follow-up"
  unless years n1 == years n2 && years n1 == years n3 &&
      years gong == years g3 && years gong == years g6 do
    throw <| IO.userError "Inconsistent baseline linkage across repeated scans"
  let mut out := [pointHeader]
  for volume in [true,false] do
    let assay := if volume then "volume" else "Agatston"
    for positive in [false,true] do
      let panel := if positive then "positive" else "all"
      let pick := select volume positive
      let nFit ← checked (fit .noctx (pick noctx)) "NOCTx"
      let gFit ← checked (fit .gong (pick gong)) "Gong"
      for (t,a) in [(0.25,g3),(0.5,g6),(1.0,gong)] do
        out := out ++ (← checked (pointRows nFit .gong assay panel t (pick a)) assay)
      for (t,a) in [(1.0,noctx),(2.0,y2),(3.0,y3)] do
        out := out ++ (← checked (pointRows gFit .noctx assay panel t (pick a)) assay)
      if !positive then
        for (t,a) in [(1.0,n1),(2.0,n2),(3.0,n3)] do
          out := out ++ (← checked (pointRows gFit .noctx assay "complete" t (pick a)) assay)
        out := out ++ (← checked (pointRows gFit .noctx assay "zero" 1
          ((pick noctx).filter (·.start == 0))) assay)
  return out

def intervals (adapt : Bool) : IO (List String) := do
  let noctx ← loadTable "noctx" readCT
  let gong ← loadTable "gong" readCT
  let mut out := [if adapt then adaptationHeader else intervalHeader]
  for volume in [true,false] do
    let assay := if volume then "volume" else "Agatston"
    for positive in [false,true] do
      if adapt && positive then continue
      let panel := if positive then "positive" else "all"
      let n := select volume positive noctx
      let g := select volume positive gong
      -- First seed defines the reported split. Others quantify split sensitivity.
      for seed in [624,1031,2027,3041,4001,5021,6011,7043,8039,9059] do
        if adapt then
          out := out ++ (← checked (adaptationRows .noctx .gong assay n g seed) assay)
          out := out ++ (← checked (adaptationRows .gong .noctx assay g n seed) assay)
        else
          out := out ++ (← checked (splitRows .noctx .gong assay panel n g seed) assay)
          out := out ++ (← checked (splitRows .gong .noctx assay panel g n seed) assay)
  return out

def events : IO (List String) := do
  let random ← loadTable "events" (CLI.Artery.readMarker true)
  let extra ← loadTable "extra" (CLI.Artery.readMarker true)
  let mut out := ["Beijing progression transferred to external event ranking. Participant jackknife conditional on the fitted models."]
  for name in ["CAC_pro","PLA_pro"] do
    let train ← loadTable name (CLI.Artery.readMarker false)
    out := out ++ (← checked (EventUncertainty.report name train random extra) name)
  return out

def report (args : List String) : IO UInt32 := do
  try
    let rows ← match args with
      | ["events"] => events
      | ["points"] => points
      | ["intervals"] => intervals false
      | ["adapt"] => intervals true
      | ["turnover"] => checked TurnoverUncertainty.report "turnover"
      | ["tissue"] => checked TissueUncertainty.report.get "tissue"
      | ["tissue-csv"] => checked TissueUncertainty.csv.get "tissue"
      | ["lesions"] => checked (LesionUncertainty.report
          (← loadTable "lesions" CLI.Artery.readLesion)) "lesions"
      | _ => do IO.eprintln help; return 2
    for s in rows do IO.println s
    return 0
  catch err =>
    IO.eprintln err
    return 1

end CLI.Forecast
